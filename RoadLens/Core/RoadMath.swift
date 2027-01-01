import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

// Normalized camera coordinates, top left origin. All distances are metres.
enum ObjectKind: Int { case car, bus, truck, signal, person, bicycle, motorcycle }
enum Lamp: String, CaseIterable { case red = "红", amber = "黄", green = "绿" }
enum Arrow: String, CaseIterable {
    case left = "左转", straight = "直行", right = "右转"
    var icon: String {
        switch self {
        case .left: return "arrow.turn.up.left"
        case .straight: return "arrow.up"
        case .right: return "arrow.turn.up.right"
        }
    }
}
struct Detection {
    let rect: CGRect
    let kind: ObjectKind
    let score: Double
}
struct Boundary {
    let slope: Double
    let intercept: Double
    func x(_ y: Double) -> Double { slope * y + intercept }
}
struct Lanes {
    let left, right: Boundary
    var vanishingY: Double { (left.intercept - right.intercept) / (right.slope - left.slope) }
    func width(_ y: Double) -> Double { right.x(y) - left.x(y) }
    var offset: Double { (0.5 - (left.x(1) + right.x(1)) / 2) / width(1) }
}
struct Mount: Equatable {
    var height = 1.3
    var horizon = 0.46
    var fieldOfView = 68.0
    var calibrated = false
    var laneWidth = 3.5
    var measureMotion = false
    var detailedPaint = false
    var detectUsers = false
    var lateral = 0.0 // rear lens displacement in metres, positive to vehicle right
    var inspectContinuity = false
    var detailedReview = false
    var enhancedLive = false
    var modelName: String { (reviewBottom != nil ? detailedReview : calibrated && enhancedLive) ? "RoadReview" : "RoadObjects" }
    var showLightRows = false
    var inspectPatches = false
    func patchesAllowed(_ road: RoadState) -> Bool {
        inspectPatches && reviewBottom != nil && road.hasModel && road.condition == .normal &&
            !road.poseMismatch && !road.paintConflict && road.lanes != nil
    }
    var reviewBottom: Double? = nil

    func probableHood(_ box: CGRect) -> Bool {
        box.minY >= 0.60 && box.maxY >= 0.94 && box.width >= 0.55 &&
        box.width > 1.65 * box.height && abs(box.midX - 0.5) < 0.20
    }

    func matchesRoad(_ lines: Lanes) -> Bool {
        let fy = 0.5 / tan(fieldOfView * .pi / 360) * 16 / 9
        let pitch = atan((0.5 - horizon) / fy)
        let inferred = (lines.right.slope - lines.left.slope) * height * 16 / (9 * cos(pitch))
        return abs(lines.vanishingY - horizon) <= 0.023 &&
            abs(inferred - laneWidth) <= laneWidth * 0.20
    }

    func vehicleOffset(_ lanes: Lanes) -> Double {
        guard (2.8...4.2).contains(laneWidth), abs(lateral) <= 0.4 else { return lanes.offset }
        return lanes.offset - lateral / laneWidth
    }

    // Sensitivity to vertical localization in the 352-row network input.
    // This is a perturbation check, not a statistical error bound.
    func rangeSensitivity(bottom: Double) -> Double? {
        let rowShift = 2.0 / 352
        guard calibrated, (35...100).contains(fieldOfView), (0.8...2.4).contains(height),
              bottom > horizon + rowShift, bottom < 0.98 else { return nil }
        let fy = 0.5 / tan(fieldOfView * .pi / 360) * 16 / 9
        let pitch = (0.5 - horizon) / fy
        func projected(_ y: Double) -> Double {
            height * (fy - (y - 0.5) * pitch) / (y - horizon)
        }
        let base = projected(bottom)
        return max(abs(projected(bottom - rowShift) - base), abs(projected(bottom + rowShift) - base))
    }

    func range(to rect: CGRect, lanes: Lanes) -> Double? {
        let bottom = rect.maxY
        guard calibrated, (35...100).contains(fieldOfView),
              abs(lanes.vanishingY - horizon) < 0.045, bottom > horizon + 0.028,
              bottom < 0.98, rect.minX > 0.01, rect.maxX < 0.99,
              lanes.width(bottom) > 0.036 else { return nil }
        let laneCenter = (lanes.left.x(bottom) + lanes.right.x(bottom)) / 2
        guard abs(rect.midX - laneCenter) < 0.42 * lanes.width(bottom) else { return nil }
        // Ground-plane ray intersection with pitch compensation. No slope correction.
        let focal = 0.5 / tan(fieldOfView * .pi / 360)
        let fy = focal * 16 / 9
        let pitchTangent = (0.5 - horizon) / fy
        let distance = height * (fy - (bottom - 0.5) * pitchTangent) / (bottom - horizon)
        let impliedWidth = distance * rect.width / focal
        guard (3...80).contains(distance), (1.05...3.5).contains(impliedWidth) else { return nil }
        return distance
    }
}
enum RoadAlert: String, Equatable {
    case near = "注意前车距离", left = "接近左侧车道线", right = "接近右侧车道线"
    case speed = "超过设定速度", light = "前方疑似红灯"
}

struct RoadState {
    var singlePaint: PaintTrace? = nil
    var patchCurves = [PaintTrace]()
    var paintConflict = false
    var condition: ViewCondition = .normal
    var space: RoadSpace? = nil
    var lanes: Lanes?
    var vehicle: CGRect?
    var distance: Double?
    var lamp: Lamp?
    var arrow: Arrow?
    var edge: RoadAlert?
    var rangeSensitivity: Double?
    var leadSamples = 0
    var usingEnhanced = false
    var reviewFallback = false
    var hasModel = true
    var suggestion: MountSuggestion?
    var visualSpeed: Double?
    var lightRow: CGRect?
    var horizonHint: Double?
    var poseMismatch = false
    var travelMetres = 0.0
    var continuityBoxes = [CGRect]()
    var nightCandidates = [CGRect]()
    var fragments = [StripeFragment]()
    var markings = [Boundary]()
    var visibleBottom = 0.94
    var boxes = [CGRect]()
    var users = [RoadUser]()
    var traces = [PaintTrace]()
}
struct Settings: Codable, Equatable {
    // Optional so installations from before vehicle selection keep all preferences.
    var vehicleData: Vehicles?
    var lensCM: Int?
    var lensPosition: Int {
        get { min(40, max(-40, lensCM ?? 0)) }
        set { lensCM = min(40, max(-40, newValue)) }
    }
    var lensLabel: String {
        lensPosition == 0 ? "居中" : (lensPosition < 0 ? "左 " : "右 ") + String(abs(lensPosition)) + " cm"
    }
    var seconds = 3.0
    var laneWarning = true
    var gapWarning = true
    var redWarning = true
    var speak = true
    var speedLimit = 0
    var autoRecord = true
    var quotaGB = 4
    var height = 1.3
    var horizon = 0.46
}

enum Driving {
    static func newerFix(_ time: Double, than previous: Double?, now: Double) -> Bool {
        guard time.isFinite, now.isFinite, time <= now + 1 else { return false }
        guard let previous, previous.isFinite, previous <= now + 1 else { return true }
        return time > previous
    }
    static func speed(mps: Double, accuracy: Double, age: Double) -> Double? {
        guard (0...100).contains(mps), (0...3).contains(accuracy),
              (-1...1.6).contains(age) else { return nil }
        return mps < 0.7 ? 0 : mps * 3.6
    }
    static func reference(kmh: Double?, seconds: Double) -> Int? {
        guard let kmh, (3...360).contains(kmh), (2...6).contains(seconds) else { return nil }
        return Int(ceil(kmh * seconds / 3.6))
    }
    static func alert(_ state: RoadState, kmh: Double?, settings: Settings) -> RoadAlert? {
        alerts(state, kmh: kmh, settings: settings).first
    }
    static func alerts(_ state: RoadState, kmh: Double?, settings: Settings) -> [RoadAlert] {
        guard let kmh, (0...360).contains(kmh) else { return [] }
        var result = [RoadAlert]()
        guard state.hasModel, state.condition == .normal, !state.poseMismatch else {
            return settings.speedLimit > 0 && kmh > Double(settings.speedLimit) ? [.speed] : []
        }
        if settings.gapWarning, kmh >= 15, let distance = state.distance,
           distance > 0, distance < kmh / 3.6 * settings.seconds { result.append(.near) }
        if settings.laneWarning, kmh >= 50, let edge = state.edge { result.append(edge) }
        if settings.redWarning, kmh >= 5, state.lamp == .red { result.append(.light) }
        if settings.speedLimit > 0, kmh > Double(settings.speedLimit) { result.append(.speed) }
        return result
    }
}

// Input is the raw [1,4620,11] output of the bundled YOLOX Tiny model.
enum Decoder {
    static func overlapsVehicle(_ a: CGRect, _ b: CGRect) -> Bool {
        if iou(a,b) > 0.30 { return true }
        let overlap = a.intersection(b)
        let smaller = min(a.width*a.height,b.width*b.height)
        return smaller > 0 && !overlap.isNull && overlap.width*overlap.height >= 0.90*smaller
    }

    static func additionalVehicles(_ boosted: [Detection], original: [CGRect], bottom: Double, mount: Mount) -> [CGRect] {
        var extra = [CGRect]()
        for d in boosted.sorted(by: { $0.score > $1.score }) where d.kind != .signal && d.score >= 0.60 {
            let box = d.rect
            guard box.midY < bottom, box.maxY > 0.35, !mount.probableHood(box),
                  box.width > 0, box.height > 0, !(original + extra).contains(where: { overlapsVehicle(box,$0) }) else { continue }
            extra.append(box)
        }
        return extra
    }

    static let reviewFloor = 0.22
    static func reviewDetections(_ value: (Int, Int) -> Double) -> [Detection] {
        decodeRows(vehicleFloor: reviewFloor, skip: { _ in false }, value: value)
    }
    static let rows = 4620
    static func users(_ value: (Int, Int) -> Double) -> [Detection] {
        decodeRows(users: true, skip: { _ in false }, value: value)
    }
    static func decode(_ value: (Int, Int) -> Double) -> [Detection] {
        decodeRows(skip: { _ in false }, value: value)
    }

    // Reject background rows four scores at a time. Use the lowest threshold
    // rounded down so borderline Float scores still go to the Double checks.
    static func decode(_ values: UnsafePointer<Float>, rowStep: Int, colStep: Int) -> [Detection] {
        guard colStep == 1, rowStep >= 8 else {
            return decode { Double(values[$0 * rowStep + $1 * colStep]) }
        }
        let floor = SIMD4<Float>(repeating: Float(0.32).nextDown)
        return decodeRows(skip: { row in
            let scores = UnsafeRawPointer(values + row * rowStep + 4).loadUnaligned(as: SIMD4<Float>.self)
            return !any(scores .>= floor)
        }, value: { Double(values[$0 * rowStep + $1]) })
    }

    @inline(__always)
    private static func decodeRows(users: Bool = false, vehicleFloor: Double = 0.42, skip: (Int) -> Bool, value: (Int, Int) -> Double) -> [Detection] {
        var candidates = [Detection]()
        var row = 0
        for stride in [8, 16, 32] {
            let w = 640 / stride, h = 352 / stride
            for i in 0..<(w * h) {
                defer { row += 1 }
                if skip(row) { continue }
                var best = 0.0, label = 0
                for col in (users ? 4..<7 : 0..<4) {
                    let score = value(row, col + 4)
                    if score > best { label = col; best = score }
                }
                guard let kind = ObjectKind(rawValue: label), best <= 1,
                      best >= (users ? 0.50 : (kind == .signal ? 0.32 : vehicleFloor)) else { continue }
                let x = (Double(i % w) + value(row, 0)) / Double(w)
                let y = (Double(i / w) + value(row, 1)) / Double(h)
                let width = exp(value(row, 2)) / Double(w), height = exp(value(row, 3)) / Double(h)
                guard (0...1).contains(x), (0...1).contains(y),
                      (0.006...1).contains(width), (0.012...1).contains(height) else { continue }
                let box = CGRect(x: x - width / 2, y: y - height / 2, width: width, height: height)
                candidates.append(Detection(rect: box, kind: kind, score: best))
            }
        }
        var kept = [Detection]()
        for d in candidates.sorted(by: { $0.score > $1.score }) {
            if kept.contains(where: { (users ? $0.kind == d.kind : ($0.kind == .signal) == (d.kind == .signal)) && iou($0.rect, d.rect) > 0.45 }) { continue }
            kept.append(d)
            if kept.count == 24 { break }
        }
        return kept
    }
    static func iou(_ a: CGRect, _ b: CGRect) -> Double {
        let overlap = a.intersection(b)
        guard !overlap.isNull else { return 0 }
        let area = overlap.width * overlap.height
        return area / max(0.000001, a.width * a.height + b.width * b.height - area)
    }
}

/// Camera overlay geometry only. Never extrapolate a measured trace beyond its samples.
struct RoadRibbon {
    let left: [CGPoint]
    let right: [CGPoint]
    let fill: [CGPoint]

    init(_ state: RoadState) {
        if state.paintConflict { left = []; right = []; fill = []; return }
        if let line = state.singlePaint, state.traces.isEmpty, state.lanes != nil,
           state.condition == .normal, !state.poseMismatch {
            let points = line.points.filter { $0.y <= state.visibleBottom }
            left = line.index == 0 ? points : []
            right = line.index == 1 ? points : []
            fill = []
            return
        }
        func side(_ index: Int) -> [CGPoint] {
            if let trace = state.traces.first(where: { $0.index == index }) {
                return trace.points.filter { $0.y <= state.visibleBottom }
            }
            guard let pair = state.lanes else { return [] }
            let line = index == 0 ? pair.left : pair.right
            let top = max(0.36, pair.vanishingY + 0.045)
            guard top < state.visibleBottom else { return [] }
            return [top,state.visibleBottom].map { CGPoint(x: line.x($0), y: $0) }
        }
        let a = side(0), b = side(1)
        left = a
        right = b
        guard state.lanes != nil, state.condition == .normal, !state.poseMismatch,
              let a0 = a.first, let a1 = a.last, let b0 = b.first, let b1 = b.last else { fill = []; return }
        let start = max(a0.y,b0.y), end = min(a1.y,b1.y)
        guard end-start > 0.05 else { fill = []; return }
        func sample(_ points: [CGPoint], _ y: CGFloat) -> CGPoint? {
            guard let i = points.firstIndex(where: { $0.y >= y }) else { return nil }
            let p = points[i]
            if i == 0 || p.y == y { return p }
            let q = points[i-1]
            guard p.y > q.y else { return nil }
            return CGPoint(x:q.x+(p.x-q.x)*(y-q.y)/(p.y-q.y),y:y)
        }
        var l = [CGPoint](), r = [CGPoint]()
        for i in 0...24 {
            let y = i == 24 ? end : start + (end-start)*CGFloat(i)/24
            guard let x = sample(a,y), let z = sample(b,y), z.x-x.x > 0.015 else { fill = []; return }
            l.append(x); r.append(z)
        }
        fill = l + r.reversed()
    }
}
