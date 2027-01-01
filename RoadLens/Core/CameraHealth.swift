import Foundation

enum ViewCondition: String {
    case normal = "画面可用"
    case dim = "光线较暗"
    case dark = "过暗或遮挡"
    case glare = "强光过曝"
    case covered = "疑似遮挡"
    case blurred = "模糊或纹理不足"
    case recovering = "画面恢复中"
    case moving = "镜头晃动"
    case tilted = "姿态变化"
    case shifted = "请停车复核支架"

    var blocksVision: Bool { self != .normal && self != .dim }
}

extension Pixels {
    // Sample the central road region. A flat wall can look like a covered lens.
    func condition() -> ViewCondition {
        guard width >= 32, height >= 32 else { return .covered }
        var count = 0, sum = 0, squared = 0, edges = 0, clipped = 0, dark = 0
        var center = 0, white = 0, black = 0
        for y in Swift.stride(from: height*3/10, to: height*9/10, by: 4) {
            for x in Swift.stride(from: width/6, to: width*5/6, by: 4) {
                let l = light(x,y)
                if x >= width*3/8, x < width*5/8, y >= height*2/5, y < height*7/10 {
                    center += 1
                    if l > 246 { white += 1 }
                    if l < 9 { black += 1 }
                }
                sum += l; squared += l*l; count += 1
                if l > 246 { clipped += 1 }
                if l < 13 { dark += 1 }
                let dx = abs(light(x-1,y) - light(x+1,y))
                let dy = abs(light(x,y-1) - light(x,y+1))
                if max(dx,dy) > 18 { edges += 1 }
            }
        }
        let average = Double(sum) / Double(count)
        let variance = Double(squared) / Double(count) - average*average
        if dark*100 > count*82 || average < 12 { return .dark }
        if center >= 16, black*100 > center*96 { return .covered }
        if center >= 16, white*10 > center*9 { return .glare }
        if clipped*100 > count*45 || average > 237 { return .glare }
        if variance < 32 { return .covered }
        if edges*1000 < count*3 { return .blurred }
        return average < 55 ? .dim : .normal
    }
}

struct ImageGate {
    private var blocked = false
    private var clearSince: Double?
    private var previous = -Double.infinity

    mutating func check(_ value: ViewCondition, time: Double) -> ViewCondition {
        guard time.isFinite else {
            self = ImageGate(); blocked = true
            return .recovering
        }
        if time <= previous || time - previous > 0.8 { clearSince = nil }
        previous = time
        if value.blocksVision {
            blocked = true; clearSince = nil
        } else if blocked {
            if clearSince == nil { clearSince = time }
            guard time - (clearSince ?? time) >= 0.5 else { return .recovering }
            blocked = false
        }
        return value
    }
}

struct AttitudeSample {
    let gravity: SIMD3<Double>
    let rotation: Double
    var usable: Bool {
        let g = gravity * gravity
        return rotation.isFinite && (0.8...1.2).contains(g.x + g.y + g.z)
    }
    func angle(from other: AttitudeSample) -> Double {
        let product = gravity * other.gravity
        let dot = product.x + product.y + product.z
        return acos(min(1, max(-1, dot))) * 180 / .pi
    }
    var roll: Double { atan2(abs(gravity.y), abs(gravity.x)) * 180 / .pi }
}

/// Gravity is insensitive to heading. Require sustained evidence, never re-zero while moving.
struct MountWatch {
    let origin: AttitudeSample?
    private var suspectSince: Double?
    private var previous = -Double.infinity
    private var settleUntil = -Double.infinity
    private(set) var locked = false

    init(origin: AttitudeSample?) { self.origin = origin }

    mutating func observe(_ sample: AttitudeSample?, horizonError: Double?, time: Double) -> ViewCondition? {
        if locked { return .shifted }
        guard time.isFinite, sample?.usable != false, origin?.usable != false, horizonError?.isFinite != false else {
            suspectSince = nil
            settleUntil = time.isFinite ? time + 0.65 : .infinity
            return .recovering
        }
        if settleUntil == .infinity { settleUntil = time + 0.65 }
        if time <= previous || time - previous > 0.8 { suspectSince = nil }
        previous = time
        if let sample, sample.rotation > 0.55 {
            suspectSince = nil
            settleUntil = time + 0.65
            return .moving
        }
        let delta = origin.flatMap { ref in sample?.angle(from: ref) } ?? 0
        let mismatch = abs(horizonError ?? 0) > 0.04
        if delta > 4 || mismatch {
            if delta > 9 || (delta > 4 && mismatch) {
                if suspectSince == nil { suspectSince = time }
                if time - (suspectSince ?? time) >= 2 {
                    locked = true
                    return .shifted
                }
            } else { suspectSince = nil }
            settleUntil = time + 0.65
            return .tilted
        }
        suspectSince = nil
        return time < settleUntil ? .recovering : nil
    }
}

extension RoadState {
    func suppressingVision(_ reason: ViewCondition) -> RoadState {
        var state = RoadState()
        state.condition = reason
        state.hasModel = hasModel
        return state
    }
}

enum AnalysisMode: String, CaseIterable {
    case automatic, fast, balanced, economy
    var title: String {
        switch self {
        case .automatic: return "自动"
        case .fast: return "高性能"
        case .balanced: return "均衡"
        case .economy: return "省电"
        }
    }
    func resolved(memory: UInt64) -> AnalysisMode {
        self == .automatic ? (memory >= 6 * 1024 * 1024 * 1024 ? .fast : .balanced) : self
    }
}

struct FrameStats {
    private var samples = [(end: Double, delay: Double)]()
    mutating func append(start: Double, end: Double) {
        guard start.isFinite, end.isFinite, end >= start else { return }
        if let last = samples.last, end <= last.end || end - last.end > 0.8 { samples.removeAll() }
        samples.removeAll { end - $0.end > 2 }
        samples.append((end, end - start))
    }
    var fps: Double? {
        guard let a = samples.first, let b = samples.last, b.end - a.end >= 0.5 else { return nil }
        return Double(samples.count - 1) / (b.end - a.end)
    }
    var milliseconds: Double? {
        samples.isEmpty ? nil : samples.reduce(0) { $0 + $1.delay } * 1000 / Double(samples.count)
    }
}

enum AnalysisRate {
    static func interval(heat: Int, lowPower: Bool, mode: AnalysisMode = .balanced) -> Double {
        if heat >= 2 { return 0.4 }
        if lowPower { return 0.30 }
        let base = mode == .fast ? 0.095 : (mode == .economy ? 0.26 : 0.16)
        return heat == 1 ? max(base, 0.22) : base
    }
}

enum LiveVision {
    static let lifetime = 0.55

    // PTS and sessionNow share the capture session clock. Only the age
    // crosses into systemUptime, so the two clocks need not share an epoch.
    static func captureTime(pts: Double, sessionNow: Double, uptime: Double) -> Double? {
        let age = sessionNow - pts
        guard uptime.isFinite, age.isFinite, age >= 0, age < lifetime, uptime >= age else { return nil }
        return uptime - age
    }

    static func current(_ timestamp: Double, at now: Double) -> Bool {
        let age = now - timestamp
        return age >= 0 && age < lifetime
    }

    static func validated(_ state: RoadState, mount: Mount) -> RoadState {
        guard mount.calibrated, mount.reviewBottom == nil else { return state }
        guard state.hasModel, state.condition == .normal else {
            return state.suppressingVision(state.condition)
        }
        if let lines = state.lanes, !mount.matchesRoad(lines) {
            return state.suppressingVision(.tilted)
        }
        return state
    }
}

// Confined to the serial vision queue. Stay on Tiny until the next session.
struct LiveModelBudget {
    private var warmed = false
    private var slow = 0
    private(set) var downgraded = false

    mutating func select(_ mount: Mount, heat: Int, lowPower: Bool) -> Mount {
        var selected = mount
        if heat >= 2 || lowPower { downgraded = true }
        selected.enhancedLive = mount.enhancedLive && !downgraded
        return selected
    }

    mutating func record(age: Double, failed: Bool) {
        if failed { downgraded = true }
        guard warmed else { warmed = true; return }
        slow = age >= 0.4 ? slow + 1 : 0
        if slow >= 2 { downgraded = true }
    }
}
