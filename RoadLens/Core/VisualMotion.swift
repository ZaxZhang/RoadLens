import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Camera calibration on a level, straight marked lane, assuming negligible roll and yaw.
struct MountSuggestion: Equatable {
    let height: Double
    let horizon: Double
}

struct LaneCalibration {
    private var history = [MountSuggestion]()
    private var previous = -Double.infinity

    mutating func observe(_ lines: Lanes?, mount: Mount, at time: Double) -> MountSuggestion? {
        guard time.isFinite else { self = Self(); return nil }
        if time <= previous || time - previous > 0.65 { history.removeAll() }
        previous = time
        guard let lines, (35...100).contains(mount.fieldOfView), (2.8...4.2).contains(mount.laneWidth),
              (0.32...0.59).contains(lines.vanishingY), abs(lines.offset) < 0.12,
              abs(lines.left.x(lines.vanishingY) - 0.5) < 0.04 else {
            history.removeAll(); return nil
        }
        let fy = 0.5 / tan(mount.fieldOfView * .pi / 360) * 16 / 9
        let pitch = atan((0.5 - lines.vanishingY) / fy)
        let divergence = lines.right.slope - lines.left.slope
        let height = mount.laneWidth * 9 / 16 * cos(pitch) / divergence
        guard (0.8...2.4).contains(height) else { history.removeAll(); return nil }
        history.append(MountSuggestion(height: height, horizon: lines.vanishingY))
        if history.count > 12 { history.removeFirst() }
        guard history.count == 12 else { return nil }
        let heights = history.map(\.height).sorted(), horizons = history.map(\.horizon).sorted()
        guard heights[11] - heights[0] < 0.09, horizons[11] - horizons[0] < 0.014 else { return nil }
        // A slow change in camera pitch can fit inside the overall spread.
        // Compare robust early/late medians before offering a stationary fit.
        let early = history.prefix(5), late = history.suffix(5)
        let pitchDrift = late.map(\.horizon).sorted()[2] - early.map(\.horizon).sorted()[2]
        let heightDrift = late.map(\.height).sorted()[2] - early.map(\.height).sorted()[2]
        guard abs(pitchDrift) < 0.006, abs(heightDrift) < 0.05 else { return nil }
        return MountSuggestion(height: (heights[5]+heights[6])/2, horizon: (horizons[5]+horizons[6])/2)
    }
}

/// Samples eight longitudinal strips on the ground at 12.5 cm intervals.
/// Only grayscale samples are retained. Positive shift means forward travel.
struct VisualMotion {
    private var last: [[Int]]?
    private var older: [[Int]]?
    private var olderTime = -Double.infinity
    private var reading: Double?
    private var lastTime = -Double.infinity
    private var recent = [Double]()

    mutating func measure(_ pixels: Pixels, lanes: Lanes?, mount: Mount, cars: [CGRect], at time: Double) -> Double? {
        guard mount.calibrated, mount.measureMotion, let lanes,
              abs(lanes.vanishingY - mount.horizon) < 0.023, abs(lanes.offset) < 0.18,
              abs(lanes.left.x(lanes.vanishingY) - 0.5) < 0.05,
              (35...100).contains(mount.fieldOfView), (0.8...2.4).contains(mount.height), time.isFinite else {
            self = VisualMotion(); return nil
        }
        // Keep a usable baseline even when replay supplies every 30/60 fps frame.
        if time > lastTime && time - lastTime < 0.08 { return reading }
        let fy = 0.5 / tan(mount.fieldOfView * .pi / 360) * 16 / 9
        let pitch = (0.5 - mount.horizon) / fy
        let cosPitch = 1 / sqrt(1 + pitch * pitch)
        let count = 168
        var strips = Array(repeating: Array(repeating: -1, count: count), count: 8)
        for i in 0..<count {
            let distance = 4 + Double(i) / 8
            let depth = distance + mount.height * pitch
            let y = 0.5 + fy * (mount.height - distance * pitch) / depth
            guard y > mount.horizon + 0.045, y < 0.91 else { continue }
            for j in 0..<8 {
                let x = 0.5 + (Double(j) - 3.5) * 0.28 * (fy * 9 / 16) / (depth * cosPitch)
                guard x > lanes.left.x(y) + 0.012, x < lanes.right.x(y) - 0.012,
                      x > 0.03, x < 0.97, !cars.contains(where: {
                          $0.insetBy(dx: -0.018, dy: -0.022).contains(CGPoint(x: x, y: y))
                      }) else { continue }
                let col = Int(x * Double(pixels.width)), row = Int(y * Double(pixels.height))
                strips[j][i] = (pixels.light(col - 1, row) + pixels.light(col, row) + pixels.light(col + 1, row)) / 3
            }
        }
        reading = compare(strips, at: time)
        return reading
    }

    // Normalize brightness separately in each strip. Reject repeated patterns,
    // weak texture, large time gaps, and disagreement across the lane.
    private mutating func compare(_ strips: [[Int]], at time: Double) -> Double? {
        defer {
            older = last; olderTime = lastTime
            last = strips; lastTime = time
        }
        let dt = time - lastTime
        guard let last, (0.08...0.43).contains(dt) else { recent.removeAll(); return nil }
        guard var kmh = match(last, strips, dt) else { recent.removeAll(); return nil }
        // Compare the same endpoint over two baselines to detect aliased texture.
        let longer = time - olderTime
        if let older, longer > dt, longer <= 0.32, kmh * longer < 38,
           let other = match(older, strips, longer) {
            guard abs(other - kmh) < max(7, kmh * 0.15) else { recent.removeAll(); return nil }
            kmh = (kmh + 2*other)/3
        }
        recent.append(kmh)
        if recent.count > 3 { recent.removeFirst() }
        let ordered = recent.sorted()
        guard ordered.count == 3, ordered[2] - ordered[0] < max(8, ordered[1] * 0.16) else { return nil }
        return ordered[1]
    }

    private func match(_ last: [[Int]], _ strips: [[Int]], _ dt: Double) -> Double? {
        let maxStep = min(94, Int(dt * 8 * 150 / 3.6) + 2)
        var shifts = [Int]()
        for (a,b) in zip(last, strips) {
            var scores = [Double]()
            for step in 0...maxStep {
                var x = 0.0, y = 0.0, xx = 0.0, yy = 0.0, xy = 0.0, n = 0.0
                for i in 0..<72 where a[i + step] >= 0 && b[i] >= 0 {
                    let u = Double(a[i + step]), v = Double(b[i])
                    x += u; y += v; xx += u*u; yy += v*v; xy += u*v; n += 1
                }
                guard n >= 37 else { scores.append(-1); continue }
                let va = xx - x*x/n, vb = yy - y*y/n
                scores.append(min(va,vb) > 42*n ? (xy - x*y/n) / sqrt(va*vb) : -1)
            }
            guard let best = scores.max(), best > 0.78, let k = scores.firstIndex(of: best),
                  k < maxStep, scores.indices.allSatisfy({ abs($0-k) <= 3 || scores[$0] < best - 0.10 }) else { continue }
            shifts.append(k)
        }
        shifts.sort()
        guard shifts.count >= 5 else { return nil }
        let middle = shifts[shifts.count / 2]
        let kmh = Double(middle) * 3.6 / (8 * dt)
        guard shifts.filter({ abs($0 - middle) <= 2 }).count >= 5, (5...135).contains(kmh) else {
            return nil
        }
        return kmh
    }
}

/// Integrate only contiguous, valid video samples. Never extrapolate across gaps.
struct ReviewTravel {
    private var previous: (Double, Double)?
    private(set) var metres = 0.0
    mutating func update(speed: Double?, time: Double) {
        guard let speed, speed.isFinite, time.isFinite, (5...135).contains(speed) else {
            previous = nil; return
        }
        if let (t, v) = previous, time > t, time - t <= 0.25 {
            metres += (time - t) * (v + speed) / 7.2
        }
        previous = (time, speed)
    }
}

/// Each replay frame has one vote per possible horizon. Multiple search seeds
/// that find the same stripe must not multiply its support.
struct ReviewHorizon {
    private var frames = [[Double]]()
    private var previous = -Double.infinity

    mutating func observe(_ pairs: [Lanes], time: Double) -> Double? {
        guard time.isFinite else { self = Self(); return nil }
        if time <= previous || time - previous > 0.65 { frames.removeAll() }
        previous = time
        let ys = pairs.filter {
            (0.32...0.59).contains($0.vanishingY) && abs($0.offset) < 0.16 &&
            abs($0.left.x($0.vanishingY) - 0.5) < 0.06
        }.map(\.vanishingY)
        frames.append(ys)
        if frames.count > 24 { frames.removeFirst() }
        guard !ys.isEmpty, frames.count >= 12 else { return nil }
        var best = [Double]()
        for seed in frames.joined() {
            let votes = frames.compactMap { row in
                row.min { abs($0 - seed) < abs($1 - seed) }
            }.filter { abs($0 - seed) <= 0.010 }
            if votes.count > best.count { best = votes }
        }
        guard best.count >= 10, best.count * 2 > frames.count else { return nil }
        let y = best.sorted()[best.count / 2]
        // Multiple independent sets of lanes (e.g. a fork) can each win
        // one vote per frame. Do not select a horizon by seed order.
        for other in frames.joined() where abs(other-y) > 0.025 {
            let support = frames.filter { row in row.contains { abs($0-other) <= 0.010 } }.count
            if support >= best.count-1 { return nil }
        }
        return ys.contains { abs($0 - y) <= 0.015 } ? y : nil
    }
}
