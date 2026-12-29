import Foundation

struct TrackedCar: Identifiable {
    let id: Int
    let rect: CGRect
}

struct CarTracker {
    private var previous = [TrackedCar]()
    private var serial = 0
    private var last = -Double.infinity

    mutating func update(_ boxes: [CGRect], at time: Double) -> [TrackedCar] {
        if time <= last || time - last > 0.55 { previous.removeAll() }
        last = time
        var pairs = [(Int, Int, Double)]()
        for (i, box) in boxes.enumerated() {
            for car in previous {
                let overlap = Decoder.iou(box, car.rect)
                if overlap >= 0.35 { pairs.append((i, car.id, overlap)) }
            }
        }
        // Ambiguous overlaps start new tracks instead of carrying range history across cars.
        var links = [Int: Int]()
        for (i, id, score) in pairs {
            if !pairs.contains(where: { ($0.0 == i || $0.1 == id) && ($0.0 != i || $0.1 != id) && $0.2 >= score - 0.12 }) {
                links[i] = id
            }
        }
        var current = [TrackedCar]()
        for (i, box) in boxes.enumerated() {
            if links[i] == nil { serial += 1 }
            current.append(TrackedCar(id: links[i] ?? serial, rect: box))
        }
        previous = current
        return current
    }
}

struct Approach {
    let closing: Double // positive means approaching, m/s
    let ttc: Double?
    let moved: Bool
}

struct RangeHistory {
    private var id: Int?
    private var samples = [(t: Double, d: Double)]()
    private var stoppedAt: Double?

    mutating func observe(id: Int?, distance: Double?, at t: Double, stationary: Bool) -> Approach? {
        guard let id, let d = distance, (3...80).contains(d), t.isFinite else {
            self = RangeHistory(); return nil
        }
        if let p = samples.last, self.id != id || t <= p.t || t-p.t > 0.55 || abs(d-p.d) > 0.8 + 28*(t-p.t) {
            self = RangeHistory()
        }
        self.id = id
        samples.append((t,d))
        samples.removeAll { t - $0.t > 1.5 }
        if !stationary { stoppedAt = nil }
        guard samples.count >= 5, let first = samples.first, t-first.t >= 0.8 else { return nil }
        let n = Double(samples.count)
        let mid = samples.reduce(0) { $0 + $1.t } / n
        let mean = samples.reduce(0) { $0 + $1.d } / n
        var xy = 0.0, xx = 0.0
        for p in samples {
            xy += (p.t-mid)*(p.d-mean)
            xx += (p.t-mid)*(p.t-mid)
        }
        let v = -xy/xx
        guard abs(v) < 28, samples.allSatisfy({ abs($0.d - mean + v*($0.t-mid)) < min(1.2, 0.45 + mean*0.018) }) else {
            stoppedAt = nil; return nil
        }
        if stationary && abs(v) < 0.25 && mean < 15 { stoppedAt = mean }
        let moved = stationary && v < -0.7 && stoppedAt.map { d > $0 + 1.5 } == true
        if moved { stoppedAt = nil }
        let seconds = v > 1.5 ? d/v : .infinity
        return Approach(closing: v, ttc: seconds <= 12 ? seconds : nil, moved: moved)
    }
}
