import AVFoundation

// Serializes an event arriving just after rollover with the asynchronous final move.
private final class ClipFinalizer {
    private let lock = NSLock()
    private let normal: URL
    private let kept: URL
    private var pinned: Bool
    private var finished = false
    init(_ file: URL, pinned: Bool) {
        let name = String(file.lastPathComponent.dropFirst("Writing-".count))
        normal = file.deletingLastPathComponent().appendingPathComponent(name)
        kept = file.deletingLastPathComponent().appendingPathComponent("Keep-" + name)
        self.pinned = pinned
    }
    func protect() throws {
        lock.lock(); defer { lock.unlock() }
        guard !pinned else { return }
        if finished { try FileManager.default.moveItem(at: normal, to: kept) }
        pinned = true
    }
    func finish(_ url: URL) throws {
        lock.lock(); defer { lock.unlock() }
        try FileManager.default.moveItem(at: url, to: pinned ? kept : normal)
        finished = true
    }
}

// Confined to the video sample queue. Finalizers have unique destination URLs.
// In-progress files stay out of retention.
final class Recorder {
    static let store = ClipStore(directory: URL.applicationSupportDirectory.appendingPathComponent("Clips", isDirectory: true))
    private let storage: ClipStore
    private lazy var stamp = VideoStamp()
    private var adaptor: AVAssetWriterInputPixelBufferAdaptor?
    private var wallStart = Date()
    private let uptime: () -> Double
    init(storage: ClipStore = Recorder.store, uptime: @escaping () -> Double = { ProcessInfo.processInfo.systemUptime }) {
        self.storage = storage
        self.uptime = uptime
    }

    private var writer: AVAssetWriter?
    private var input: AVAssetWriterInput?
    private var firstTime = CMTime.invalid
    private var pin = false
    private var previous: ClipFinalizer?
    private var window = IncidentWindow()
    private var segmentStart = 0.0
    var onSegment: ((UUID, Double) -> Void)?
    private var quota = 4
    private var enabled = false
    private var reportingStart = false
    var onSaved: ((String?) -> Void)?
    let pending = DispatchGroup()
    var onChange: ((Bool, Bool, String?) -> Void)?

    func start(quotaGB: Int) {
        guard !enabled else { return }
        previous = nil; window = IncidentWindow()
        enabled = true
        reportingStart = true
        quota = quotaGB
    }
    func protect() {
        guard enabled, writer != nil else { return }
        pin = true
        onChange?(true, true, nil)
    }
    func protectIncident() {
        guard enabled, writer != nil else { return }
        let now = uptime()
        window.mark(at: now)
        protect()
        if IncidentWindow.includesPrevious(elapsed: now - segmentStart) {
            do { try previous?.protect() }
            catch { onSaved?("上一段录像无法保护，请停车检查录像库。") }
        }
    }
    func stop(_ reason: String? = nil) {
        enabled = false
        close()
        onChange?(false, false, reason)
    }
    func write(_ sample: CMSampleBuffer) {
        guard enabled, CMSampleBufferDataIsReady(sample) else { return }
        let time = CMSampleBufferGetPresentationTimeStamp(sample)
        if firstTime.isValid, CMTimeSubtract(time, firstTime).seconds >= 60 {
            close()
            reportingStart = true
        }
        if writer == nil {
            do { try begin(sample, time: time) }
            catch { stop("无法录像 · " + error.localizedDescription); return }
        }
        guard let input, let writer, writer.status == .writing else {
            stop("录像意外中断，请检查存储空间。"); return
        }
        guard input.isReadyForMoreMediaData else { return }
        guard let source = CMSampleBufferGetImageBuffer(sample), let adaptor,
              let pool = adaptor.pixelBufferPool else { stop("录像时间戳初始化失败。"); return }
        var target: CVPixelBuffer?
        let date = wallStart.addingTimeInterval(CMTimeSubtract(time, firstTime).seconds)
        guard CVPixelBufferPoolCreatePixelBuffer(nil, pool, &target) == kCVReturnSuccess,
              let target, stamp.render(source, to: target, date: date) else {
            stop("录像时间戳写入失败。"); return
        }
        if !adaptor.append(target, withPresentationTime: time) {
            stop(writer.error?.localizedDescription ?? "视频写入失败。")
        } else if reportingStart {
            reportingStart = false
            let name = writer.outputURL.deletingPathExtension().lastPathComponent
            if let id = UUID(uuidString: String(name.dropFirst("Writing-".count))) {
                onSegment?(id, segmentStart)
            }
            onChange?(true, pin, nil)
        }
    }
    private func begin(_ sample: CMSampleBuffer, time: CMTime) throws {
        guard let buffer = CMSampleBufferGetImageBuffer(sample) else { throw CocoaError(.fileReadCorruptFile) }
        let output = try storage.nextURL(quotaGB: quota)
        let movie = try AVAssetWriter(outputURL: output, fileType: .mov)
        movie.movieFragmentInterval = CMTime(seconds: 5, preferredTimescale: 600)
        let settings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: CVPixelBufferGetWidth(buffer),
            AVVideoHeightKey: CVPixelBufferGetHeight(buffer),
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: (CVPixelBufferGetHeight(buffer) >= 1080 ? 8_000_000 : 5_000_000), AVVideoMaxKeyFrameIntervalKey: 48]
        ]
        let video = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        video.expectsMediaDataInRealTime = true
        guard movie.canAdd(video) else { throw CocoaError(.fileWriteUnknown) }
        movie.add(video)
        let pixels = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: video, sourcePixelBufferAttributes: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String: CVPixelBufferGetWidth(buffer),
            kCVPixelBufferHeightKey as String: CVPixelBufferGetHeight(buffer),
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any]
        ])
        guard movie.startWriting() else { throw movie.error ?? CocoaError(.fileWriteUnknown) }
        movie.startSession(atSourceTime: time)
        segmentStart = uptime()
        pin = window.includesNext(start: segmentStart)
        wallStart = Date(); adaptor = pixels
        firstTime = time; writer = movie; input = video
    }
    private func close() {
        guard let movie = writer else { return }
        let pinned = pin
        pin = false
        firstTime = .invalid
        if movie.status == .writing { input?.markAsFinished() }
        writer = nil; input = nil; adaptor = nil
        let notify = onSaved
        let group = pending
        group.enter()
        let url = movie.outputURL
        let destination = ClipFinalizer(url, pinned: pinned)
        previous = destination
        let finish = {
            defer { group.leave() }
            do {
                if movie.status != .completed {
                    try? FileManager.default.removeItem(at: url)
                    throw movie.error ?? CocoaError(.fileWriteUnknown)
                }
                try destination.finish(url)
                notify?(nil)
            } catch { notify?("片段保存失败 · " + error.localizedDescription) }
        }
        if movie.status == .writing { movie.finishWriting(completionHandler: finish) }
        else { finish() }
    }
}
