import MapKit
import SwiftUI

struct PlannedTrip {
    let destination: MKMapItem
    let route: MKRoute
    var name: String { destination.name ?? "目的地" }
    private let points: [MKMapPoint]
    private let remaining: [Double]

    init(destination: MKMapItem, route: MKRoute) {
        self.destination = destination
        self.route = route
        let line = route.polyline
        let path = Array(UnsafeBufferPointer(start: line.points(), count: line.pointCount))
        self.points = path
        var lengths = Array(repeating: 0.0, count: path.count)
        for i in stride(from: path.count - 2, through: 0, by: -1) {
            lengths[i] = lengths[i + 1] + path[i].distance(to: path[i + 1])
        }
        self.remaining = lengths
    }
    // Route progress is approximate, particularly at bridges and overlapping road segments.
    func progress(_ location: CLLocation) -> String {
        guard points.count > 1, location.horizontalAccuracy <= 40 else { return "路线定位中" }
        let pos = MKMapPoint(location.coordinate)
        var nearest = Double.infinity, distance = 0.0
        for i in 1..<points.count {
            let a = points[i - 1], b = points[i]
            let dx = b.x - a.x, dy = b.y - a.y
            let t = min(1, max(0, ((pos.x - a.x) * dx + (pos.y - a.y) * dy) / max(0.001, dx * dx + dy * dy)))
            let projected = MKMapPoint(x: a.x + t * dx, y: a.y + t * dy)
            let error = pos.distance(to: projected)
            if error < nearest {
                nearest = error
                distance = remaining[i] + b.distance(to: projected)
            }
        }
        if nearest > 80 { return "偏离路线 · 停车后重新规划" }
        if distance <= 50 { return "已接近目的地" }
        return distance < 1000 ? "约 \(Int(distance)) m" : String(format: "约 %.1f km", distance / 1000)
    }
}

@MainActor
final class Planner: ObservableObject {
    @Published var results: [MKMapItem] = []
    @Published var options: [MKRoute] = []
    @Published var selected: MKMapItem?
    @Published var busy = false
    @Published var message = ""
    private var job: Task<Void, Never>?

    func search(_ text: String, near origin: CLLocation?) {
        let query = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return }
        job?.cancel()
        results = []; options = []; selected = nil; message = ""; busy = true
        job = Task {
            let req = MKLocalSearch.Request()
            req.naturalLanguageQuery = query
            if let origin {
                req.region = MKCoordinateRegion(center: origin.coordinate, latitudinalMeters: 60000, longitudinalMeters: 60000)
            }
            do {
                let response = try await MKLocalSearch(request: req).start()
                guard !Task.isCancelled else { return }
                results = response.mapItems
                if results.isEmpty { message = "没有匹配的地点，试试城市名和详细地址。" }
            } catch {
                guard !Task.isCancelled else { return }
                message = "搜索失败，请检查网络或换个关键词。"
            }
            busy = false
        }
    }
    func calculate(to item: MKMapItem, from origin: CLLocation?) {
        guard let origin, origin.horizontalAccuracy < 100, abs(origin.timestamp.timeIntervalSinceNow) < 15 else {
            message = "需要当前位置，请允许精准定位并等待定位完成。"; return
        }
        job?.cancel()
        selected = item; message = ""; busy = true
        job = Task {
            let req = MKDirections.Request()
            req.source = MKMapItem(placemark: MKPlacemark(coordinate: origin.coordinate))
            req.destination = item
            req.transportType = .automobile
            req.requestsAlternateRoutes = true
            do {
                let response = try await MKDirections(request: req).calculate()
                guard !Task.isCancelled else { return }
                options = response.routes.sorted { $0.expectedTravelTime < $1.expectedTravelTime }
                if options.isEmpty { message = "此地区暂无可用的驾车路线。" }
            } catch {
                guard !Task.isCancelled else { return }
                message = "无法规划路线，请检查网络和地图服务覆盖范围。"
            }
            busy = false
        }
    }
}
