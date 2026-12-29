import Foundation

struct TripEvent: Codable, Equatable, Identifiable {
    let id: UUID
    let seconds: Double
    let title: String
    let speed: Double?
    let clipID: UUID?
    let offset: Double?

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
                              meters: 6050, sampledSeconds: 450, peak: 76, reminders: 2, events: [
        TripEvent(id: UUID(), seconds: 70, title: RoadAlert.near.rawValue, speed: 64, clipID: nil, offset: nil),
        TripEvent(id: UUID(), seconds: 72, title: TripEvent.brake, speed: 41, clipID: nil, offset: nil),
        TripEvent(id: UUID(), seconds: 211, title: TripEvent.impact, speed: 28, clipID: nil, offset: nil),
        TripEvent(id: UUID(), seconds: 385, title: RoadAlert.light.rawValue, speed: 19, clipID: nil, offset: nil)
    ])
}
