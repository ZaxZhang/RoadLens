import AVFoundation
import SwiftUI

final class Camera: NSObject, AVCaptureVideoDataOutputSampleBufferDelegate {
    let session = AVCaptureSession()
    private let setup = DispatchQueue(label: "camera.control", qos: .userInitiated)
    private let frames = DispatchQueue(label: "camera.frames", qos: .userInitiated)
    private let vision = DispatchQueue(label: "camera.vision", qos: .userInitiated)
    private let slot = DispatchSemaphore(value: 1)
    private let detector = Detector()
    private let output = AVCaptureVideoDataOutput()
    private let recorder = Recorder()
    private var configured = false
    private var fov = 0.0
    private var mount = Mount()
    private var last = -Double.infinity
    private var activeID: UUID?
    private var analyze = false

    var onFrame: ((UUID, RoadState, Double) -> Void)?
    var onReady: ((UUID, String?) -> Void)?
    var onRecord: ((Bool, Bool, String?) -> Void)? {
        didSet { recorder.onChange = onRecord }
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
        if let link = output.connection(with: .video) {
            if link.isVideoRotationAngleSupported(0) { link.videoRotationAngle = 0 }
            if link.isVideoStabilizationSupported { link.preferredVideoStabilizationMode = .off }
        }
        configured = true
    }
    private enum CameraError: LocalizedError {
        case noCamera
        var errorDescription: String? { "无法使用后置广角相机。请用 iPhone 真机，或先体验演示。" }
    }
    func start(id: UUID, mount: Mount, live: Bool, record: Bool, quota: Int) {
        setup.async {
            do {
                try self.configure()
                if !self.session.isRunning { self.session.startRunning() }
                guard self.session.isRunning else { throw CameraError.noCamera }
                if let input = self.session.inputs.first as? AVCaptureDeviceInput {
                    self.fov = Double(input.device.activeFormat.videoFieldOfView)
                }
                let fov = self.fov
                self.frames.async {
                    self.activeID = id
                    self.analyze = live
                    self.mount = mount
                    self.mount.fieldOfView = fov
                    self.vision.async { self.detector.reset() }
                    if record { self.recorder.start(quotaGB: quota) }
                    self.onReady?(id, nil)
                }
            } catch { self.onReady?(id, error.localizedDescription) }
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
    func pin() { frames.async { self.recorder.protect() } }

    func captureOutput(_ output: AVCaptureOutput, didOutput sample: CMSampleBuffer, from connection: AVCaptureConnection) {
        guard let id = activeID, analyze else { return }
        recorder.write(sample)
        let now = ProcessInfo.processInfo.systemUptime
        let hot = ProcessInfo.processInfo.thermalState.rawValue >= ProcessInfo.ThermalState.serious.rawValue
        guard now - last >= (hot ? 0.4 : 0.16), let buffer = CMSampleBufferGetImageBuffer(sample),
              slot.wait(timeout: .now()) == .success else { return }
        last = now
        let current = mount
        vision.async {
            defer { self.slot.signal() }
            autoreleasepool {
                if let result = self.detector.process(buffer, mount: current, now: now) {
                    self.onFrame?(id, result, now)
                }
            }
        }
    }
}

private final class LensView: UIView {
    override class var layerClass: AnyClass { AVCaptureVideoPreviewLayer.self }
    var preview: AVCaptureVideoPreviewLayer { layer as! AVCaptureVideoPreviewLayer }
}
struct CameraSurface: UIViewRepresentable {
    let session: AVCaptureSession
    func makeUIView(context: Context) -> UIView {
        let view = LensView()
        view.preview.session = session
        view.preview.videoGravity = .resizeAspect
        return view
    }
    func updateUIView(_ uiView: UIView, context: Context) {
        guard let link = (uiView as? LensView)?.preview.connection else { return }
        if link.isVideoRotationAngleSupported(0), link.videoRotationAngle != 0 { link.videoRotationAngle = 0 }
    }
}
