import AVFoundation
import CoreImage
import CoreML

/// Used only from the analysis queue. The resize matches the model's BGR image input.
final class Detector {
    private let context = CIContext(options: [.cacheIntermediates: false])
    private var buffer: CVPixelBuffer?
    private var continuity = ReviewContinuity()
    private var tracker = RoadTracker()
    private var quality = ImageGate()
    private var paintMonitor = PaintMonitor()
    private var patchWatch = PatchWatch()
    private var paintTime = -Double.infinity
    private var crossing = CrossingWatch()
    private var model: MLModel?
    private var requested: String?
    private var fallback = false

    private func load(_ name: String) -> MLModel? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "mlmodelc") else { return nil }
        let config = MLModelConfiguration()
        config.computeUnits = .all
        return try? MLModel(contentsOf: url, configuration: config)
    }

    private func selectModel(_ mount: Mount) {
        guard requested != mount.modelName else { return }
        resetTracking()
        requested = mount.modelName
        model = nil
        model = load(mount.modelName)
        fallback = model == nil && mount.modelName == "RoadReview"
        if fallback { model = load("RoadObjects") }
    }

    private(set) var predictionCount = 0
    private(set) var boxes = [CGRect]()
    private var hoodHistory = HoodEvidence()
    func resetTracking() {
        patchWatch = PatchWatch()
        hoodHistory = HoodEvidence()
        continuity = ReviewContinuity()
        paintMonitor = PaintMonitor()
        tracker = RoadTracker()
        boxes = []
        crossing = CrossingWatch()
    }
    func reset() { resetTracking(); quality = ImageGate() }

    func process(_ source: CVPixelBuffer, mount: Mount, now: Double) -> RoadState? {
        process(CIImage(cvPixelBuffer: source), mount: mount, now: now)
    }

    func process(_ image: CIImage, mount: Mount, now: Double) -> RoadState? {
        if buffer == nil {
            let attrs = [kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any]] as CFDictionary
            CVPixelBufferCreate(nil, 640, 352, kCVPixelFormatType_32BGRA, attrs, &buffer)
        }
        guard let buffer else { return nil }
        let scaled = image.transformed(by: CGAffineTransform(scaleX: 640 / image.extent.width, y: 352 / image.extent.height))
        context.render(scaled, to: buffer)
        boxes = []
        guard let qualitySample = read(buffer, { $0.condition() }) else { return nil }
        let condition = quality.check(qualitySample, time: now)
        selectModel(mount)
        if condition.blocksVision {
            resetTracking()
            var paused = RoadState()
            paused.hasModel = model != nil
            paused.condition = condition
            return paused
        }
        // Release the CPU read lock before handing the buffer to Core ML.
        predictionCount += 1
        let inspect = mount.reviewBottom != nil && mount.inspectContinuity && mount.modelName == "RoadReview" && !fallback
        let result = try? predict(buffer, users: mount.detectUsers && condition == .normal, inspect: inspect)
        let objects = result?.vehicles
        let users = result?.users ?? []
        var hoodEdge: Double?
        guard var state = read(buffer, { frame -> RoadState in
            if mount.reviewBottom != nil, objects != nil {
                hoodEdge = hoodHistory.observe(frame, at: now)
            } else { hoodHistory = HoodEvidence() }
            let filtered = objects?.filter { !HoodEvidence.rejects($0, edge: hoodEdge) }
            var road = tracker.analyze(frame, objects: filtered, mount: mount, now: now)
            if mount.reviewBottom != nil, objects != nil, condition == .normal {
                let masks = road.boxes + users.map(\.rect)
                road.traces = frame.reviewTraces(road, masks: masks)
                if let left = road.traces.first(where: { $0.index == 0 }),
                   let right = road.traces.first(where: { $0.index == 1 }),
                   !PaintTrace.compatible(left,right) {
                    road.paintConflict = true
                    road.traces.removeAll()
                }
            } else if mount.detailedPaint, let lanes = road.lanes, objects != nil, condition == .normal {
                if now <= paintTime || now - paintTime > 0.5 { paintMonitor = PaintMonitor() }
                paintTime = now
                var masks = road.boxes + users.map(\.rect)
                if mount.reviewBottom == nil, road.visibleBottom < 0.94 {
                    masks.append(CGRect(x: 0, y: road.visibleBottom, width: 1, height: 1 - road.visibleBottom))
                }
                let lines = frame.liveTraces(lanes: lanes, masks: masks, bottom: road.visibleBottom)
                road.traces = paintMonitor.update(lines)
                road.singlePaint = paintMonitor.single
            } else { paintMonitor = PaintMonitor() }
            if condition == .normal, objects != nil, mount.patchesAllowed(road), let lanes = road.lanes {
                let masks = road.boxes + users.map(\.rect)
                var found = [PaintTrace]()
                for (index,seed) in [lanes.left,lanes.right].enumerated() {
                    let hits = frame.patchHits(seed:seed,horizon:lanes.vanishingY,bottom:road.visibleBottom,masks:masks)
                    if let curve = LanePatch.fit(hits,index:index,seed:seed) { found.append(curve) }
                }
                road.patchCurves = patchWatch.update(found,time:now)
            } else { patchWatch = PatchWatch() }
            return road
        }) else { return nil }
        // The source was consumed by the tracker. Modify only our private
        // resize buffer, overwritten by render on the next call.
        if mount.reviewBottom != nil, condition == .dim, objects != nil, liftShadows(buffer) {
            predictionCount += 1
            if let second = try? predict(buffer, users: false) {
                state.nightCandidates = Decoder.additionalVehicles(second.vehicles.filter { !HoodEvidence.rejects($0, edge: hoodEdge) }, original: state.boxes,
                    bottom: state.visibleBottom, mount: mount)
            }
        }
        if inspect, let result {
            let extra = continuity.update(result.inspection.filter { !HoodEvidence.rejects($0, edge: hoodEdge) }, mount: mount, bottom: state.visibleBottom, time: now)
            let existing = state.boxes + state.nightCandidates
            state.continuityBoxes = extra.filter { candidate in
                !existing.contains { Decoder.overlapsVehicle(candidate,$0) }
            }.map { $0.intersection(CGRect(x: 0, y: 0, width: 1, height: state.visibleBottom)) }
        } else { continuity = ReviewContinuity() }
        state.reviewFallback = fallback
        state.condition = condition
        boxes = state.boxes
        state.users = crossing.update(result?.users ?? [], lanes: state.lanes, time: now)
        if objects != nil && !state.poseMismatch {
            let visible = mount.reviewBottom == nil && state.visibleBottom >= 0.94 ? boxes : boxes.filter { $0.maxY < state.visibleBottom }
            state.space = RoadSpace.project(state, boxes: visible, mount: mount)
        }
        return state
    }

    private static let curve = (0...255).map { UInt8(255 * pow(Double($0)/255, 0.55)) }
    private func liftShadows(_ buffer: CVPixelBuffer) -> Bool {
        guard CVPixelBufferLockBaseAddress(buffer, []) == kCVReturnSuccess else { return false }
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let address = CVPixelBufferGetBaseAddress(buffer) else { return false }
        for y in 0..<352 {
            let row = address.advanced(by: y * CVPixelBufferGetBytesPerRow(buffer)).assumingMemoryBound(to: UInt8.self)
            for i in Swift.stride(from: 0, to: 640*4, by: 4) {
                for c in 0..<3 { row[i+c] = Self.curve[Int(row[i+c])] }
            }
        }
        return true
    }

    private func read<T>(_ buffer: CVPixelBuffer, _ body: (Pixels) -> T) -> T? {
        guard CVPixelBufferLockBaseAddress(buffer, .readOnly) == kCVReturnSuccess else { return nil }
        defer { CVPixelBufferUnlockBaseAddress(buffer, .readOnly) }
        guard let address = CVPixelBufferGetBaseAddress(buffer) else { return nil }
        return body(Pixels(data: address.assumingMemoryBound(to: UInt8.self),
                           stride: CVPixelBufferGetBytesPerRow(buffer), width: 640, height: 352))
    }

    private enum PredictionError: Error { case unavailable, format }
    private func predict(_ buffer: CVPixelBuffer, users: Bool, inspect: Bool = false) throws -> (vehicles: [Detection], users: [Detection], inspection: [Detection]) {
        guard let model else { throw PredictionError.unavailable }
        let input = try MLDictionaryFeatureProvider(dictionary: ["image": MLFeatureValue(pixelBuffer: buffer)])
        let result = try model.prediction(from: input)
        guard let output = result.featureValue(for: "predictions")?.multiArrayValue,
              output.count == Decoder.rows * 11, output.shape.count >= 2,
              output.shape.last?.intValue == 11, output.shape.dropLast().last?.intValue == Decoder.rows,
              output.dataType == .float32 else { throw PredictionError.format }
        let rowStep = output.strides[output.strides.count - 2].intValue
        let colStep = output.strides[output.strides.count - 1].intValue
        let values = output.dataPointer.assumingMemoryBound(to: Float.self)
        let vehicles = Decoder.decode(values, rowStep: rowStep, colStep: colStep)
        let people = users ? Decoder.users { Double(values[$0 * rowStep + $1 * colStep]) } : []
        // Separate decoding keeps weak candidates out of the ordinary NMS and distance path.
        let inspection = inspect ? Decoder.reviewDetections { Double(values[$0 * rowStep + $1 * colStep]) } : []
        return (vehicles, people, inspection)
    }
}
