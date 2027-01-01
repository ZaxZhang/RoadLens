import Foundation

struct TripEvent: Codable, Equatable, Identifiable {
    let id: UUID
    let seconds: Double
    let title: String
    let speed: Double?
    let clipID: UUID?
    let offset: Double?
    var level: RiskLevel?
    var ttc: Double?
    var headway: Double?

    static let brake = "疑似急刹"
    static let impact = "强冲击"
    static let manual = "手动保护"
    var mechanical: Bool { title == Self.brake || title == Self.impact }

    func clip(in clips: [Clip]) -> Clip? {
        guard let clipID else { return nil }
        let base = clipID.uuidString + ".mov"
        return clips.first { clip in
            let name = clip.url.lastPathComponent
            return name == base || name == "Keep-" + base || name == "Keep-Recovered-" + base
        }
    }
}

struct IncidentMonitor {
    private var earlier: (speed: Double, time: Double)?
    private var lastBrake = -Double.infinity
    private var lastImpact = -Double.infinity
    private var spike = -Double.infinity

    // Use only recent, high-quality GPS samples. Never bridge a missing fix.
    mutating func brake(kmh: Double?, accuracy: Double, at time: Double) -> Bool {
        guard let speed = kmh, (0...360).contains(speed), (0...1.5).contains(accuracy), time.isFinite else {
            earlier = nil; return false
        }
        guard let old = earlier else { earlier = (speed,time); return false }
        let dt = time - old.time
        guard dt >= 0.5 else { return false }
        earlier = (speed,time)
        let drop = old.speed - speed
        guard dt <= 2.5, old.speed >= 25, drop >= 14, drop / (3.6 * dt) >= 4,
              time - lastBrake >= 10 else { return false }
        lastBrake = time
        return true
    }

    // Magnitude includes gravity. This records jolts, not a crash diagnosis.
    mutating func impact(g: Double, at time: Double) -> Bool {
        guard time.isFinite, g.isFinite, g >= 1.8, time > spike else { return false }
        let repeated = time - spike <= 0.09
        spike = time
        guard (g >= 2.6 || repeated), time - lastImpact >= 10 else { return false }
        lastImpact = time
        return true
    }
}

struct IncidentWindow {
    private(set) var through = -Double.infinity
    mutating func mark(at t: Double) { through = max(through, t + 12) }
    func includesNext(start: Double) -> Bool { start <= through }
    static func includesPrevious(elapsed: Double) -> Bool { (0...12).contains(elapsed) }
}

extension Trip {
    static let example = Trip(id: UUID(), start: Date(timeIntervalSince1970: 1767268800), seconds: 480,
                              meters: 6050, sampledSeconds: 450, peak: 76, reminders: 3, events: [
        TripEvent(id: UUID(), seconds: 70, title: RoadAlert.near.rawValue, speed: 64, clipID: nil, offset: nil, level: .attention, headway: 1.9),
        TripEvent(id: UUID(), seconds: 71, title: "前车距离快速缩短", speed: 62, clipID: nil, offset: nil, level: .urgent, ttc: 1.3, headway: 0.8),
        TripEvent(id: UUID(), seconds: 72, title: TripEvent.brake, speed: 41, clipID: nil, offset: nil),
        TripEvent(id: UUID(), seconds: 211, title: TripEvent.impact, speed: 28, clipID: nil, offset: nil),
        TripEvent(id: UUID(), seconds: 385, title: RoadAlert.light.rawValue, speed: 19, clipID: nil, offset: nil, level: .warning)
    ])
}

enum RiskLevel: Int, Codable {
    case attention = 1, warning, urgent
    var label: String {
        switch self {
        case .attention: return "注意"
        case .warning: return "警告"
        case .urgent: return "紧急"
        }
    }
}

struct RiskNotice: Equatable {
    let title: String
    let level: RiskLevel
    var ttc: Double? = nil
    var headway: Double? = nil
    var summary: String {
        let detail = ttc.map { String(format: " · TTC ≈%.1fs", $0) } ?? ""
        return level.label + " · " + title + detail
    }

    static func ranked(alert: RoadAlert?, traffic: String?, crossing: String?, kmh: Double?,
                       distance: Double?, ttc: Double?, sustained: Bool) -> [RiskNotice] {
        var notices = [RiskNotice]()
        let gap = headway(kmh, distance)
        if let crossing { notices.append(RiskNotice(title: crossing, level: .warning)) }
        if let traffic {
            let estimate = ttc.flatMap { (0.1...3).contains($0) && gap != nil ? $0 : nil }
            let urgent = sustained && (estimate ?? .infinity) <= 1.5
            let notice = RiskNotice(title: traffic, level: urgent ? .urgent : .warning,
                                    ttc: estimate, headway: estimate == nil ? nil : gap)
            if urgent { notices.insert(notice, at: 0) } else { notices.append(notice) }
        }
        if let alert {
            let close = alert == .near && (gap ?? .infinity) < 1
            let level: RiskLevel = close || alert == .light ? .warning : .attention
            notices.append(RiskNotice(title: alert.rawValue, level: level, headway: alert == .near ? gap : nil))
        }
        return notices
    }

    static func prioritized(_ notices: [RiskNotice]) -> [RiskNotice] {
        let rapid = notices.first { $0.title == "前车距离快速缩短" }
        return notices.filter { notice in
            guard let rapid, notice.title == RoadAlert.near.rawValue else { return true }
            return notice.level.rawValue > rapid.level.rawValue
        }.sorted { $0.level.rawValue > $1.level.rawValue }
    }

    private static func headway(_ kmh: Double?, _ metres: Double?) -> Double? {
        guard let kmh, (15...360).contains(kmh), let metres, (3...80).contains(metres) else { return nil }
        return metres * 3.6 / kmh
    }
}

/// Repeated detections cannot queue a backlog. A higher level can interrupt immediately.
struct RiskGate {
    private var last = [String: (time: Double, level: RiskLevel)]()
    private var spoken = -Double.infinity
    private var priority = 0

    mutating func record(_ item: RiskNotice, at time: Double, cooldown: Double = 8) -> Bool {
        guard time.isFinite else { return false }
        if let prior = last[item.title], time - prior.time < cooldown,
           item.level.rawValue <= prior.level.rawValue { return false }
        last[item.title] = (time, item.level)
        return true
    }

    mutating func maySpeak(_ item: RiskNotice, at time: Double, busy: Bool) -> Bool {
        let higher = item.level.rawValue > priority
        guard higher || (!busy && time - spoken >= 3) else { return false }
        guard record(item, at: time) else { return false }
        spoken = time
        priority = item.level.rawValue
        return true
    }
}
