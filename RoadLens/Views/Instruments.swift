import SwiftUI

extension Color {
    private static func adaptive(_ day: UInt32, _ night: UInt32) -> Color {
        Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? night : day
            return UIColor(red: CGFloat((rgb >> 16) & 255) / 255, green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }
    static let ink = adaptive(0xEEF0F5, 0x0C0D11)
    static let canvasTop = adaptive(0xDFE9FD, 0x21222D)
    static let ocean = adaptive(0x125ACD, 0x80B7FF)
    static let mist = adaptive(0x525E73, 0xB7BECD)
    static let slate = adaptive(0xFFFFFF, 0x202127)
    static let caution = adaptive(0xA84900, 0xFFBE56)
    static let actionBlue = Color(red: 0.09, green: 0.37, blue: 0.90)
    static let signalGold = Color(red: 1, green: 0.74, blue: 0.26)
}

struct PrimaryStyle: ButtonStyle {
    var stop = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 16, weight: .bold))
            .lineLimit(1).minimumScaleFactor(0.8)
            .foregroundStyle(Color.white)
            .frame(maxWidth: .infinity).frame(height: 48)
            .background(stop ? Color(red: 0.74, green: 0.19, blue: 0.25) : Color.actionBlue, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct Cockpit: View {
    @EnvironmentObject var drive: Drive
    var body: some View {
        GeometryReader { geo in
            let tall = geo.size.height > geo.size.width
            let gap: CGFloat = tall ? 16 : 10
            let side = max(183, min(258, geo.size.width * 0.279))
            let layout = tall ? AnyLayout(VStackLayout(spacing: gap)) : AnyLayout(HStackLayout(spacing: gap))
            if drive.focus {
                FocusView()
            } else {
                layout {
                    Instruments()
                        .frame(width: tall ? nil : side, height: tall ? min(324, geo.size.height * 0.405) : nil)
                    VStack(spacing: gap) {
                        RoadPanel()
                        ControlBar()
                    }
                }.padding(tall ? 14 : 9)
            }
        }
        .foregroundStyle(.primary)
    }
}

private struct Instruments: View {
    @EnvironmentObject var drive: Drive

    private var gps: String {
        if drive.mode == .demo { return "模拟车速" }
        if drive.visualOnly { return "视觉估算" }
        if drive.denied { return "未授权定位" }
        return drive.speed == nil ? "等待 GPS" : "GPS 车速"
    }

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width > geo.size.height
            let dialSize = min(geo.size.width - 26, geo.size.height - (wide ? 42 : 133))
            let layout = wide ? AnyLayout(HStackLayout(spacing: 10)) : AnyLayout(VStackLayout(spacing: 2))
            VStack(spacing: 0) {
                Spacer(minLength: 0)
                layout {
                    dial(size: max(110, min(wide ? geo.size.width * 0.46 : 240, dialSize)))
                    VStack(spacing: 8) {
                        metric("car.rear.fill", "前车估距", drive.road.distance.map { Int($0.rounded()) },
                               drive.alert == .near ? .caution : .primary)
                        Divider()
                        metric("timer", "参考间距", drive.reference, .ocean)
                        HStack {
                            Text("跟车时距")
                            Spacer()
                            Text(headway).monospacedDigit()
                                .foregroundStyle(drive.alert == .near ? Color.caution : Color.primary)
                        }.font(.system(size: 12, weight: .medium)).foregroundStyle(Color.mist)
                    }
                }
                Spacer(minLength: 0)
                HStack(spacing: 5) {
                    Image(systemName: "clock")
                    Text(Trip.clock(drive.elapsed))
                    Spacer(minLength: 2)
                    if drive.mode == .demo {
                        Text(String(format: "设定 %.1f s", drive.settings.seconds))
                    } else if drive.visualEnabled && drive.speed != nil {
                        Text("视觉 " + (drive.road.visualSpeed.map { String(Int($0.rounded())) } ?? "–") + " km/h")
                    } else {
                        Text((drive.meters.map { String(format: "%.1f", $0 / 1000) } ?? "–") + " km")
                    }
                }.font(.system(size: 12, weight: .medium)).monospacedDigit().foregroundStyle(Color.mist)
                    .padding(.top, 10)
            }
            .lineLimit(1).minimumScaleFactor(0.67)
            .padding(.horizontal, 14).padding(.vertical, 12)
            .frame(width: geo.size.width, height: geo.size.height)
        }.panel()
    }

    private var headway: String {
        guard let meters = drive.road.distance, let speed = drive.speed, speed >= 5 else { return "– s" }
        return String(format: "约 %.1f s", meters * 3.6 / speed)
    }

    private func dial(size: CGFloat) -> some View {
        let color: Color = drive.alert == .speed ? .caution : .ocean
        let fraction = min((drive.displaySpeed ?? 0) / 160, 1)
        return ZStack {
            Circle().fill(RadialGradient(colors: [color.opacity(0.1), .clear], center: .center, startRadius: 0, endRadius: size / 2))
            Circle().trim(from: 0, to: 0.75)
                .stroke(Color.primary.opacity(0.10), style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(135))
            Circle().trim(from: 0, to: 0.75 * fraction)
                .stroke(color, style: StrokeStyle(lineWidth: 6, lineCap: .round))
                .rotationEffect(.degrees(135))
                .shadow(color: color.opacity(0.4), radius: 5)
            ForEach(0..<25, id: \.self) { tick in
                Capsule().fill(Color.mist.opacity(tick % 3 == 0 ? 0.9 : 0.38))
                    .frame(width: 1.5, height: tick % 3 == 0 ? 7 : 3)
                    .offset(y: 13 - size / 2)
                    .rotationEffect(.degrees(-135 + Double(tick) * 11.25))
            }
            VStack(spacing: 0) {
                Text(gps).font(.system(size: 12, weight: .medium)).foregroundStyle(Color.mist)
                Text(drive.displaySpeed.map { String(Int($0.rounded())) } ?? "–")
                    .font(.system(size: size * 0.395, weight: .semibold, design: .rounded))
                    .monospacedDigit().frame(width: size * 0.74, height: size * 0.46)
                    .foregroundStyle(drive.alert == .speed ? Color.caution : Color.primary)
                Text("km/h").font(.system(size: 14, weight: .semibold)).foregroundStyle(color)
            }.offset(y: size * 0.04)
        }.frame(width: size, height: size)
    }

    private func metric(_ icon: String, _ title: String, _ value: Int?, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 13)).frame(width: 17)
            Text(title).font(.system(size: 12, weight: .medium))
            Spacer(minLength: 2)
            Text(value.map(String.init) ?? "–").font(.system(size: 22, weight: .bold, design: .rounded)).foregroundStyle(color)
            Text("m").font(.caption)
        }.foregroundStyle(Color.mist)
    }
}

struct PerformanceBadge: View {
    @EnvironmentObject var drive: Drive
    @AppStorage("showAnalysisStats") private var show = false
    var body: some View {
        if show && (drive.mode == .live || drive.mode == .aligning) {
            Text(drive.performanceText).font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(.white).lineLimit(1).minimumScaleFactor(0.75)
                .padding(.horizontal, 9).padding(.vertical, 5).background(.black.opacity(0.68), in: Capsule())
                .allowsHitTesting(false)
        }
    }
}

struct PaintBadge: View {
    let traces: [PaintTrace]
    private var text: String {
        guard let left = traces.first(where: { $0.index == 0 }),
              let right = traces.first(where: { $0.index == 1 }) else { return "基础直线" }
        return "估计 · 左" + left.style.rawValue + "  右" + right.style.rawValue
    }
    var body: some View {
        Text(text).font(.system(size: 11, weight: .medium))
            .foregroundStyle(.white).padding(.horizontal, 9).padding(.vertical, 5)
            .background(.black.opacity(0.65), in: Capsule()).allowsHitTesting(false)
    }
}

private struct RoadPanel: View {
    @AppStorage("monitor3D") private var monitor3D = false
    @EnvironmentObject var drive: Drive
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black
                if drive.mode == .live {
                    if monitor3D, let space = drive.road.space, !drive.stale {
                        RoadWorld(space: space, warning: drive.alert == .near, edge: drive.road.edge)
                    } else {
                        CameraSurface(session: drive.camera.session, angle: drive.rotation, ready: drive.ready)
                            .aspectRatio(16/9, contentMode: .fit)
                            .overlay { RoadOverlay() }
                    }
                } else { SimulatedRoad() }
                VStack(alignment: .leading, spacing: 6) {
                    StatusRow().environment(\.colorScheme, .dark)
                    PerformanceBadge()
                    if drive.mode == .live && drive.detailedPaint && drive.road.lanes != nil {
                        let traces = monitor3D ? (drive.road.space?.traces ?? drive.road.traces) : drive.road.traces
                        PaintBadge(traces: traces)
                    }
                    Spacer(minLength: 0)
                    EventStrip().frame(maxWidth: .infinity)
                }.padding(11)
            }.frame(width: geo.size.width, height: geo.size.height)
        }
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(.white.opacity(0.1)))
    }
}

/// Draw the simulated scene independently from live camera observations.
struct DemoScene: View {
    @EnvironmentObject var drive: Drive
    @Environment(\.colorScheme) private var scheme
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let size = min(w * 0.29, h * 0.32)
            let x = w / 2
            let y = h * 0.665
            let warning = drive.alert == .near
            let border: Color = warning ? .signalGold : .blue
            ZStack {
                illustration
                ForEach([-1, 1], id: \.self) { side in
                    car(width: size * 0.44)
                        .opacity(0.74)
                        .position(x: x + CGFloat(side) * w * 0.33, y: h * 0.50)
                }
                car(width: size).position(x: x, y: y)
                RoundedRectangle(cornerRadius: 9).stroke(border, lineWidth: 2)
                    .frame(width: size * 1.1, height: size * 0.60).position(x: x, y: y)
                Text("约 \(Int(drive.road.distance ?? 0)) m")
                    .font(.system(size: 14, weight: .bold)).monospacedDigit()
                    .foregroundStyle(warning ? Color.black : Color.white)
                    .padding(.horizontal, 11).padding(.vertical, 4).background(border, in: Capsule())
                    .position(x: x, y: y - size * 0.30 - 14)
            }.frame(width: w, height: h)
        }.clipped().allowsHitTesting(false)
    }

    private var illustration: some View {
        let night = scheme == .dark
        let sky = night ? Color(red: 0.09, green: 0.10, blue: 0.19) : Color(red: 0.64, green: 0.80, blue: 1)
        let ground = night ? Color(red: 0.16, green: 0.17, blue: 0.22) : Color(red: 0.52, green: 0.57, blue: 0.65)
        let rightWarning = drive.demoStep == 2
        return Canvas { ctx, size in
            let w = size.width, h = size.height, x = w / 2, top = h * 0.365
            let horizon = night ? Color.indigo.opacity(0.4) : Color.white
            ctx.fill(Path(CGRect(origin: .zero, size: size)), with: .linearGradient(Gradient(colors: [sky, horizon]), startPoint: .zero, endPoint: CGPoint(x: 0, y: top)))
            ctx.fill(Path(ellipseIn: CGRect(x: w * 0.76, y: h * 0.17, width: h * 0.09, height: h * 0.09)), with: .color(.white.opacity(0.9)))
            for i in 0..<36 {
                let height = h * CGFloat(2 + (i * 17 % 11)) * 0.009
                let rect = CGRect(x: CGFloat(i) * w / 36, y: top - height, width: w / 35, height: height)
                ctx.fill(Path(rect), with: .color(ground.opacity(0.55)))
            }
            ctx.fill(Path(CGRect(x: 0, y: top, width: w, height: h)), with: .color(ground))
            func point(_ side: CGFloat, _ depth: CGFloat) -> CGPoint {
                CGPoint(x: x + side * w * (0.018 + depth * 0.36), y: top + depth * (h - top))
            }
            var lane = Path()
            lane.move(to: point(-1,0)); lane.addLine(to: point(1,0))
            lane.addLine(to: point(1,1)); lane.addLine(to: point(-1,1)); lane.closeSubpath()
            ctx.fill(lane, with: .linearGradient(Gradient(colors: [.blue.opacity(0.12), .blue.opacity(0.72)]), startPoint: CGPoint(x: x, y: top), endPoint: CGPoint(x: x, y: h)))
            for side: CGFloat in [-1,1] {
                for index in 0..<6 {
                    let z = CGFloat(index)/6, end = z + 0.105
                    var paint = Path()
                    paint.move(to: point(side,z*z)); paint.addLine(to: point(side,end*end))
                    ctx.stroke(paint, with: .color(side > 0 && rightWarning ? Color.signalGold : Color.white), lineWidth: 1 + 6 * z)
                }
                var edge = Path()
                edge.move(to: point(side*3,0)); edge.addLine(to: point(side*3,1))
                ctx.stroke(edge, with: .color(.white.opacity(0.7)), lineWidth: 2)
            }
        }
    }

    private func car(width: CGFloat) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: width * 0.10).fill(.white)
                .frame(width: width * 0.8, height: width * 0.4).offset(y: -width * 0.06)
            RoundedRectangle(cornerRadius: width * 0.05).fill(Color(white: 0.14))
                .frame(width: width * 0.68, height: width * 0.17).offset(y: -width * 0.135)
            RoundedRectangle(cornerRadius: width * 0.09)
                .fill(LinearGradient(colors: [.white, Color(white: 0.72)], startPoint: .top, endPoint: .bottom))
                .frame(width: width, height: width * 0.32).offset(y: width * 0.09)
            Capsule().fill(Color(white: 0.18)).frame(width: width * 0.87, height: width * 0.075)
            ForEach([-1,1], id: \.self) { i in
                Capsule().fill(.red).frame(width: width * 0.25, height: width * 0.042).offset(x: CGFloat(i) * width * 0.32)
            }
            Capsule().fill(Color(white: 0.25)).frame(width: width * 0.24, height: width * 0.072).offset(y: width * 0.13)
        }.frame(width: width, height: width * 0.52).shadow(color: .black.opacity(0.45), radius: 4, y: 5)
    }
}

private struct StatusRow: View {
    @AppStorage("monitor3D") private var monitor3D = false
    @EnvironmentObject var drive: Drive
    var body: some View {
        HStack(spacing: 6) {
            if drive.mode == .demo {
                Label("演示 · 模拟数据", systemImage: "play.circle").foregroundStyle(Color.caution)
            } else {
                RecordBadge()
                Image(systemName: "road.lanes").foregroundStyle(drive.road.lanes == nil ? Color.mist : Color.ocean)
                if monitor3D { Text(drive.road.space != nil && !drive.stale ? "3D 估算" : "相机") }
                else { Text(drive.road.lanes == nil ? "车道待识别" : "车道线") }
            }
            Spacer(minLength: 4)
            if let lamp = drive.road.lamp {
                Circle().fill(lamp == .red ? Color.red : lamp == .amber ? .yellow : .green)
                    .frame(width: 11, height: 11)
                Text("疑似" + lamp.rawValue + "灯")
            }
            if let arrow = drive.road.arrow {
                Image(systemName: arrow.icon)
                Text("地标 · " + arrow.rawValue)
            }
            if drive.mode == .demo {
                Button { drive.focus = true } label: {
                    Label("专注", systemImage: "viewfinder").foregroundStyle(Color.ocean).frame(minHeight: 44)
                }.buttonStyle(.plain)
            }
        }
        .lineLimit(1).minimumScaleFactor(0.72)
        .font(.system(size: 13, weight: .semibold))
        .padding(.horizontal, 13).frame(height: 34)
        .background(.black.opacity(0.67), in: Capsule())
    }
}

struct EventStrip: View {
    @EnvironmentObject var drive: Drive
    private var status: String? {
        if let title = drive.trafficTitle, drive.alert == nil || drive.alert == .near { return title }
        if let crossing = drive.crossingTitle, drive.alert == nil { return crossing }
        if drive.mode == .demo && drive.demoStep == 7 { return "模拟缓弯 · 左虚右实" }
        if drive.mode == .demo { return drive.alert?.rawValue ?? drive.queueMessage ?? "模拟巡航 · 仅供体验" }
        if let alert = drive.alert { return alert.rawValue }
        if drive.stale { return "等待有效画面 · 视觉提醒暂停" }
        if drive.road.condition.blocksVision { return drive.road.condition.rawValue + " · 视觉暂停" }
        if !drive.road.hasModel { return "模型不可用 · 车辆与信号灯检测暂停" }
        if let banner = drive.incidentBanner { return banner }
        if let queue = drive.queueMessage { return queue }
        if drive.warming { return "设备较热 · 已降低检测频率" }
        if drive.showRest { return "请在合适地点停车休息" }
        if drive.visualOnly { return "仅视觉估算 · 行车预警暂停" }
        if drive.speed == nil { return "暂无可靠车速 · 行车预警暂停" }
        if drive.road.condition == .dim { return "光线较暗 · 识别受限" }
        if let route = drive.route, !drive.prefersAmap { return route.name + "  " + drive.remaining }
        if drive.powerSaving { return "低电量模式 · 已降低检测频率" }
        return nil
    }
    var body: some View {
        if let status {
            Text(status).font(.system(size: 15, weight: .bold))
                .lineLimit(1).minimumScaleFactor(0.7)
                .foregroundStyle((drive.alert != nil || drive.trafficTitle != nil || drive.crossingTitle != nil) ? Color.black : .white)
                .padding(.horizontal, 15).frame(height: 32)
                .background((drive.alert != nil || drive.trafficTitle != nil || drive.crossingTitle != nil) ? Color.signalGold : Color.black.opacity(0.76), in: Capsule())
        }
    }
}

private struct ControlBar: View {
    @EnvironmentObject var drive: Drive
    @State private var ending = false
    private let scenes = ["自动", "巡航", "跟车", "偏离", "路口", "排队", "切入", "横穿", "弯道"]
    private var sceneButtons: some View {
        ForEach(scenes.indices, id: \.self) { index in
            let selected = (drive.demoScene ?? -1) + 1 == index
            Button { drive.chooseScene(index == 0 ? nil : index - 1) } label: {
                Text(scenes[index]).font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(selected ? Color.white : Color.primary)
                    .frame(minWidth: 30, maxWidth: .infinity, minHeight: 46)
                    .background(selected ? Color.actionBlue : Color.slate, in: Capsule())
            }.accessibilityAddTraits(selected ? .isSelected : [])
        }
    }
    var body: some View {
        HStack(spacing: drive.mode == .demo ? 3 : 6) {
            if drive.mode == .demo {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 3) {
                        sceneButtons
                    }.frame(minWidth: 390)
                    Menu {
                        ForEach(scenes.indices, id: \.self) { index in
                            Button(scenes[index]) { drive.chooseScene(index == 0 ? nil : index - 1) }
                        }
                    } label: {
                        Label("场景 · " + scenes[(drive.demoScene ?? -1) + 1], systemImage: "rectangle.stack")
                            .frame(maxWidth: .infinity, minHeight: 46).background(Color.slate, in: Capsule())
                    }
                }
                Button { drive.finish() } label: {
                    Image(systemName: "xmark").font(.system(size: 16, weight: .bold))
                        .frame(width: 46, height: 46).background(Color.slate, in: Circle())
                }.accessibilityLabel("退出演示")
            } else {
                if drive.allowRecording {
                    control(drive.recording ? "停录" : "录像", drive.recording ? "stop.circle.fill" : "record.circle") {
                        drive.toggleRecording()
                    }
                    control(drive.pinned ? "已保护" : "保护", drive.pinned ? "lock.fill" : "lock.open") { drive.protectManually() }
                        .disabled(!drive.recording || drive.pinned)
                }
                control(drive.settings.speak ? "语音开" : "语音关", drive.settings.speak ? "speaker.wave.2.fill" : "speaker.slash.fill") {
                    drive.settings.speak.toggle()
                }
                control(drive.focus ? "仪表" : "专注", drive.focus ? "gauge.with.dots.needle.50percent" : "viewfinder") {
                    drive.focus.toggle()
                }
                Spacer(minLength: 0)
                Button("结束行程") { ending = true }.buttonStyle(PrimaryStyle(stop: true)).frame(maxWidth: 142)
                    .alert("结束本次行程？", isPresented: $ending) {
                        Button("结束行程", role: .destructive) { drive.finish(showSummary: true) }
                        Button("继续监测", role: .cancel) {}
                    } message: { Text(drive.recording ? "监测和录像会同时停止。" : "将停止相机监测。") }
            }
        }.buttonStyle(.plain).disabled(drive.saving)
    }
    private func control(_ label: String, _ icon: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 18, weight: .medium))
                Text(label).font(.system(size: 11, weight: .medium))
            }.frame(width: 55, height: 48).background(Color.slate, in: RoundedRectangle(cornerRadius: 14))
        }
    }
}
