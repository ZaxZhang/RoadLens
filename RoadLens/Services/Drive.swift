import AVFoundation
import CoreLocation
import SwiftUI

enum Mode { case parked, demo, aligning, live }
enum Sheet: String, Identifiable {
    case settings, library, routes
    var id: String { rawValue }
}

@MainActor
final class Drive: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var mode = Mode.parked
    @Published var sheet: Sheet?
    @Published var road = RoadState()
    @Published var speed: Double?
    @Published var location: CLLocation?
    @Published var denied = false
    @Published var route: PlannedTrip?
    @Published var remaining = ""
    @Published var settings = Settings() {
        didSet {
            UserDefaults.standard.set(try? JSONEncoder().encode(settings), forKey: "preferences")
        }
    }
    @Published var ready = false
    @Published var recording = false
    @Published var pinned = false
    @Published var notice: String?
    @Published var cameraDenied = false
    @Published var elapsed = 0
    @Published var clips: [Clip] = []
    @Published var warming = false
    @Published var saving = false
    @Published var stale = true

    let camera = Camera()
    let gps = CLLocationManager()
    private let voice = AVSpeechSynthesizer()
    private var run = UUID()
    private var needsGPS = false
    private var lastFrame = -Double.infinity
    private var began = Date()
    private var lastVoice: [RoadAlert: Date] = [:]
    private var now: Double { ProcessInfo.processInfo.systemUptime }
    var reference: Int? { Driving.reference(kmh: speed, seconds: settings.seconds) }
    var alert: RoadAlert? { Driving.alert(road, kmh: speed, settings: settings) }
    var demoStep: Int { (elapsed / 5) % 4 }
    var active: Bool { mode == .live || mode == .demo }

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: "preferences"),
           let prefs = try? JSONDecoder().decode(Settings.self, from: data) { settings = prefs }
        gps.delegate = self
        gps.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        gps.activityType = .automotiveNavigation
        camera.onReady = { [weak self] id, error in
            DispatchQueue.main.async {
                guard let self, self.run == id else { return }
                if let error { self.finish(); self.notice = error }
                else { self.ready = true }
            }
        }
        camera.onFrame = { [weak self] id, state, time in
            DispatchQueue.main.async {
                guard let self, self.run == id, self.mode == .live, self.now - time < 1.0 else { return }
                self.lastFrame = time
                self.stale = false
                self.road = state
                self.announce()
            }
        }
        camera.onRecord = { [weak self] recording, pinned, message in
            DispatchQueue.main.async {
                guard let self, self.mode == .live else { return }
                self.recording = recording
                self.pinned = pinned
                if let message { self.notice = message }
            }
        }
        camera.onSaved = { [weak self] error in
            DispatchQueue.main.async {
                if let error { self?.notice = error }
                if self?.sheet == .library { self?.reload() }
            }
        }
        restoreUnfinished()
    }

    func align() {
        guard mode == .parked, !saving else { return }
        cameraDenied = false
        let token = UUID()
        run = token
        Task {
            let ok = await AVCaptureDevice.requestAccess(for: .video)
            guard token == run, UIApplication.shared.applicationState != .background else { return }
            guard ok else { cameraDenied = true; notice = "请在系统设置中允许相机权限。"; return }
            mode = .aligning
            ready = false
            UIApplication.shared.isIdleTimerDisabled = true
            requestLocation()
            camera.start(id: token, mount: Mount(), live: false, record: false, quota: settings.quotaGB)
        }
    }
    func startLive() {
        guard mode == .aligning, ready else { return }
        run = UUID()
        lastVoice.removeAll()
        lastFrame = -.infinity; stale = true
        began = Date(); elapsed = 0; mode = .live
        let mount = Mount(height: settings.height, horizon: settings.horizon, calibrated: true)
        camera.start(id: run, mount: mount, live: true, record: settings.autoRecord, quota: settings.quotaGB)
    }
    func demo() {
        guard mode == .parked else { return }
        began = Date(); elapsed = 0
        mode = .demo
        simulate()
    }
    private func simulate() {
        let step = demoStep
        speed = [68, 72, 66, 31][step]
        road = RoadState(distance: [64.0, 24, 63, 32][step],
                         lamp: step == 3 ? .red : nil, arrow: step == 3 ? .left : .straight,
                         edge: step == 2 ? .right : nil)
    }
    func finish() {
        let usedCamera = mode == .live || mode == .aligning
        run = UUID(); mode = .parked
        road = RoadState(); speed = nil; stale = true
        ready = false; recording = false; pinned = false
        elapsed = 0; remaining = ""; warming = false
        voice.stopSpeaking(at: .immediate)
        UIApplication.shared.isIdleTimerDisabled = false
        if sheet != .routes { stopLocation() }
        if usedCamera {
            saving = true
            var background = UIBackgroundTaskIdentifier.invalid
            background = UIApplication.shared.beginBackgroundTask(withName: "Finish recording") {
                if background != .invalid { UIApplication.shared.endBackgroundTask(background); background = .invalid }
            }
            camera.stop { [weak self] in
                if background != .invalid { UIApplication.shared.endBackgroundTask(background); background = .invalid }
                self?.saving = false
            }
        }
    }
    func tick() {
        guard active else { return }
        elapsed = max(0, Int(Date().timeIntervalSince(began)))
        if mode == .demo { simulate(); return }
        if now - lastFrame > 1.2 { road = RoadState(); stale = true }
        if let location, abs(location.timestamp.timeIntervalSinceNow) > 3 {
            speed = nil; remaining = ""
        }
        warming = ProcessInfo.processInfo.thermalState == .serious
        if ProcessInfo.processInfo.thermalState == .critical {
            finish(); notice = "手机温度过高，已停止行程，请待设备降温。"
        }
    }
    private func announce() {
        guard settings.speak, mode == .live, let alert, !voice.isSpeaking,
              Date().timeIntervalSince(lastVoice[alert] ?? .distantPast) > 9 else { return }
        lastVoice[alert] = Date()
        let text = AVSpeechUtterance(string: alert.rawValue)
        text.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        voice.speak(text)
    }
    func requestLocation() {
        needsGPS = true
        switch gps.authorizationStatus {
        case .notDetermined: gps.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse: denied = false; gps.startUpdatingLocation()
        default: denied = true; location = nil; speed = nil
        }
    }
    func stopLocation() {
        needsGPS = false
        gps.stopUpdatingLocation()
        location = nil; speed = nil
    }
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        if needsGPS { requestLocation() }
    }
    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard needsGPS, let loc = locations.last, loc.horizontalAccuracy >= 0 else { return }
        location = loc
        guard mode == .live else { return }
        speed = Driving.speed(mps: loc.speed, accuracy: loc.speedAccuracy, age: -loc.timestamp.timeIntervalSinceNow)
        remaining = route?.progress(loc) ?? ""
        announce()
    }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard needsGPS else { return }
        speed = nil; location = nil; remaining = ""
    }

    private func restoreUnfinished() {
        let store = Recorder.store
        try? store.prepare()
        // Preserve interrupted segments for manual review. The last fragment may be incomplete.
        let files = (try? FileManager.default.contentsOfDirectory(at: store.directory, includingPropertiesForKeys: nil)) ?? []
        for file in files where file.pathExtension == "mov" && file.lastPathComponent.hasPrefix("Writing-") {
            let newName = "Keep-Recovered-" + String(file.lastPathComponent.dropFirst("Writing-".count))
            try? FileManager.default.moveItem(at: file, to: store.directory.appendingPathComponent(newName))
        }
    }
    func reload() {
        do { try Recorder.store.prepare(); clips = try Recorder.store.list() }
        catch { notice = error.localizedDescription }
    }
    func change(_ clip: Clip, delete: Bool) {
        do {
            if delete { try FileManager.default.removeItem(at: clip.url) }
            else { try Recorder.store.toggleProtection(clip) }
            reload()
        } catch { notice = error.localizedDescription }
    }
}
