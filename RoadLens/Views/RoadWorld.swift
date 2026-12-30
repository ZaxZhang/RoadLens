import SwiftUI

/// Project a small 3D mesh with a fixed chase camera, drawing distant surfaces first.
private struct ChaseCamera {
    let size: CGSize
    var focal: CGFloat { min(size.height * 1.57, size.width * 1.12) }
    func point(_ x: Double, _ z: Double, _ height: Double = 0) -> CGPoint {
        let scale = focal / (13 + z)
        return CGPoint(x: size.width * 0.5 + x * scale,
                       y: size.height * (0.24 + 6.7 / (13 + z)) - height * scale)
    }

    func car(_ c: inout GraphicsContext, _ car: RoadSpace.Car, ego: Bool, night: Bool, warning: Bool) {
        let x = car.x, z = car.z, width = min(car.width, 2.45)
        let length = width * 2.35
        func p(_ side: Double, _ depth: Double, _ y: Double) -> CGPoint {
            point(x + side * width, z + depth * length, y * width)
        }
        func face(_ points: [CGPoint], _ color: Color) {
            var path = Path()
            path.addLines(points); path.closeSubpath()
            c.fill(path, with: .color(color))
        }
        let body = ego ? Color(red: 0.09, green: 0.46, blue: 1) :
            (car.highlighted || (car.lead && warning) ? Color.orange : (night ? Color(white: 0.75) : Color(white: 0.98)))
        let glass = Color(red: 0.08, green: 0.14, blue: 0.23)
        let dark = Color(red: 0.12, green: 0.17, blue: 0.24)
        face([p(-0.57,-0.035,0),p(0.57,-0.035,0),p(0.56,1.02,0),p(-0.56,1.02,0)], .black.opacity(0.24))
        for s in [-1.0, 1.0] {
            for d in [0.12, 0.79] {
                face([p(s*0.49,d,0),p(s*0.35,d,0),p(s*0.35,d,0.24),p(s*0.49,d,0.24)], .black)
            }
            face([p(s*0.5,0.03,0.1),p(s*0.5,0.95,0.1),p(s*0.49,1,0.42),p(s*0.48,0.04,0.5)], dark)
            face([p(s*0.46,0.11,0.5),p(s*0.37,0.27,0.76),p(s*0.36,0.6,0.76),p(s*0.46,0.82,0.5)], glass)
        }
        func strip(_ w: Double, _ a: Double, _ h: Double, _ v: Double, _ b: Double, _ k: Double, _ color: Color) {
            face([p(-w,a,h),p(w,a,h),p(v,b,k),p(-v,b,k)],color)
        }
        strip(0.49,1,0.42,0.47,0.8,0.51,body)
        strip(0.47,0.8,0.51,0.36,0.6,0.76,glass)
        strip(0.36,0.6,0.76,0.37,0.27,0.76,body)
        strip(0.31,0.55,0.77,0.32,0.31,0.77,dark)
        strip(0.37,0.27,0.76,0.46,0.1,0.51,glass)
        strip(0.46,0.1,0.51,0.49,0,0.46,body)
        strip(0.49,0,0.46,0.46,0,0.12,body)
        strip(0.46,0,0.19,0.42,0,0.1,dark)
        strip(0.47,0,0.43,0.47,0,0.36,glass)
        strip(0.46,0,0.417,0.46,0,0.38,.red)
        strip(0.12,0,0.32,0.12,0,0.24,glass)
        // Keep extra surfaces on nearby vehicles only.
        if ego || z < 22 {
            strip(0.33,0.265,0.75,0.40,0.17,0.60,.white.opacity(night ? 0.07 : 0.16))
            strip(0.105,0,0.31,0.105,0,0.25,.white.opacity(0.75))
            for side in [-1.0, 1.0] {
                face([p(side*0.28,0,0.42),p(side*0.46,0,0.42),
                      p(side*0.44,0,0.36),p(side*0.34,0,0.36)], Color(red: 1, green: 0.28, blue: 0.20))
                face([p(side*0.44,0.62,0.54),p(side*0.57,0.6,0.56),
                      p(side*0.57,0.57,0.51),p(side*0.44,0.57,0.50)],body)
            }
        }
    }
}

struct RoadWorld: View {
    let space: RoadSpace
    var warning = false
    var edge: RoadAlert?
    var travel = 0.0
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        let night = scheme == .dark
        let sky = night ? Color(red: 0.045, green: 0.07, blue: 0.13) : Color(red: 0.87, green: 0.92, blue: 0.99)
        let asphalt = night ? Color(red: 0.12, green: 0.16, blue: 0.23) : Color(red: 0.54, green: 0.61, blue: 0.7)
        Canvas { context, size in
            let camera = ChaseCamera(size: size)
            let floor = Path(CGRect(origin: .zero, size: size))
            context.fill(floor, with: .linearGradient(Gradient(colors: [sky, asphalt]), startPoint: CGPoint(x: 0, y: size.height*0.18), endPoint: CGPoint(x: 0, y: size.height*0.63)))
            func band(_ x: Double, _ end: Double, _ near: Double, _ far: Double, _ color: Color) {
                let a = space.heading * near, b = space.heading * far
                var path = Path()
                path.addLines([camera.point(x+a,near),camera.point(end+a,near),camera.point(end+b,far),camera.point(x+b,far)])
                path.closeSubpath()
                context.fill(path, with: .color(color))
            }
            if !space.traces.isEmpty {
                for line in space.traces {
                    let warn = (line.index == 0 && edge == .left) || (line.index == 1 && edge == .right)
                    var path = Path()
                    path.addLines(line.points.map { camera.point(Double($0.x),Double($0.y)) })
                    let tint: Color = warn ? .orange : (line.outer ? .white : .cyan)
                    let alpha = line.style == .uncertain && !warn ? 0.4 : 0.95
                    context.stroke(path, with: .color(tint.opacity(alpha)),
                                   style: StrokeStyle(lineWidth: line.outer ? 1.5 : 2.5, lineCap: .round,
                                                      dash: line.style == .broken ? [10,7] : []))
                }
            } else {
                band(space.left,space.right,-6,80,.blue.opacity(night ? 0.32 : 0.24))
                for side in [space.left,space.right] {
                    let inset = side < 0 ? 0.13 : -0.13
                    band(side, side+inset, -6, 80, .white.opacity(night ? 0.10 : 0.16))
                    let active = side < 0 ? edge == .left : edge == .right
                    let tint: Color = active ? .orange : .white
                    band(side-0.06,side+0.06,-6,80,tint.opacity(0.93))
                    if space.demo {
                        let outer = side + (side < 0 ? -3.6 : 3.6)
                        band(outer-0.05,outer+0.05,-6,80,.white.opacity(0.6))
                        for i in 0..<15 {
                            let z = Double(i)*6 - travel.truncatingRemainder(dividingBy: 6)
                            let mark = side + (side < 0 ? -0.24 : 0.24)
                            band(mark-0.05,mark+0.05,z,z+2.9,.white.opacity(0.86))
                        }
                    }
                }
            }
            for car in space.cars.sorted(by: { $0.z > $1.z }) {
                camera.car(&context, car, ego: false, night: night, warning: warning)
            }
            camera.car(&context, .init(x: 0, z: 0, width: 1.9, lead: false), ego: true, night: night, warning: false)
            if let car = space.cars.first(where: { $0.lead }) {
                let tip = camera.point(car.x,car.z,1.8)
                let label = String(format: "≈ %.0f m", car.z)
                var obstacles = space.cars.map { vehicle -> CGRect in
                    let top = camera.point(vehicle.x-vehicle.width*0.55, vehicle.z, vehicle.width*0.85)
                    let bottom = camera.point(vehicle.x+vehicle.width*0.55, vehicle.z)
                    return CGRect(x: top.x, y: top.y-3, width: bottom.x-top.x, height: bottom.y-top.y+6)
                }
                for marker in space.markers.prefix(8) {
                    let foot = camera.point(marker.x, marker.z)
                    obstacles.append(CGRect(x: foot.x-16,y: foot.y-32,width: 32,height: 34))
                }
                let center = LabelPlacement.center(tip: tip, size: size, obstacles: obstacles)
                if let center {
                    context.fill(Path(roundedRect: CGRect(x: center.x-31,y: center.y-10,width: 62,height: 20),cornerRadius: 10), with: .color(warning ? .orange : .black.opacity(0.74)))
                    context.draw(Text(label).font(.caption.bold()).foregroundColor(warning ? .black : .white), at: center)
                }
            }
            for marker in space.markers.prefix(8) {
                let foot = camera.point(marker.x, marker.z)
                let spot = CGPoint(x: foot.x, y: foot.y - 16)
                let color: Color = marker.user.crossing ? .orange : .cyan
                context.fill(Path(ellipseIn: CGRect(x: foot.x-11,y: foot.y-2,width: 22,height: 5)), with: .color(.black.opacity(0.35)))
                context.fill(Path(ellipseIn: CGRect(x: spot.x-15,y: spot.y-15,width: 30,height: 30)), with: .color(.black.opacity(0.6)))
                context.fill(Path(ellipseIn: CGRect(x: spot.x-14, y: spot.y-14, width: 28, height: 28)), with: .color(color))
                let symbol = marker.user.kind == .motorcycle ? Text("摩") : Text(Image(systemName: marker.user.icon))
                context.draw(symbol.font(.system(size: 15, weight: .bold)).foregroundColor(.black), at: spot)
            }
        }.clipped().allowsHitTesting(false)
    }
}

struct SimulatedRoad: View {
    @EnvironmentObject private var drive: Drive
    private func demoSpace(at date: Date) -> RoadSpace {
        var scene = RoadSpace.example(distance: drive.road.distance ?? 64, offset: drive.demoStep == 2 ? -1.05 : 0)
        if drive.demoStep == 5 {
            scene.cars.removeLast()
            let phase = reduce ? Double(drive.mergePhase) : drive.mergeProgress(at: date)
            let x = min(0.0, -3.6 + phase * 1.2)
            scene.cars[0] = .init(x: x, z: drive.road.distance ?? 46, width: 1.88,
                                  lead: drive.mergePhase >= 2, highlighted: drive.mergePhase >= 2)
        }
        if drive.demoStep == 7 {
            let phase = reduce ? 0 : drive.mergeProgress(at: date)
            let bend = 0.004 + 0.001 * sin(phase * .pi / 3)
            func shift(_ z: Double) -> Double { bend * pow(max(0, z), 2) }
            scene.cars = scene.cars.map { car in
                RoadSpace.Car(x: car.x + shift(car.z), z: car.z, width: car.width, lead: car.lead)
            }
            for index in -1...2 {
                let x = Double(index) * 3.6 - 1.8
                let points = (-5...55).map { CGPoint(x: x + shift(Double($0)), y: Double($0)) }
                scene.traces.append(PaintTrace(index: index, style: index == 0 ? .broken : .solid,
                                               points: points, bend: bend))
            }
        }
        if drive.demoStep == 6 {
            let phase = reduce ? Double(drive.mergePhase) : drive.mergeProgress(at: date)
            let person = RoadUser(kind: .person, rect: .zero, crossing: drive.crossingTitle != nil)
            scene.markers = [
                .init(x: -3.3 + phase * 1.08, z: 11, user: person),
                .init(x: 2.6, z: 20, user: .init(kind: .bicycle, rect: .zero, crossing: false)),
                .init(x: -2.8, z: 27, user: .init(kind: .motorcycle, rect: .zero, crossing: false))
            ]
        }
        return scene
    }
    @AppStorage("demo3D") private var enabled = true
    @Environment(\.accessibilityReduceMotion) private var reduce
    var body: some View {
        if enabled || drive.demoStep >= 6 {
            TimelineView(.animation(minimumInterval: 1.0/24, paused: reduce)) { tick in
                let seconds = tick.date.timeIntervalSinceReferenceDate
                let space = demoSpace(at: tick.date)
                RoadWorld(space: space, warning: drive.alert == .near, edge: drive.road.edge,
                          travel: reduce ? 0 : seconds * (drive.speed ?? 0) / 3.6)
            }
        } else { DemoScene() }
    }
}
