import Foundation

/// A summary contains no positions, destination names or video URLs.
struct Trip: Identifiable, Codable, Equatable {
    let id: UUID
    let start: Date
    let seconds: Int
    let meters: Double
    let sampledSeconds: Double
    let peak: Double?
    let reminders: Int
    var events: [TripEvent]? = nil

    var average: Double? { sampledSeconds > 0 ? meters * 3.6 / sampledSeconds : nil }
    var distance: String { sampledSeconds > 0 ? String(format: "%.2f", meters / 1000) : "–" }

    static func timeOfDay(_ date: Date, calendar: Calendar = .current) -> String {
        String(format: "%02d:%02d", calendar.component(.hour, from: date), calendar.component(.minute, from: date))
    }

    static func clock(_ seconds: Int) -> String {
        String(format: "%02d:%02d:%02d", seconds / 3600, seconds / 60 % 60, seconds % 60)
    }

    static func adding(_ trip: Trip, to past: [Trip]) -> [Trip] {
        [trip] + Array(past.filter { $0.id != trip.id }.prefix(59))
    }

    static func csv(_ trips: [Trip]) -> String {
        let iso = ISO8601DateFormatter()
        func number(_ value: Double?) -> String {
            guard let value else { return "" }
            return String(format: "%.2f", locale: Locale(identifier: "en_US_POSIX"), value)
        }
        let rows = trips.map { trip in
            [iso.string(from: trip.start), String(trip.seconds), number(trip.sampledSeconds),
             number(trip.sampledSeconds > 0 ? trip.meters / 1000 : nil),
             number(trip.average), number(trip.peak), String(trip.reminders)].joined(separator: ",")
        }
        return (["start_utc,elapsed_s,gps_s,estimated_km,average_kmh,peak_kmh,alerts"] + rows)
            .joined(separator: "\r\n") + "\r\n"
    }
}

struct TripMeter {
    private var previous: (time: Double, kmh: Double)?
    private var lastReminder = [RoadAlert: Double]()
    private var lastRest = 0
    private(set) var meters = 0.0
    private(set) var sampled = 0.0
    private(set) var peak: Double?
    private(set) var reminders = 0

    // Integrate only consecutive trustworthy GPS speed samples. Never bridge an outage.
    mutating func observe(kmh: Double?, at timestamp: Double) {
        guard timestamp.isFinite, let kmh, (0...360).contains(kmh) else { previous = nil; return }
        if let before = previous {
            let dt = timestamp - before.time
            guard dt > 0 else { return }
            if dt <= 3 {
                meters += (kmh + before.kmh) * dt / 7.2
                sampled += dt
            }
        }
        peak = max(peak ?? 0, kmh)
        previous = (timestamp, kmh)
    }

    mutating func countRisk() { reminders += 1 }

    mutating func mark(_ alert: RoadAlert, at time: Double) -> Bool {
        guard time - (lastReminder[alert] ?? -.infinity) > 9 else { return false }
        lastReminder[alert] = time
        reminders += 1
        return true
    }

    mutating func restDue(elapsed: Int, minutes: Int) -> Bool {
        guard [30,60,90,120].contains(minutes), elapsed - lastRest >= minutes * 60 else { return false }
        lastRest = elapsed
        return true
    }

    func summary(start: Date, elapsed: Int) -> Trip {
        Trip(id: UUID(), start: start, seconds: elapsed, meters: meters,
             sampledSeconds: sampled, peak: peak, reminders: reminders)
    }
}

enum TripPeriod: String, CaseIterable {
    case today = "今天", week = "近7天", month = "近30天", all = "全部"

    func filter(_ trips: [Trip], now: Date = Date(), calendar: Calendar = .current) -> [Trip] {
        if self == .all { return trips }
        let days = self == .today ? 1 : self == .week ? 7 : 30
        guard let start = calendar.date(byAdding: .day, value: 1 - days, to: calendar.startOfDay(for: now)) else { return [] }
        return trips.filter { $0.start >= start && $0.start <= now }
    }
}

struct TripTotals {
    let elapsed: Int
    let sampled: Double
    let meters: Double
    let alerts: Int
    let peak: Double?
    var average: Double? { sampled > 0 ? meters * 3.6 / sampled : nil }
    var coverage: Int? { elapsed > 0 ? min(100, Int((100 * sampled / Double(elapsed)).rounded())) : nil }

    init(_ trips: [Trip]) {
        elapsed = trips.reduce(0) { $0 + $1.seconds }
        sampled = trips.reduce(0) { $0 + $1.sampledSeconds }
        meters = trips.filter { $0.sampledSeconds > 0 }.reduce(0) { $0 + $1.meters }
        alerts = trips.reduce(0) { $0 + $1.reminders }
        peak = trips.compactMap(\.peak).max()
    }
}
