import AVFoundation
import CoreLocation
import CoreMotion
import SwiftUI

enum Mode { case parked, demo, aligning, live }
enum Sheet: String, Identifiable {
    case settings, review, library, routes, history, summary, music
    var id: String { rawValue }
}

@MainActor
final class Drive: NSObject, ObservableObject, @preconcurrency CLLocationManagerDelegate {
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
    @Published var visualEnabled = !UserDefaults.standard.bool(forKey: "disableVisual") {
        didSet { UserDefaults.standard.set(!visualEnabled, forKey: "disableVisual") }
    }
    @Published var laneWidth = UserDefaults.standard.object(forKey: "laneWidth") as? Double ?? 3.5 {
        didSet { UserDefaults.standard.set(laneWidth, forKey: "laneWidth") }
    }
    var visualOnly: Bool { speed == nil && road.visualSpeed != nil }
    var displaySpeed: Double? { speed ?? road.visualSpeed }
    @Published var ready = false
    @Published var recording = false
    @Published var pinned = false
    @Published var notice: String?
    @Published var cameraDenied = false
    @Published var elapsed = 0
    @Published var clips: [Clip] = []
    @Published var warming = false
    @Published var enhancedLive = UserDefaults.standard.bool(forKey: "enhancedLive") {
        didSet { UserDefaults.standard.set(enhancedLive, forKey: "enhancedLive") }
    }
    @Published var analysisMode = AnalysisMode(rawValue: UserDefaults.standard.string(forKey: "analysisMode") ?? "") ?? .automatic {
        didSet { UserDefaults.standard.set(analysisMode.rawValue, forKey: "analysisMode") }
    }
    var effectiveMode: AnalysisMode { analysisMode.resolved(memory: ProcessInfo.processInfo.physicalMemory) }
    private var coverageMeter = VisionMeter()
    private var stats = FrameStats()
    var performanceText: String {
        let heat: String
        switch ProcessInfo.processInfo.thermalState {
        case .nominal: heat = "正常"
        case .fair: heat = "温热"
        case .serious: heat = "较热"
        default: heat = "高温"
        }
        let name = ProcessInfo.processInfo.isLowPowerModeEnabled ? "低电量" : effectiveMode.title
        guard !stale, now - lastFrame < 0.8, !road.condition.blocksVision,
              let fps = stats.fps, let delay = stats.milliseconds else { return name + " · — FPS · " + heat }
        let model = road.hasModel ? (road.usingEnhanced ? "M" : "Tiny") : "—"
        return String(format: "%@ · %.1f FPS · %.0f ms · %@", name + " " + model, fps, delay, heat)
    }
    @Published var saving = false
    @Published var stale = true

    @Published var waitingForMount = false
    @Published var rotation: CGFloat = 0
    @Published var captureHeight = 720
    @Published var focus = false
    @Published var preferFocus = UserDefaults.standard.bool(forKey: "preferFocus") {
        didSet { UserDefaults.standard.set(preferFocus, forKey: "preferFocus") }
    }
    @Published var allowRecording = UserDefaults.standard.bool(forKey: "allowRecording") {
        didSet { UserDefaults.standard.set(allowRecording, forKey: "allowRecording") }
    }
    var recordingPolicy: RecordingPolicy { RecordingPolicy(allowed: allowRecording, auto: settings.autoRecord) }
    func toggleRecording() {
        guard allowRecording, mode == .live else { return }
        camera.record(!recording, quota: settings.quotaGB)
    }
    @Published var meters: Double?
    @Published var lastTrip: Trip?
    @Published var trips = [Trip]()
    @Published var showRest = false
    @Published var fullHD = UserDefaults.standard.bool(forKey: "fullHD") {
        didSet { UserDefaults.standard.set(fullHD, forKey: "fullHD") }
    }
    @Published var restMinutes = UserDefaults.standard.integer(forKey: "restMinutes") {
        didSet { UserDefaults.standard.set(restMinutes, forKey: "restMinutes") }
    }
    @Published var saveHistory = !UserDefaults.standard.bool(forKey: "noHistory") {
        didSet { UserDefaults.standard.set(!saveHistory, forKey: "noHistory") }
    }
    @Published var demoScene: Int?
    @Published var autoProtect = UserDefaults.standard.bool(forKey: "autoProtect") {
        didSet { UserDefaults.standard.set(autoProtect, forKey: "autoProtect") }
    }
    @Published var detectImpact = UserDefaults.standard.bool(forKey: "detectImpact") {
        didSet { UserDefaults.standard.set(detectImpact, forKey: "detectImpact") }
    }
    @Published private(set) var incidentBanner: String?
    private var bannerUntil = -Double.infinity
    private var incidents = IncidentMonitor()
    private var tripEvents = [TripEvent]()
    private var segment: (id: UUID, start: Double)?
    private var meter = TripMeter()
    private var restUntil = -Double.infinity
    private var startedAt = 0.0
    private var openingCamera = false

    private let motion = CMMotionManager()
    private var watch = MountWatch(origin: nil)
    @Published private(set) var tilt: Double?
    @Published private(set) var powerSaving = false
    @Published var monitorMount = !UserDefaults.standard.bool(forKey: "disableMountCheck") {
        didSet { UserDefaults.standard.set(!monitorMount, forKey: "disableMountCheck") }
    }
    private var attitude: AttitudeSample? {
        guard monitorMount, motion.isDeviceMotionActive, let sample = motion.deviceMotion,
              abs(now - sample.timestamp) < 0.5 else { return nil }
        let g = sample.gravity, r = sample.rotationRate
        return AttitudeSample(gravity: SIMD3(g.x, g.y, g.z), rotation: sqrt(r.x*r.x + r.y*r.y + r.z*r.z))
    }
    var alignmentStatus: String {
        if stale { return "等候相机画面" }
        if road.condition == .tilted { return "请调平手机 · " + (tilt.map { String(format: "%.1f°", $0) } ?? "") }
        if road.condition.blocksVision { return road.condition.rawValue + " · 暂停视觉校准" }
        let quality = road.suggestion == nil ? (road.lanes == nil ? "未找到双线" : "等待稳定") : "双线稳定"
        let sensor = tilt.map { String(format: "倾斜 %.1f°", $0) } ?? "仅视觉"
        return quality + " · " + sensor + (road.condition == .dim ? " · 暗光" : "")
    }
    var canStart: Bool {
        ready && !stale && now - lastFrame < 0.8 && !road.condition.blocksVision
    }

    let camera = Camera()
    let gps = CLLocationManager()
    private let voice = AVSpeechSynthesizer()
    private var run = UUID()
    private var needsGPS = false
    private var visualSpeech = false
    private var leadSpeech: String?
    private func clearVisualHistory() {
        lateralWatch = LiveLateralWatch(); lateralMarkers = []
        trafficWatch = TrafficWatch(); trafficCue = nil
        queueWatch = QueueWatch(); queueUntil = 0
        stats = FrameStats()
        lastBlocked = now
        if visualSpeech && voice.isSpeaking { voice.stopSpeaking(at: .immediate) }
        visualSpeech = false
        leadSpeech = nil
    }
    private func expireVision() {
        guard mode == .live, !stale else { return }
        stale = true
        road = RoadState()
        clearVisualHistory()
    }

    private var lastFrame = -Double.infinity
    private var began = Date()
    private var now: Double { ProcessInfo.processInfo.systemUptime }
    var prefersAmap: Bool { UserDefaults.standard.bool(forKey: "preferAmap") }
    var reference: Int? { Driving.reference(kmh: speed, seconds: settings.seconds) }
    var alert: RoadAlert? { Driving.alert(road, kmh: speed, settings: settings) }
    @Published var queueEnabled = UserDefaults.standard.bool(forKey: "queueEnabled") {
        didSet { queueWatch = QueueWatch(); queueUntil = 0; UserDefaults.standard.set(queueEnabled, forKey: "queueEnabled") }
    }
    private var queueWatch = QueueWatch()
    private var queueUntil = 0.0
    @Published var trafficEnabled = UserDefaults.standard.bool(forKey: "trafficEnabled") {
        didSet { UserDefaults.standard.set(trafficEnabled, forKey: "trafficEnabled") }
    }
    @Published var lateralEnabled = UserDefaults.standard.bool(forKey: "lateralEnabled") {
        didSet {
            UserDefaults.standard.set(lateralEnabled, forKey: "lateralEnabled")
            lateralWatch = LiveLateralWatch(); lateralMarkers = []
        }
    }
    private var lateralWatch = LiveLateralWatch()
    private var lateralMarkers = [(CGRect, String)]()
    private var trafficWatch = TrafficWatch()
    private var trafficCue: TrafficCue?
    @Published var detailedPaint = UserDefaults.standard.bool(forKey: "detailedPaint") {
        didSet { UserDefaults.standard.set(detailedPaint, forKey: "detailedPaint") }
    }
    @Published var detectUsers = UserDefaults.standard.bool(forKey: "detectUsers") {
        didSet { UserDefaults.standard.set(detectUsers, forKey: "detectUsers") }
    }
    private var lastBlocked = -Double.infinity
    var crossingTitle: String? {
        if mode == .demo && demoStep == 6 && (2...4).contains(mergePhase) { return "疑似行人横穿" }
        guard mode == .live, detectUsers, lastFrame - lastBlocked > 1.6, !stale, now - lastFrame < 0.55,
              (speed ?? 0) >= 5, abs(location?.timestamp.timeIntervalSinceNow ?? 99) < 1.6,
              let user = road.users.first(where: { $0.crossing }) else { return nil }
        return "疑似" + user.title + "横穿"
    }
    private var eventGate = RiskGate()
    private var speechGate = RiskGate()
    private var rankedRisks: [RiskNotice] {
        if mode == .demo && demoStep == 8 {
            let step = min(mergePhase, 5)
            return [RiskNotice(title: step < 2 ? RoadAlert.near.rawValue : "前车距离快速缩短",
                               level: step < 2 ? .attention : (step < 4 ? .warning : .urgent),
                               ttc: step < 2 ? nil : [0.0,0,2.9,1.9,1.4,1.0][step],
                               headway: road.distance.map { $0 / 20 })]
        }
        let ordinary = Driving.alerts(road, kmh: speed, settings: settings)
        let fresh = mode == .demo || (!stale && LiveVision.current(lastFrame, at: now) && road.hasModel && !road.poseMismatch && road.condition == .normal)
        let traffic = fresh ? trafficTitle : nil
        var items = RiskNotice.ranked(alert: nil, traffic: traffic, crossing: fresh ? crossingTitle : nil,
                                      kmh: speed, distance: road.distance, ttc: trafficCue?.ttc,
                                      sustained: trafficCue?.sustained == true)
        for item in ordinary where fresh || item == .speed {
            items += RiskNotice.ranked(alert: item, traffic: nil, crossing: nil,
                                       kmh: speed, distance: road.distance, ttc: nil, sustained: false)
        }
        return items.sorted { $0.level.rawValue > $1.level.rawValue }
    }
    var primaryRisk: RiskNotice? { rankedRisks.first }
    var riskQuality: String? {
        guard mode == .live else { return nil }
        if stale || now - lastFrame > 0.55 { return "画面延迟 · 视觉提醒暂停" }
        if road.condition.blocksVision { return road.condition.rawValue + " · 视觉暂停" }
        if !road.hasModel { return "模型不可用 · 目标检测暂停" }
        if road.condition == .dim { return "暗光 · 视觉估算及提醒暂停" }
        if road.poseMismatch { return "姿态不符 · 视觉提醒暂停" }
        guard trafficEnabled || lateralEnabled || detectUsers else { return nil }
        if speed == nil || abs(location?.timestamp.timeIntervalSinceNow ?? 99) > 1.6 { return "定位受限 · 动态提醒暂停" }
        if road.lanes == nil { return "未识别双线 · 动态提醒暂停" }
        return nil
    }
    func mergeProgress(at date: Date) -> Double {
        Double(mergePhase) + min(1, max(0, date.timeIntervalSince(began) - Double(elapsed)))
    }
    var mergePhase: Int { demoScene == nil ? elapsed % 5 : (elapsed - sceneStart) % 6 }
    var trafficTitle: String? {
        if mode == .demo && demoStep == 5 {
            return mergePhase < 2 ? nil : (mergePhase == 2 ? "疑似左侧切入" : "前车距离快速缩短")
        }
        guard mode == .live, trafficEnabled, !stale, now - lastFrame < 0.55,
              abs(location?.timestamp.timeIntervalSinceNow ?? 99) <= 1.6,
              (speed ?? 0) >= 15 else { return nil }
        return trafficCue?.title
    }
    var currentTrafficMarker: [(CGRect, String)] {
        if let title = trafficTitle, let cue = trafficCue { return [(cue.box, title)] }
        guard mode == .live, lateralEnabled, !stale, now - lastFrame < 0.5,
              abs(location?.timestamp.timeIntervalSinceNow ?? 99) <= 1.6, (speed ?? 0) >= 15 else { return [] }
        return lateralMarkers
    }
    private func checkTraffic(at time: Double) {
        let valid = now - time < 0.5 && abs(location?.timestamp.timeIntervalSinceNow ?? 99) <= 1.6
        if lateralEnabled {
            lateralMarkers = lateralWatch.update(road, speed: valid ? speed : nil, time: time)
        }
        guard trafficEnabled else { return }
        trafficCue = trafficWatch.observe(road, speed: valid ? speed : nil, at: time)
        if let box = trafficCue?.box { road.space?.highlight(box) }
    }
    private var sceneStart = 0
    var demoStep: Int { demoScene ?? (elapsed / 5) % 9 }
    private var queuePhase: Int { demoScene == nil ? elapsed % 5 : (elapsed - sceneStart) % 7 }
    var queueMessage: String? {
        if mode == .demo && demoStep == 4 {
            return queuePhase < 3 ? "模拟排队 · 本车静止" : "前车疑似移动 · 请观察"
        }
        guard mode == .live, queueEnabled, now < queueUntil, stoppedForQueue,
              !stale, LiveVision.current(lastFrame, at: now), QueueWatch.eligible(road) else { return nil }
        return "前车疑似移动 · 请观察"
    }
    private var stoppedForQueue: Bool {
        guard let fix = location, speed == 0, fix.timestamp >= began else { return false }
        return (0...0.3).contains(fix.speed) && (0...1).contains(fix.speedAccuracy)
            && abs(fix.timestamp.timeIntervalSinceNow) <= 1.6
    }
    private func checkQueue(at time: Double) {
        guard queueEnabled else { return }
        let stopped = stoppedForQueue && now - time < 0.5
        if !stopped || !QueueWatch.eligible(road) { queueUntil = 0 }
        guard queueWatch.observe(road, stopped: stopped, at: time) else { return }
        queueUntil = now + 2.5
        addEvent("前车疑似移动")
        if settings.speak && primaryRisk == nil && !voice.isSpeaking && incidentBanner == nil { speak("前车疑似移动，请观察", visual: true, lead: "前车疑似移动") }
    }

    func chooseScene(_ value: Int?) {
        guard mode == .demo else { return }
        sceneStart = elapsed
        demoScene = value.map { min(8, max(0, $0)) }
        simulate()
    }
    func removeTrips(_ ids: Set<UUID>) {
        trips.removeAll { ids.contains($0.id) }
        if let lastTrip, ids.contains(lastTrip.id) { self.lastTrip = nil }
        saveTrips()
    }
    private func saveTrips() {
        if let data = try? JSONEncoder().encode(trips) { UserDefaults.standard.set(data, forKey: "recentTrips") }
    }
    var active: Bool { mode == .live || mode == .demo }

    override init() {
        super.init()
        if let data = UserDefaults.standard.data(forKey: "preferences"),
           let prefs = try? JSONDecoder().decode(Settings.self, from: data) { settings = prefs }
        if let data = UserDefaults.standard.data(forKey: "recentTrips"),
           let history = try? JSONDecoder().decode([Trip].self, from: data) { trips = Array(history.prefix(60)) }
        voice.usesApplicationAudioSession = false
        gps.delegate = self
        gps.desiredAccuracy = kCLLocationAccuracyBestForNavigation
        gps.activityType = .automotiveNavigation
        camera.onReady = { [weak self] id, height, error in
            DispatchQueue.main.async {
                guard let self, self.run == id else { return }
                if let error { self.finish(); self.notice = error }
                else { self.captureHeight = height; self.ready = true }
            }
        }
        camera.onFrame = { [weak self] id, state, time in
            DispatchQueue.main.async {
                guard let self, self.run == id, self.mode == .live || self.mode == .aligning, time > self.lastFrame else { return }
                if self.mode == .live {
                    let remaining = LiveVision.lifetime - (self.now - time)
                    guard remaining > 0 else { self.expireVision(); return }
                    DispatchQueue.main.asyncAfter(deadline: .now() + remaining) { [weak self] in
                        guard let self, self.run == id, self.lastFrame == time else { return }
                        self.expireVision()
                    }
                } else if self.now - time >= 0.8 { return }
                self.lastFrame = time
                self.stale = false
                let attitude = self.attitude
                if self.mode == .aligning {
                    self.tilt = attitude?.roll
                    if let attitude, attitude.rotation > 0.35 || attitude.roll > 4 {
                        self.road = state.suppressingVision(attitude.roll > 4 ? .tilted : .moving)
                    } else { self.road = state }
                } else {
                    let error = state.lanes.map { $0.vanishingY - self.settings.horizon }
                    let reason = self.watch.observe(attitude, horizonError: error, time: time)
                    self.road = reason.map { state.suppressingVision($0) } ?? state
                    if self.road.condition != .normal || !self.road.hasModel {
                        self.clearVisualHistory()
                    }
                    self.coverageMeter.observe(self.road, captured: time, received: self.now)
                    self.checkTraffic(at: time)
                    self.checkQueue(at: time)
                    if let title = self.leadSpeech {
                        let valid = title == "前车疑似移动" ? self.queueMessage != nil :
                            self.rankedRisks.contains { $0.title == title }
                        if !valid {
                            if self.visualSpeech && self.voice.isSpeaking { self.voice.stopSpeaking(at: .immediate) }
                            self.leadSpeech = nil
                            self.visualSpeech = false
                        }
                    }
                    self.announce()
                }
                if self.road.condition.blocksVision { self.stats = FrameStats() }
                else { self.stats.append(start: time, end: self.now) }
            }
        }
        camera.onSegment = { [weak self] id, start in
            DispatchQueue.main.async {
                guard let self, self.mode == .live, start >= self.startedAt else { return }
                self.segment = (id, start)
            }
        }
        camera.onRecord = { [weak self] recording, pinned, message in
            DispatchQueue.main.async {
                guard let self, self.mode == .live else { return }
                self.recording = recording
                if !recording { self.segment = nil }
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
        guard mode == .parked, !saving, !openingCamera else { return }
        guard OrientationPolicy.current.isLandscape else { waitingForMount = true; return }
        waitingForMount = false
        openingCamera = true
        cameraDenied = false
        let token = UUID()
        run = token
        Task {
            let ok = await AVCaptureDevice.requestAccess(for: .video)
            openingCamera = false
            guard token == run, UIApplication.shared.applicationState != .background else { return }
            guard ok else { cameraDenied = true; notice = "请在系统设置中允许相机权限。"; return }
            let orientation = OrientationPolicy.current
            guard orientation.isLandscape else { waitingForMount = true; return }
            rotation = orientation == .landscapeLeft ? 180 : 0
            OrientationPolicy.lock(orientation)
            captureHeight = (allowRecording && fullHD) ? 1080 : 720
            if monitorMount && motion.isDeviceMotionAvailable {
                motion.deviceMotionUpdateInterval = 0.05
                motion.startDeviceMotionUpdates()
            }
            tilt = nil; stale = true; lastFrame = -.infinity
            mode = .aligning
            ready = false
            UIApplication.shared.isIdleTimerDisabled = true
            requestLocation()
            camera.start(id: token, mount: Mount(horizon: settings.horizon, laneWidth: laneWidth), rate: effectiveMode, live: false, record: false, quota: settings.quotaGB, angle: rotation, fullHD: allowRecording && fullHD)
        }
    }
    func startLive() {
        guard mode == .aligning, canStart else { return }
        let reference = attitude
        if let reference, reference.roll > 4 || reference.rotation > 0.35 { return }
        watch = MountWatch(origin: reference)
        run = UUID()
        stats = FrameStats()
        meter = TripMeter()
        coverageMeter = VisionMeter()
        tripEvents.removeAll()
        incidents = IncidentMonitor()
        segment = nil
        startedAt = now
        restUntil = -.infinity
        meters = nil; lastTrip = nil; focus = preferFocus
        lastFrame = -.infinity; stale = true
        began = Date(); elapsed = 0; mode = .live
        road = RoadState()
        if detectImpact && motion.isAccelerometerAvailable {
            let token = run
            motion.accelerometerUpdateInterval = 0.025
            motion.startAccelerometerUpdates(to: .main) { [weak self] sample, _ in
                guard let sample else { return }
                let a = sample.acceleration
                let magnitude = sqrt(a.x*a.x + a.y*a.y + a.z*a.z)
                let stamp = sample.timestamp
                Task { @MainActor [weak self] in
                    guard let self, self.mode == .live, self.run == token,
                          self.incidents.impact(g: magnitude, at: stamp) else { return }
                    self.addEvent(TripEvent.impact, protect: true)
                }
            }
        }
        let mount = Mount(height: settings.height, horizon: settings.horizon, calibrated: true, laneWidth: laneWidth, measureMotion: visualEnabled, detailedPaint: detailedPaint, detectUsers: detectUsers, lateral: Double(settings.lensPosition) / 100, enhancedLive: enhancedLive)
        camera.start(id: run, mount: mount, rate: effectiveMode, live: true, record: recordingPolicy == .automatic, quota: settings.quotaGB, angle: rotation, fullHD: allowRecording && fullHD)
    }
    func demo() {
        guard mode == .parked, !openingCamera, !saving else { return }
        stopLocation()
        began = Date(); elapsed = 0
        demoScene = nil; focus = preferFocus
        mode = .demo
        simulate()
    }
    private func simulate() {
        let step = demoStep
        speed = [68, 72, 66, 31, 0, 60, 25, 48, 72][step]
        let demoGap = [48.0, 40, 32, 24, 16, 12][mergePhase]
        road = RoadState(distance: [64.0, 24, 63, 32, 8 + Double(max(0, queuePhase - 2)) * 3, 46 - Double(mergePhase) * 7, 42, 36, demoGap][step],
                         lamp: step == 3 ? .red : nil, arrow: step == 3 ? .left : .straight,
                         edge: step == 2 ? .right : nil)
    }
    func finish(showSummary: Bool = false) {
        if motion.isAccelerometerActive { motion.stopAccelerometerUpdates() }
        if motion.isDeviceMotionActive { motion.stopDeviceMotionUpdates() }
        lateralWatch = LiveLateralWatch(); lateralMarkers = []
        trafficWatch = TrafficWatch(); trafficCue = nil; eventGate = RiskGate(); speechGate = RiskGate()
        lastBlocked = -.infinity
        stats = FrameStats()
        queueWatch = QueueWatch(); queueUntil = 0
        incidentBanner = nil; segment = nil
        watch = MountWatch(origin: nil)
        tilt = nil; powerSaving = false
        waitingForMount = false
        if mode == .live {
            let seconds = max(0, Int(now - startedAt))
            var result = meter.summary(start: began, elapsed: seconds)
            result.vision = coverageMeter.summary(at: now)
            result.events = tripEvents
            tripEvents.removeAll()
            if saveHistory && seconds >= 5 {
                trips = Trip.adding(result, to: trips)
                saveTrips()
            }
            if showSummary { lastTrip = result; sheet = .summary }
        }
        OrientationPolicy.unlock()
        showRest = false; meters = nil; focus = false; demoScene = nil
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
                self?.reload()
            }
        }
    }
    func tick() {
        if mode == .aligning || mode == .live {
            if ProcessInfo.processInfo.thermalState == .critical {
                finish(); notice = "手机温度过高，已停止相机，请待设备降温。"; return
            }
        }
        if mode == .aligning && now - lastFrame > 0.8 && !stale {
            road = RoadState(); stale = true; tilt = nil
        }
        if mode == .parked, let location, abs(location.timestamp.timeIntervalSinceNow) > 30 { self.location = nil }
        guard active else { return }
        if mode == .demo {
            elapsed = max(0, Int(Date().timeIntervalSince(began)))
            simulate(); return
        }
        if incidentBanner != nil && now >= bannerUntil { incidentBanner = nil }
        elapsed = max(0, Int(now - startedAt))
        if meter.restDue(elapsed: elapsed, minutes: restMinutes) {
            restUntil = now + 15
            if primaryRisk == nil && !voice.isSpeaking && settings.speak {
                speak("已持续监测\(restMinutes)分钟，请在合适地点停车休息")
            }
        }
        showRest = now < restUntil
        if !LiveVision.current(lastFrame, at: now) { expireVision() }
        if let location, abs(location.timestamp.timeIntervalSinceNow) > 3 {
            speed = nil; remaining = ""; meter.observe(kmh: nil, at: now)
        }
        warming = ProcessInfo.processInfo.thermalState == .serious
        powerSaving = ProcessInfo.processInfo.isLowPowerModeEnabled
    }
    func protectManually() {
        guard mode == .live, allowRecording, recording, !pinned else { return }
        camera.pin()
        addEvent(TripEvent.manual)
    }

    private func addEvent(_ title: String, protect: Bool = false, risk: RiskNotice? = nil) {
        guard mode == .live else { return }
        let time = now
        let clip = recording ? segment : nil
        let event = TripEvent(id: UUID(), seconds: max(0, time - startedAt), title: title,
                              speed: speed, clipID: clip?.id, offset: clip.map { max(0, time - $0.start) },
                              level: risk?.level, ttc: risk?.ttc, headway: risk?.headway)
        tripEvents.append(event)
        if tripEvents.count > 80 { tripEvents.removeFirst() }
        if protect {
            if autoProtect && allowRecording && recording { camera.pin(incident: true) }
            incidentBanner = title + " · 已标记"
            bannerUntil = time + 3
        }
    }

    private func announce() {
        guard mode == .live else { return }
        let items = rankedRisks
        let time = now
        for item in items {
            let base = RoadAlert(rawValue: item.title)
            if eventGate.record(item, at: time, cooldown: base == nil ? 8 : 9) {
                meter.countRisk()
                addEvent(item.title, risk: item)
            }
        }
        guard settings.speak, let top = items.first,
              speechGate.maySpeak(top, at: time, busy: voice.isSpeaking) else { return }
        if voice.isSpeaking { voice.stopSpeaking(at: .immediate) }
        speak(top.level == .urgent ? "紧急提醒，" + top.title : top.title, visual: top.title != RoadAlert.speed.rawValue,
              lead: [RoadAlert.near.rawValue, "前车距离快速缩短"].contains(top.title) ? top.title : nil)
    }
    private func speak(_ message: String, visual: Bool = false, lead: String? = nil) {
        leadSpeech = lead
        visualSpeech = visual
        let text = AVSpeechUtterance(string: message)
        text.voice = AVSpeechSynthesisVoice(language: "zh-CN")
        voice.speak(text)
    }
    func requestLocation() {
        needsGPS = true
        gps.desiredAccuracy = mode == .parked ? kCLLocationAccuracyBest : kCLLocationAccuracyBestForNavigation
        switch gps.authorizationStatus {
        case .notDetermined: gps.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse: denied = false; gps.startUpdatingLocation()
        default: denied = true; location = nil; speed = nil; meter.observe(kmh: nil, at: now)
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
        if mode == .live, !Driving.newerFix(loc.timestamp.timeIntervalSinceReferenceDate,
            than: location?.timestamp.timeIntervalSinceReferenceDate, now: Date.timeIntervalSinceReferenceDate) { return }
        if mode == .parked && abs(loc.timestamp.timeIntervalSinceNow) > 30 { return }
        location = loc
        guard mode == .live else { return }
        speed = Driving.speed(mps: loc.speed, accuracy: loc.speedAccuracy, age: -loc.timestamp.timeIntervalSinceNow)
        if loc.timestamp >= began {
            meter.observe(kmh: speed, at: loc.timestamp.timeIntervalSinceReferenceDate)
            if incidents.brake(kmh: speed, accuracy: loc.speedAccuracy, at: loc.timestamp.timeIntervalSinceReferenceDate) {
                addEvent(TripEvent.brake, protect: true)
            }
            meters = meter.sampled > 0 ? meter.meters : nil
        }
        remaining = prefersAmap ? "" : (route?.progress(loc) ?? "")
        announce()
    }
    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        guard needsGPS else { return }
        _ = incidents.brake(kmh: nil, accuracy: -1, at: 0)
        speed = nil; location = nil; remaining = ""; meter.observe(kmh: nil, at: now)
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
