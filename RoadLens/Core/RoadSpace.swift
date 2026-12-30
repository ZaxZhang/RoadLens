import Foundation

/// Coordinates in metres. The vehicle center is the lateral origin. Positive Z is forward.
struct RoadSpace {
    struct Car {
        let x: Double
        let z: Double
        let width: Double
        let lead: Bool
        var source: CGRect?
        var highlighted = false
    }
    let left: Double
    let right: Double
    let heading: Double
    var cars: [Car]
    mutating func highlight(_ box: CGRect) {
        if let i = cars.firstIndex(where: { $0.source == box }) { cars[i].highlighted = true }
    }
    var demo = false
    struct Marker {
        let x, z: Double
        let user: RoadUser
    }
    var markers = [Marker]()
    var traces = [PaintTrace]()

    static func project(_ road: RoadState, boxes: [CGRect], mount: Mount) -> RoadSpace? {
        guard mount.calibrated, let lanes = road.lanes, (35...100).contains(mount.fieldOfView),
              (0.8...2.4).contains(mount.height), (0.32...0.59).contains(mount.horizon),
              abs(lanes.vanishingY - mount.horizon) < 0.025 else { return nil }
        let fx = 0.5 / tan(mount.fieldOfView * .pi / 360)
        let fy = fx * 16 / 9
        let pitch = (0.5 - mount.horizon) / fy
        let cosine = 1 / sqrt(1 + pitch*pitch)
        let heading = (lanes.left.x(lanes.vanishingY) - 0.5) * cosine / fx
        let factor = mount.height * 16 / (9 * cosine)
        let left = lanes.left.slope * factor + heading * mount.height * pitch
        let right = lanes.right.slope * factor + heading * mount.height * pitch
        guard (2.4...4.8).contains(right-left), left < 0, right > 0, abs(heading) < 0.12 else { return nil }
        var cars = [Car]()
        for box in boxes {
            let y = box.maxY
            guard y > mount.horizon + 0.028, y < 0.98, box.minX > 0.01, box.maxX < 0.99 else { continue }
            let z = mount.height * (fy - (y - 0.5)*pitch) / (y - mount.horizon)
            let depth = (z + mount.height * pitch) * cosine / fx
            let width = box.width * depth
            let x = (box.midX - 0.5) * depth
            guard (3...80).contains(z), (1.05...3.5).contains(width), abs(x - heading*z) < 7 else { continue }
            let lead = road.vehicle == box && road.distance != nil
            cars.append(Car(x: x, z: lead ? road.distance ?? z : z, width: width, lead: lead, source: box))
        }
        let shift = mount.lateral
        guard abs(shift) <= 0.4, left + shift < 0, right + shift > 0 else { return nil }
        if shift != 0 {
            cars = cars.map { Car(x: $0.x + shift, z: $0.z, width: $0.width, lead: $0.lead, source: $0.source) }
        }
        var space = RoadSpace(left: left + shift, right: right + shift, heading: heading, cars: cars)
        for line in road.traces {
            let projected = line.points.compactMap { point -> CGPoint? in
                let y = Double(point.y)
                guard y > mount.horizon + 0.04 else { return nil }
                let z = mount.height * (fy - (y - 0.5)*pitch) / (y - mount.horizon)
                let x = (Double(point.x) - 0.5) * (z + mount.height * pitch) * cosine / fx + shift
                guard (2...45).contains(z), abs(x - heading*z) < 8 else { return nil }
                return CGPoint(x: x, y: z)
            }
            if projected.count >= 6 {
                space.traces.append(PaintTrace(index: line.index, style: line.style, points: projected, bend: line.bend))
            }
        }
        if space.traces.filter({ !$0.outer }).count != 2 { space.traces.removeAll() }
        for user in road.users {
            let y = user.rect.maxY
            guard y > mount.horizon + 0.04, y < 0.97 else { continue }
            let z = mount.height * (fy - (y - 0.5)*pitch) / (y - mount.horizon)
            let x = (user.rect.midX - 0.5) * (z + mount.height * pitch) * cosine / fx
            if (3...45).contains(z), abs(x - heading*z) < 7 {
                space.markers.append(Marker(x: x + shift, z: z, user: user))
            }
        }
        return space
    }

    static func example(distance: Double, offset: Double) -> RoadSpace {
        RoadSpace(left: -1.8+offset, right: 1.8+offset, heading: 0, cars: [
            Car(x: offset, z: distance, width: 1.88, lead: true),
            Car(x: offset-3.6, z: 8, width: 1.8, lead: false),
            Car(x: offset+3.6, z: 15, width: 1.9, lead: false),
            Car(x: offset-3.6, z: 37, width: 1.95, lead: false)
        ], demo: true)
    }
}
