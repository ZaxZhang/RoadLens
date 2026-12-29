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
        for y in Swift.stride(from: height*3/10, to: height*9/10, by: 4) {
            for x in Swift.stride(from: width/6, to: width*5/6, by: 4) {
                let l = light(x,y)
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

enum AnalysisRate {
    static func interval(heat: Int, lowPower: Bool) -> Double {
        if heat >= 2 { return 0.4 }
        if lowPower { return 0.30 }
        return heat == 1 ? 0.22 : 0.16
    }
}
