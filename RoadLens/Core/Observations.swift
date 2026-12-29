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
