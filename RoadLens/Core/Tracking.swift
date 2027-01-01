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
        // Suppress stale closing estimates when the latest range trend has flattened or reversed.
        if v > 1.5, let index = samples.lastIndex(where: { t - $0.t >= 0.30 }),
           t - samples[index].t <= 0.55 {
            if samples[index].d - d <= 0.05 { return nil }
            if samples.count - index >= 6 {
                let early = samples[index...].prefix(3).map { $0.d }.sorted()[1]
                let late = samples.suffix(3).map { $0.d }.sorted()[1]
                guard early - late > 0.05 else { return nil }
            }
        }
        let seconds = v > 1.5 ? d/v : .infinity
        return Approach(closing: v, ttc: seconds <= 12 ? seconds : nil, moved: moved)
    }
}

/// One informational cue per stop. Require both increasing ground range and a shrinking box.
struct QueueWatch {
    static func eligible(_ road: RoadState) -> Bool {
        guard road.hasModel, !road.poseMismatch, road.condition == .normal, road.lamp == nil,
              let box = road.vehicle, box.width > 0, let gap = road.distance else { return false }
        return (3...22).contains(gap)
    }
    private var anchor: (time: Double, gap: Double, width: CGFloat)?
    private var previous: (time: Double, box: CGRect, gap: Double)?
    private var armed = false
    private var movingSince: Double?
    private var fired = false
    private var lastCue = -Double.infinity

    mutating func observe(_ road: RoadState, stopped: Bool, at time: Double) -> Bool {
        guard stopped, time.isFinite else {
            anchor = nil; previous = nil; fired = false
            return false
        }
        guard !fired, Self.eligible(road), let box = road.vehicle, let gap = road.distance else {
            anchor = nil; previous = nil
            return false
        }
        defer { previous = (time, box, gap) }
        guard let base = anchor, let last = previous, time > last.time,
              time - last.time <= 0.55, Decoder.iou(last.box, box) >= 0.60,
              abs(last.box.midX-box.midX) <= 0.12*last.box.width,
              abs(gap - last.gap) <= 1.2, gap >= base.gap - 0.6,
              armed || abs(gap - base.gap) <= 0.6 else {
            anchor = gap <= 16 ? (time, gap, box.width) : nil
            armed = false; movingSince = nil
            return false
        }
        if time - base.time >= 3 { armed = true }
        guard armed, gap >= base.gap + max(2, base.gap * 0.2),
              box.width <= base.width * 0.9 else {
            movingSince = nil
            return false
        }
        if movingSince == nil { movingSince = time }
        guard let since = movingSince, time - since >= 0.5, time - lastCue >= 20 else { return false }
        lastCue = time; fired = true
        return true
    }
}

struct TrafficCue {
    var ttc: Double? = nil
    var sustained = false
    let title: String
    let box: CGRect
}

struct TrafficWatch {
    private var tracker = CarTracker()
    private var entries = EntryWatch()
    private var ranges = RangeHistory()
    private var pending: (id: Int, since: Double)?
    private var criticalSince: Double?
    private var held: (id: Int, title: String, until: Double)?
    private var last = -Double.infinity

    mutating func observe(_ road: RoadState, speed: Double?, at time: Double) -> TrafficCue? {
        guard let speed, (15...200).contains(speed), time.isFinite, time > last,
              time - last <= 0.45 || last == -.infinity,
              road.hasModel, !road.poseMismatch, road.condition == .normal, let lanes = road.lanes,
              !road.boxes.isEmpty else {
            self = TrafficWatch()
            return nil
        }
        last = time
        let cars = tracker.update(road.boxes, at: time)
        let crossing = entries.update(cars, lanes: lanes, time: time)
        let lead = cars.first { $0.rect == road.vehicle }
        let trend = ranges.observe(id: lead?.id, distance: road.distance, at: time, stationary: false)
        if let car = cars.first(where: { crossing[$0.id] != nil }), let title = crossing[car.id] {
            held = (car.id, title, time + 1.6)
        }
        if let lead, let trend, trend.closing >= 4, let seconds = trend.ttc, seconds <= 3 {
            if pending?.id != lead.id { pending = (lead.id, time); criticalSince = nil }
            if seconds <= 1.5 {
                if criticalSince == nil { criticalSince = time }
            } else { criticalSince = nil }
            if let pending, time - pending.since >= 0.25 {
                held = (lead.id, "前车距离快速缩短", time + 0.4)
            }
        } else { pending = nil; criticalSince = nil }
        guard let cue = held, time <= cue.until,
              let car = cars.first(where: { $0.id == cue.id }),
              cue.title != "前车距离快速缩短" || (cue.id == lead?.id && pending?.id == cue.id) else {
            held = nil
            return nil
        }
        if cue.title != "前车距离快速缩短" {
            let y = car.rect.maxY, width = lanes.width(y)
            let x = car.rect.midX
            guard y > lanes.vanishingY + 0.07, y < 0.97, width > 0.07,
                  x >= lanes.left.x(y), x <= lanes.right.x(y) else {
                held = nil
                return nil
            }
        }
        let closing = cue.title == "前车距离快速缩短" && pending?.id == cue.id
        let sustained = closing && criticalSince.map { time - $0 >= 0.25 } == true
        return TrafficCue(ttc: closing ? trend?.ttc : nil, sustained: sustained, title: cue.title, box: car.rect)
    }
}

/// Match only unambiguous same-class boxes. A missing frame breaks the track.
struct CrossingWatch {
    private struct Track {
        var detection: Detection
        var count = 1
        var start: (lane: Double, x: Double, time: Double)?
        var inside = 0
        var entered = false
    }
    private var tracks = [Track]()
    private var last = -Double.infinity

    mutating func update(_ boxes: [Detection], lanes: Lanes?, time: Double) -> [RoadUser] {
        if time <= last || time - last > 0.45 { tracks.removeAll() }
        last = time
        var next = [Track]()
        var confirmed = [RoadUser]()
        let current = boxes.filter { $0.score >= 0.5 && $0.rect.height >= 0.045 && $0.rect.maxY < 0.99 }
        func match(_ a: Detection, _ b: Detection) -> Bool {
            a.kind == b.kind && Decoder.iou(a.rect, b.rect) >= 0.25
        }
        for box in current {
            let candidates = tracks.filter { match($0.detection, box) }
            var item = Track(detection: box)
            if candidates.count == 1, let old = candidates.first,
               current.filter({ match($0, old.detection) }).count == 1 {
                item = old
                item.count += 1
                item.detection = box
            }
            let x = Double(box.rect.midX), y = Double(box.rect.maxY)
            if let lanes, y > lanes.vanishingY + 0.08, lanes.width(y) > 0.1 {
                let width = lanes.width(y)
                let lane = (x - lanes.left.x(y)) / width
                if lane < -0.04 || lane > 1.04 {
                    item.start = (lane, x, time)
                    item.inside = 0
                    item.entered = false
                } else if let start = item.start, time - start.time <= 1.6 {
                    let inward = (x - start.x) * (start.lane < 0 ? 1 : -1)
                    item.inside = (0.05...0.95).contains(lane) && inward > 0.08 * width ? item.inside + 1 : 0
                    if item.inside >= 2 && item.count >= 4 && time - start.time >= 0.25 { item.entered = true }
                } else { item.start = nil; item.entered = false; item.inside = 0 }
            } else { item.start = nil; item.entered = false; item.inside = 0 }
            if item.count >= 2 {
                confirmed.append(RoadUser(kind: box.kind, rect: box.rect, crossing: item.entered && item.inside >= 2))
            }
            next.append(item)
        }
        tracks = next
        return confirmed
    }
}

struct RoadUser {
    let kind: ObjectKind
    let rect: CGRect
    let crossing: Bool
    var title: String { kind == .person ? "行人" : (kind == .bicycle ? "自行车" : "摩托车") }
    var icon: String { kind == .person ? "figure.walk" : (kind == .bicycle ? "bicycle" : "motorcycle") }
}

/// The median must only include consecutive measurements of one tracked lead.
struct LeadWindow {
    private var tracks = CarTracker()
    private var lastID: Int?
    private var lastTime = -Double.infinity
    private var samples = [Double]()
    var count: Int { samples.count }

    mutating func observe(boxes: [CGRect], target: CGRect?, gap: Double?, time: Double) -> Double? {
        guard time.isFinite, let target, let gap, (3...80).contains(gap),
              boxes.filter({ $0 == target }).count == 1,
              let car = tracks.update(boxes, at: time).first(where: { $0.rect == target }) else {
            self = LeadWindow()
            return nil
        }
        let dt = time - lastTime
        if lastID != car.id || dt <= 0 || dt >= LiveVision.lifetime {
            samples.removeAll()
        } else if let last = samples.last,
                  abs(gap - last) >= min(max(3, last * 0.32), 0.8 + 28 * dt) {
            samples.removeAll()
        }
        lastID = car.id
        lastTime = time
        samples.append(gap)
        if samples.count > 3 { samples.removeFirst() }
        return count == 3 ? samples.sorted()[1] : nil
    }
}

/// Replay-only evidence for a large vehicle whose score temporarily drops.
/// Never extrapolate a box, issue a track ID or renew confidence on a weak hit.
struct ReviewContinuity {
    private struct Anchor {
        let box: CGRect
        let confirmed: Double
        let seen: Double
        let ready: Bool
    }
    private var anchors = [Anchor]()
    private var last = -Double.infinity

    mutating func update(_ detections: [Detection], mount: Mount, bottom: Double, time: Double) -> [CGRect] {
        guard mount.reviewBottom != nil, mount.modelName == "RoadReview", time.isFinite else {
            self = ReviewContinuity()
            return []
        }
        if time <= last { anchors.removeAll() }
        last = time
        anchors.removeAll { time - $0.confirmed > 0.4 || time - $0.seen > 0.10 }
        let vehicles = detections.filter { d in
            let b = d.rect
            return (d.kind == .bus || d.kind == .truck) && d.score >= Decoder.reviewFloor &&
                b.width >= 0.12 && b.height >= 0.14 && b.maxY > 0.40 && b.midY < bottom &&
                !mount.probableHood(b)
        }
        let links = vehicles.map { d in
            anchors.indices.filter { Decoder.iou(anchors[$0].box, d.rect) >= 0.55 }
        }
        var next = [Anchor](), extra = [CGRect]()
        for (index, d) in vehicles.enumerated() {
            let candidates = links[index]
            var prior: Anchor?
            if candidates.count == 1, let i = candidates.first,
               links.filter({ $0.contains(i) }).count == 1 { prior = anchors[i] }
            if d.score >= 0.42 {
                next.append(Anchor(box: d.rect, confirmed: time, seen: time, ready: prior != nil))
            } else if let prior, prior.ready {
                next.append(Anchor(box: d.rect, confirmed: prior.confirmed, seen: time, ready: true))
                extra.append(d.rect)
            }
        }
        // Allow a brief gap in evidence, but never display an absent target.
        for (i, anchor) in anchors.enumerated() where anchor.ready && !links.contains(where: { $0.contains(i) }) {
            if !detections.contains(where: { $0.kind != .signal && Decoder.iou(anchor.box, $0.rect) > 0.25 }) {
                next.append(anchor)
            }
        }
        anchors = Array(next.prefix(24))
        return extra
    }
}

/// A short replay-only bridge. Predictions are for association, never for drawing.
struct ReplayCarTracker {
    private struct Track {
        let id: Int
        let time: Double
        let box: CGRect
        var velocity: CGPoint?
        var missed = 0

        // A box that overlaps the forecast can still be moving the other way.
        func consistent(_ candidate: CGRect, forecast: CGRect) -> Bool {
            let dx = forecast.midX - box.midX, dy = forecast.midY - box.midY
            if abs(dx) > box.width * 0.09 && (candidate.midX - box.midX)*dx < 0 { return false }
            if abs(dy) > box.height * 0.09 && (candidate.midY - box.midY)*dy < 0 { return false }
            return true
        }

        func prediction(at now: Double) -> CGRect? {
            let dt = now-time
            guard dt > 0, dt <= 0.15, let velocity else { return nil }
            let dx = velocity.x * dt, dy = velocity.y * dt
            guard abs(dx) < box.width*0.6, abs(dy) < box.height*0.4 else { return nil }
            return box.offsetBy(dx:dx,dy:dy)
        }
    }
    private var base = CarTracker()
    private var tracks = [Int:Track]()
    private var last = -Double.infinity
    private(set) var missing = Set<Int>()

    mutating func update(_ boxes: [CGRect], at time: Double, usable: Bool) -> [TrackedCar] {
        missing.removeAll()
        if !usable || !time.isFinite || time <= last || time-last > 0.15 {
            tracks.removeAll()
        }
        last = time
        let cars = base.update(boxes,at:time)
        guard usable && time.isFinite else { return cars }
        var next = [Int:Track]()
        var matches = [Int:[Int]]()
        for (key, var prior) in tracks where !cars.contains(where: { $0.id == key }) {
            guard let prediction = prior.prediction(at:time) else { continue }
            let nearby = cars.filter { Decoder.iou(prediction,$0.rect) > 0.20 }
            if nearby.isEmpty && prior.missed < 2 {
                prior.missed += 1
                next[key] = prior
                missing.insert(prior.id)
            } else if prior.missed > 0, nearby.count == 1, let candidate = nearby.first,
                      tracks[candidate.id] == nil, prior.consistent(candidate.rect, forecast: prediction),
                      Decoder.iou(prediction,candidate.rect) >= 0.60,
                      (0.8...1.25).contains(candidate.rect.width/prior.box.width),
                      (0.8...1.25).contains(candidate.rect.height/prior.box.height),
                      !tracks.contains(where: { other, track in
                          guard other != key else { return false }
                          let expected = track.prediction(at:time) ?? track.box
                          return max(Decoder.iou(track.box,candidate.rect),Decoder.iou(expected,candidate.rect)) > 0.20
                      }) {
                matches[candidate.id,default:[]].append(prior.id)
            }
        }
        var result = [TrackedCar]()
        for car in cars {
            let old = tracks[car.id]
            let links = matches[car.id] ?? []
            let id = old?.id ?? (links.count == 1 ? links[0] : car.id)
            var track = Track(id:id,time:time,box:car.rect)
            if let old, old.missed == 0, Decoder.iou(old.box,car.rect) >= 0.55 {
                let dt = time-old.time
                track.velocity = CGPoint(x:(car.rect.midX-old.box.midX)/dt,
                                         y:(car.rect.midY-old.box.midY)/dt)
            }
            next[car.id] = track
            result.append(TrackedCar(id:id,rect:car.rect))
        }
        tracks = next
        return result
    }
}
