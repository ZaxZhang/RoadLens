import AVFoundation
import CoreImage

struct ReviewFrame {
    let image: CGImage
    let time: Double
    let road: RoadState
    let cars: [TrackedCar]
    let lead: Int?
    let approach: Approach?
    let measured: Bool
    let street: StreetReading
    let entries: [Int: String]

    var observations: [String] {
        if road.condition.blocksVision { return road.condition == .recovering ? [] : [road.condition.rawValue] }
        var items = Array(entries.values)
        if !street.people.isEmpty { items.append("疑似行人") }
        if let speed = street.limit { items.append("疑似限速牌 · \(speed)") }
        if road.lamp == .red { items.append("疑似红灯") }
        if approach?.moved == true { items.append("疑似前车起步") }
        if let seconds = approach?.ttc, seconds < 3 { items.append("估算 TTC < 3 秒") }
        return items
    }
}

actor VideoReview {
    private let detector = Detector()
    private let context = CIContext(options: [.cacheIntermediates: false])
    private var reader: AVAssetReader?
    private var output: AVAssetReaderTrackOutput?
    private var transform = CGAffineTransform.identity
    private var street = StreetVision()
    private var lateral = ReplayLateralWatch()
    private var entry = EntryWatch()
    private var tracks = ReplayCarTracker()
    private var ranges = RangeHistory()
    private var travel = ReviewTravel()
    private var scoped: URL?
    deinit { scoped?.stopAccessingSecurityScopedResource() }

    func open(_ url: URL, from start: Double) async throws -> Double {
        if scoped == nil && url.startAccessingSecurityScopedResource() { scoped = url }
        let asset = AVURLAsset(url: url)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else { throw CocoaError(.fileReadCorruptFile) }
        let duration = try await asset.load(.duration)
        let length = duration.seconds
        let rotation = try await track.load(.preferredTransform)
        try Task.checkCancellation()
        guard length.isFinite, length > 0 else { throw CocoaError(.fileReadCorruptFile) }
        let source = try AVAssetReader(asset: asset)
        let video = AVAssetReaderTrackOutput(track: track, outputSettings: [
            kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
        ])
        guard source.canAdd(video) else { throw CocoaError(.fileReadUnsupportedScheme) }
        source.add(video)
        source.timeRange = CMTimeRange(start: CMTime(seconds: start, preferredTimescale: 60000), end: duration)
        reader?.cancelReading()
        guard source.startReading() else { throw source.error ?? CocoaError(.fileReadCorruptFile) }
        reader = source; output = video; transform = rotation
        street = StreetVision(); entry = EntryWatch(); lateral = ReplayLateralWatch()
        travel = ReviewTravel(); detector.reset(); tracks = ReplayCarTracker(); ranges = RangeHistory()
        return length
    }

    func next(mount: Mount, stationary: Bool) throws -> ReviewFrame? {
        try Task.checkCancellation()
        return try autoreleasepool {
            guard let sample = output?.copyNextSampleBuffer() else {
                if reader?.status == .completed { return nil }
                throw reader?.error ?? CocoaError(.fileReadCorruptFile)
            }
            guard let pixels = CMSampleBufferGetImageBuffer(sample) else { throw CocoaError(.fileReadCorruptFile) }
            let time = CMSampleBufferGetPresentationTimeStamp(sample).seconds
            let oriented = CIImage(cvPixelBuffer: pixels).transformed(by: transform)
            let box = oriented.extent
            let scale = min(1, 1280 / max(box.width, box.height))
            let frame = oriented.transformed(by: CGAffineTransform(translationX: -box.minX, y: -box.minY))
                .transformed(by: CGAffineTransform(scaleX: scale, y: scale))
            var camera = mount
            camera.calibrated = mount.calibrated && abs(box.width / box.height - 16.0/9) < 0.025
            guard time.isFinite, var road = detector.process(frame, mount: camera, now: time),
                  let image = context.createCGImage(frame, from: frame.extent) else { throw CocoaError(.fileReadCorruptFile) }
            travel.update(speed: road.visualSpeed, time: time)
            road.travelMetres = travel.metres
            let cars = tracks.update(detector.boxes, at: time, usable: road.condition == .normal && road.hasModel)
            let lead = cars.first { $0.rect == road.vehicle }?.id
            let result = ranges.observe(id: lead, distance: road.distance, at: time, stationary: stationary)
            let reading: StreetReading
            if road.condition.blocksVision {
                street = StreetVision()
                reading = StreetReading()
            } else { reading = street.scan(image, time: time) }
            var entries = entry.update(cars, lanes: road.lanes, time: time)
            let usable = road.condition == .normal && road.hasModel && !road.poseMismatch
            let movement = lateral.update(cars, lanes: usable ? road.lanes : nil, time: time,
                                          missing: tracks.missing, allowLineGap: usable)
            entries.merge(movement) { existing, _ in existing }
            return ReviewFrame(image: image, time: time, road: road, cars: cars, lead: lead,
                               approach: result, measured: camera.calibrated, street: reading, entries: entries)
        }
    }
}
