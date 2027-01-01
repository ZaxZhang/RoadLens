import Foundation

struct ReviewMark: Identifiable, Equatable {
    let id = UUID()
    let time: Double
    let title: String
}

struct ReviewLog {
    private(set) var marks = [ReviewMark]()
    private var last = [String: Double]()

    mutating func record(_ titles: [String], at time: Double) {
        for title in titles {
            defer { last[title] = time }
            guard time - (last[title] ?? -.infinity) > 2,
                  !marks.contains(where: { $0.title == title && abs($0.time-time) < 2 }) else { continue }
            marks.insert(ReviewMark(time: time, title: title), at: 0)
            if marks.count > 100 { marks.removeLast() }
        }
    }
    mutating func discontinuity() { last.removeAll() }
}

struct EntryWatch {
    private struct Position {
        let time: Double
        let lane: Double
        let x: Double
    }
    private var history = [Int: [Position]]()
    mutating func update(_ cars: [TrackedCar], lanes: Lanes?, time: Double) -> [Int: String] {
        guard let lanes else { history.removeAll(); return [:] }
        var kept = [Int: [Position]]()
        var result = [Int: String]()
        for car in cars {
            let y = car.rect.maxY
            let width = lanes.width(y)
            guard y > lanes.vanishingY + 0.07, y < 0.97, width > 0.07,
                  (0.2...0.95).contains(car.rect.width / width) else { continue }
            let position = (car.rect.midX - lanes.left.x(y)) / width
            var window = history[car.id] ?? []
            if let last = window.last, time <= last.time || time - last.time > 0.45 || abs(last.lane-position) > 0.22 {
                window.removeAll()
            }
            window.removeAll { time - $0.time > 1.6 }
            window.append(Position(time: time, lane: position, x: car.rect.midX))
            if window.count >= 5, let start = window.first, time - start.time >= 0.3 {
                let side = start.lane < 0 ? 1.0 : -1.0
                func inward(_ v: Double) -> Double { side > 0 ? v : 1-v }
                if window.prefix(2).allSatisfy({ inward($0.lane) < -0.06 }),
                   window.suffix(2).allSatisfy({ (0.08...0.65).contains(inward($0.lane)) }),
                   !zip(window,window.dropFirst()).contains(where: { a,b in
                       (a.lane-b.lane)*side > 0.09 || (a.x-b.x)*side > width*0.09
                   }),
                   (car.rect.midX - start.x) * side > width * 0.1 {
                    result[car.id] = side > 0 ? "疑似左侧切入" : "疑似右侧切入"
                    window.removeAll()
                }
            }
            kept[car.id] = window
        }
        history = kept
        return result
    }
}

enum SignCheck {
    static func value(_ string: String) -> Int? {
        guard let value = Int(string), String(value) == string, (10...120).contains(value), value % 10 == 0 else { return nil }
        return value
    }

    // Search eight sectors for a red rim around the OCR box.
    static func hasRim(_ red: (Int,Int) -> Bool) -> Bool {
        var centerRed = 0
        for y in stride(from: 36, through: 60, by: 4) {
            for x in stride(from: 36, through: 60, by: 4) where red(x, y) { centerRed += 1 }
        }
        guard centerRed < 10 else { return false }
        for radius in 19...43 {
            var sectors = 0
            for i in 0..<32 {
                let angle = Double(i) * .pi / 16
                for r in (radius-2)...(radius+2) {
                    if red(48 + Int(Double(r)*cos(angle)), 48 + Int(Double(r)*sin(angle))) {
                        sectors |= 1 << (i/4)
                        break
                    }
                }
            }
            if sectors.nonzeroBitCount >= 7 { return true }
        }
        return false
    }
}

enum LabelPlacement {
    static func center(tip: CGPoint, size: CGSize, obstacles: [CGRect]) -> CGPoint? {
        let x = min(size.width-34,max(34,tip.x))
        for dy in [0.0, 8, 16, 24] {
            let y = tip.y - 13 - dy
            let rect = CGRect(x: x-31, y: y-10, width: 62, height: 20)
            if rect.minY > 48 && rect.maxY < size.height && !obstacles.contains(where: { $0.intersects(rect.insetBy(dx: -2, dy: -2)) }) {
                return CGPoint(x: x, y: y)
            }
        }
        return nil
    }
}

/// Replay only. Observe the same car relative to the lane at its contact row.
/// A lateral movement is not proof that a lane change has finished.
struct ReplayLateralWatch {
    private struct Sample {
        let time: Double
        let position: Double
        let x: Double
    }
    private var history = [Int: [Sample]]()
    private var held = [Int: (until: Double, title: String, sign: Double)]()
    private var lostLines = false
    private var last = -Double.infinity

    mutating func update(_ cars: [TrackedCar], lanes: Lanes?, time: Double, missing: Set<Int> = [], allowLineGap: Bool = false) -> [Int: String] {
        guard time.isFinite else { self = Self(); return [:] }
        guard let lanes else {
            // Retain only observations of cars still detected in this frame.
            // Never use old lane geometry to calculate a new lateral position.
            if allowLineGap && !lostLines && time > last && time-last < 0.15 {
                history = history.filter { id, _ in cars.contains { $0.id == id } }
                held.removeAll()
                lostLines = true
            } else { self = Self() }
            return [:]
        }
        if lostLines && time-last > 0.15 { self = Self() }
        lostLines = false
        if time <= last || time-last > 0.3 { self = Self() }
        last = time
        // Preserve evidence only for IDs the replay tracker can still associate.
        // No box, event or synthetic sample is emitted for a missing observation.
        var next = history.filter { id, path in
            missing.contains(id) && time - (path.last?.time ?? -.infinity) <= 0.15
        }
        var result = [Int: String]()
        held = held.filter { id, event in event.until >= time && cars.contains { $0.id == id } }
        for car in cars {
            let box = car.rect, y = box.maxY
            let width = lanes.width(y)
            guard y > lanes.vanishingY + 0.04, y < 0.94, width > 0.07,
                  (0.24...0.94).contains(box.width / width) else { held[car.id] = nil; continue }
            let position = (box.midX - lanes.left.x(y)) / width
            var path = history[car.id] ?? []
            if let prior = path.last, abs(prior.position - position) > 0.22 {
                path.removeAll()
                held[car.id] = nil
            }
            path.removeAll { time - $0.time > 1.5 }
            path.append(Sample(time: time, position: position, x: box.midX))
            next[car.id] = path
            if let event = held[car.id] {
                if (position-0.5)*event.sign > 0.22 {
                    result[car.id] = event.title
                    continue
                }
                held[car.id] = nil
                next[car.id] = [Sample(time: time, position: position, x: box.midX)]
                continue
            }
            guard path.count >= 5, let start = path.first, time-start.time >= 0.3,
                  path.prefix(2).allSatisfy({ (0.28...0.72).contains($0.position) }) else { continue }
            let sign = position < 0.5 ? -1.0 : 1.0
            guard (position-start.position)*sign > 0.32,
                  (box.midX-start.x)*sign > 0.22*width,
                  path.suffix(2).allSatisfy({ ($0.position-0.5)*sign > 0.34 }),
                  !zip(path,path.dropFirst()).contains(where: { ($1.position-$0.position)*sign < -0.09 }) else { continue }
            let title = sign < 0 ? "疑似前车左移" : "疑似前车右移"
            held[car.id] = (time + 0.85, title, sign)
            result[car.id] = title
            next[car.id] = []
        }
        history = next
        return result
    }
}

/// Event times come from the decoded image PTS, not from the playback clock.
struct EventReview {
    let mark: ReviewMark
    var start: Double { max(0, mark.time - 2) }
    func reached(_ time: Double) -> Bool { time.isFinite && time + 0.000001 >= mark.time }
    func progress(_ time: Double) -> Double {
        guard time.isFinite, mark.time > start else { return 0 }
        return min(1,max(0,(time-start)/(mark.time-start)))
    }
}

/// A and B are decoded video timestamps. The loop never uses wall-clock time.
struct ReviewLoop {
    private(set) var first: Double?
    private(set) var last: Double?
    var active: Bool { first != nil && last != nil }

    mutating func setStart(_ time: Double) {
        guard time.isFinite && time >= 0 else { return }
        first = time
        last = nil
    }

    mutating func setEnd(_ time: Double) -> Bool {
        guard let first, time.isFinite, time > first else { return false }
        last = time
        return true
    }

    func atEnd(_ time: Double) -> Bool {
        guard let last, time.isFinite else { return false }
        return time + 0.000001 >= last
    }

    mutating func seek(_ time: Double) {
        guard let first, let last else { return }
        if !time.isFinite || time < first || time > last { self = Self() }
    }
}

/// Visual only. Live observations never bridge lost detections or lane gaps.
struct LiveLateralWatch {
    private var tracker = CarTracker()
    private var watch = ReplayLateralWatch()

    mutating func update(_ road: RoadState, speed: Double?, time: Double) -> [(CGRect, String)] {
        guard road.condition == .normal, road.hasModel, !road.poseMismatch,
              let lanes = road.lanes, let speed, speed.isFinite, speed >= 15, time.isFinite else {
            self = Self()
            return []
        }
        let cars = tracker.update(road.boxes, at: time)
        let cues = watch.update(cars, lanes: lanes, time: time)
        guard cues.count == 1, let car = cars.first(where: { cues[$0.id] != nil }),
              let title = cues[car.id] else { return [] }
        return [(car.rect, title)]
    }
}

enum PaintEvidence: String {
    case unavailable = "缺少稳定标线"
    case partial = "单侧基础标线"
    case baseline = "双侧基础直线"
    case one = "单侧拟合"
    case pair = "双侧拟合"
    case conflict = "左右几何冲突，已隐藏拟合线"
    case blocked = "画面受限，暂停分析"

    init(_ road: RoadState) {
        if road.condition.blocksVision { self = .blocked }
        else if road.paintConflict { self = .conflict }
        else if road.traces.contains(where: { $0.index == 0 }) &&
                road.traces.contains(where: { $0.index == 1 }) { self = .pair }
        else if road.traces.contains(where: { !$0.outer }) { self = .one }
        else if road.lanes != nil { self = .baseline }
        else if !road.markings.isEmpty { self = .partial }
        else { self = .unavailable }
    }
}

struct ReviewCoverage {
    private var start: Double?
    var report: String {
        func milliseconds(_ t: Double?) -> Int { Int(min(1e12,(t ?? 0)*1000).rounded()) }
        let fields = ["schema":1,"start_ms":milliseconds(start),"end_ms":milliseconds(last),
                      "frames":total,"paired":pairs,"dim":dim,"ranged":ranged,
                      "paused":blocked,"longest_pause_frames":longest]
        guard let bytes = try? JSONSerialization.data(withJSONObject:fields,options:[.sortedKeys]) else { return "{}" }
        return String(decoding:bytes,as:UTF8.self)
    }
    private var last: Double?
    private(set) var total = 0
    private(set) var pairs = 0
    private(set) var dim = 0
    private(set) var ranged = 0
    private(set) var blocked = 0
    private(set) var longest = 0
    private var streak = 0

    mutating func observe(_ road: RoadState, time: Double, measured: Bool) {
        guard time.isFinite, time >= 0, time != last else { return }
        if let last, time < last { self = Self() }
        if start == nil { start = time }
        if let last, time-last > 0.55 { streak = 0 }
        if road.condition.blocksVision {
            blocked += 1; streak += 1; longest = max(longest,streak)
        } else { streak = 0 }
        last = time
        total += 1
        if PaintEvidence(road) == .pair { pairs += 1 }
        if road.condition == .dim { dim += 1 }
        if measured, !road.poseMismatch, !road.condition.blocksVision,
           let d = road.distance, d.isFinite, d > 0 { ranged += 1 }
    }
}
