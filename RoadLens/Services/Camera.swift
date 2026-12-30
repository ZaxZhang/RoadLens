@preconcurrency import AVFoundation
import SwiftUI

// A retained frame is shared for read-only image analysis. Never edit camera pixels in place.
private struct ReadOnlyFrame: @unchecked Sendable {
    let pixels: CVPixelBuffer
}

final class Camera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    let session = AVCaptureSession()
    private let setup = DispatchQueue(label: "camera.control", qos: .userInitiated)
    private let frames = DispatchQueue(label: "camera.frames", qos: .userInitiated)
    private let vision = DispatchQueue(label: "camera.vision", qos: .userInitiated)
    private let slot = DispatchSemaphore(value: 1)
    private let detector = Detector()
    private var budget = LiveModelBudget()
    private let output = AVCaptureVideoDataOutput()
    private let recorder = Recorder()
    private var configured = false
    private var fov = 0.0
    private var mount = Mount()
    private var rate = AnalysisMode.balanced
    private var previousPTS = -Double.infinity
    private var last = -Double.infinity
    private var activeID: UUID?
    private var analyze = false

    var onFrame: ((UUID, RoadState, Double) -> Void)?
    var onReady: ((UUID, Int, String?) -> Void)?
    var onRecord: ((Bool, Bool, String?) -> Void)? {
        didSet { recorder.onChange = onRecord }
    }
    var onSegment: ((UUID, Double) -> Void)? {
        didSet { recorder.onSegment = onSegment }
    }
    var onSaved: ((String?) -> Void)? {
        didSet { recorder.onSaved = onSaved }
    }

    private func configure() throws {
        guard !configured else { return }
        guard let device = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
        else { throw CameraError.noCamera }
        let input = try AVCaptureDeviceInput(device: device)
        session.beginConfiguration()
        session.automaticallyConfiguresApplicationAudioSession = false
        defer { session.commitConfiguration() }
        guard session.canSetSessionPreset(.hd1280x720), session.canAddInput(input) else { throw CameraError.noCamera }
        session.sessionPreset = .hd1280x720
        session.addInput(input)
        output.alwaysDiscardsLateVideoFrames = true
        output.setSampleBufferDelegate(self, queue: frames)
        guard session.canAddOutput(output) else { session.removeInput(input); throw CameraError.noCamera }
        session.addOutput(output)
        let formats = output.availableVideoPixelFormatTypes
        if let format = [kCVPixelFormatType_420YpCbCr8BiPlanarFullRange, kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange].first(where: formats.contains) {
            output.videoSettings = [kCVPixelBufferPixelFormatTypeKey as String: format]
        }
        configured = true
    }

    private func prepareCapture(angle: CGFloat, fullHD: Bool) throws -> Int {
        session.beginConfiguration()
        defer { session.commitConfiguration() }
        let useHD = fullHD && session.canSetSessionPreset(.hd1920x1080)
        session.sessionPreset = useHD ? .hd1920x1080 : .hd1280x720
        guard let link = output.connection(with: .video),
              link.isVideoRotationAngleSupported(angle) else { throw CameraError.noCamera }
        // Physically rotate the pixels once. Recording and detection receive the same upright frame.
        link.videoRotationAngle = angle
        if link.isVideoStabilizationSupported { link.preferredVideoStabilizationMode = .off }
        return useHD ? 1080 : 720
    }
    private enum CameraError: LocalizedError {
        case noCamera
        var errorDescription: String? { "无法使用后置广角相机。请用 iPhone 真机，或先体验演示。" }
    }
    func start(id: UUID, mount: Mount, rate: AnalysisMode, live: Bool, record: Bool, quota: Int, angle: CGFloat, fullHD: Bool) {
        setup.async {
            do {
                try self.configure()
                let height: Int
                if live {
                    height = self.session.sessionPreset == .hd1920x1080 ? 1080 : 720
                } else {
                    height = try self.prepareCapture(angle: angle, fullHD: fullHD)
                }
                if !self.session.isRunning { self.session.startRunning() }
                guard self.session.isRunning else { throw CameraError.noCamera }
                if let input = self.session.inputs.first as? AVCaptureDeviceInput {
                    self.fov = Double(input.device.activeFormat.videoFieldOfView)
                }
                let fov = self.fov
                self.frames.async {
                    self.last = -.infinity
                    self.previousPTS = -.infinity
                    self.activeID = id
                    self.analyze = live
                    self.rate = rate
                    self.mount = mount
                    self.mount.fieldOfView = fov
                    self.vision.async { self.budget = LiveModelBudget(); self.detector.reset() }
                    if record { self.recorder.start(quotaGB: quota) }
                    self.onReady?(id, height, nil)
                }
            } catch { self.onReady?(id, 0, error.localizedDescription) }
        }
    }
    func stop(completion: @escaping () -> Void) {
        setup.async {
            self.frames.sync {
                self.activeID = nil
                self.recorder.stop()
                self.recorder.pending.notify(queue: .main, execute: completion)
            }
            if self.session.isRunning { self.session.stopRunning() }
        }
    }
    func record(_ value: Bool, quota: Int) {
        frames.async {
            guard self.activeID != nil, self.analyze else { return }
            if value { self.recorder.start(quotaGB: quota) } else { self.recorder.stop() }
        }
    }
    func pin(incident: Bool = false) {
        frames.async {
            if incident { self.recorder.protectIncident() }
            else { self.recorder.protect() }
        }
    }

    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let id = activeID else { return }
        let timestamp = CMSampleBufferGetPresentationTimeStamp(sample).seconds
        guard timestamp.isFinite else { return }
        let arrival = ProcessInfo.processInfo.systemUptime
        let clockTime = session.synchronizationClock.map { CMClockGetTime($0).seconds }
        if analyze { recorder.write(sample) }
        guard let clockTime,
              let captured = LiveVision.captureTime(pts: timestamp, sessionNow: clockTime, uptime: arrival) else { return }
        let now = ProcessInfo.processInfo.systemUptime
        guard LiveVision.current(captured, at: now) else { return }
        let system = ProcessInfo.processInfo
        let interval = AnalysisRate.interval(heat: system.thermalState.rawValue, lowPower: system.isLowPowerModeEnabled, mode: rate)
        guard now - last >= interval, let buffer = CMSampleBufferGetImageBuffer(sample),
              slot.wait(timeout: .now()) == .success else { return }
        let discontinuity = timestamp <= previousPTS || timestamp - previousPTS >= LiveVision.lifetime
        previousPTS = timestamp
        last = now
        let requestedMount = mount
        let image = ReadOnlyFrame(pixels: buffer)
        vision.async {
            defer { self.slot.signal() }
            autoreleasepool {
                if discontinuity { self.detector.resetTracking() }
                guard LiveVision.current(captured, at: ProcessInfo.processInfo.systemUptime) else {
                    self.detector.resetTracking()
                    return
                }
                let info = ProcessInfo.processInfo
                let current = self.budget.select(requestedMount, heat: info.thermalState.rawValue,
                                                 lowPower: info.isLowPowerModeEnabled)
                let enhanced = current.modelName == "RoadReview"
                let result = self.detector.process(image.pixels, mount: current, now: timestamp)
                if enhanced {
                    self.budget.record(age: info.systemUptime - captured,
                                       failed: result?.hasModel != true || result?.reviewFallback == true)
                }
                if let result {
                    var checked = LiveVision.validated(result, mount: current)
                    checked.usingEnhanced = enhanced && !result.reviewFallback && result.hasModel
                    guard LiveVision.current(captured, at: ProcessInfo.processInfo.systemUptime) else {
                        self.detector.resetTracking()
                        return
                    }
                    if current.calibrated && (!checked.hasModel || checked.condition != .normal) {
                        self.detector.resetTracking()
                    }
                    self.onFrame?(id, checked, captured)
                } else { self.detector.resetTracking() }
            }
        }
    }
}

private final class LensView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
    var angle: CGFloat = 0

    func updateRotation() {
        guard let link = preview.connection else { return }
        if link.isVideoRotationAngleSupported(angle), link.videoRotationAngle != angle {
            link.videoRotationAngle = angle
        }
    }
    override func layoutSubviews() {
        super.layoutSubviews()
        updateRotation()
    }
}

struct CameraSurface: UIViewRepresentable {
    let session: AVCaptureSession
    let angle: CGFloat
    let ready: Bool
    func makeUIView(context: Context) -> UIView {
        let view = LensView()
        view.angle = angle
        view.preview.session = session
        view.preview.videoGravity = .resizeAspect
        view.updateRotation()
        return view
    }
    func updateUIView(_ uiView: UIView, context: Context) {
        guard let view = uiView as? LensView else { return }
        view.angle = angle
        if ready { view.updateRotation() }
    }
}
