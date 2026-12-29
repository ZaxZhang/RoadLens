import SwiftUI

extension Color {
    static let ink = Color(red: 0.025, green: 0.054, blue: 0.10)
    static let aqua = Color(red: 0.28, green: 0.94, blue: 0.86)
    static let mist = Color(red: 0.61, green: 0.70, blue: 0.80)
    static let slate = Color(red: 0.085, green: 0.128, blue: 0.19)
    static let caution = Color(red: 1, green: 0.73, blue: 0.29)
}

struct PrimaryStyle: ButtonStyle {
    var stop = false
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.font(.system(size: 16, weight: .bold))
            .lineLimit(1).minimumScaleFactor(0.8)
            .foregroundStyle(stop ? Color.white : Color.ink)
            .frame(maxWidth: .infinity).frame(height: 48)
            .background(stop ? Color(red: 0.74, green: 0.19, blue: 0.25) : Color.aqua, in: Capsule())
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
            layout {
                if !drive.focus {
                    Instruments()
                        .frame(width: tall ? nil : side, height: tall ? min(324, geo.size.height * 0.405) : nil)
                }
                VStack(spacing: gap) {
                    RoadPanel()
                    ControlBar()
                }
            }
            .padding(tall ? 14 : 9)
        }
        .foregroundStyle(.white)
    }
}

private struct Instruments: View {
    @EnvironmentObject var drive: Drive

    private var gps: String {
        if drive.mode == .demo { return "模拟车速" }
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
                               drive.alert == .near ? .caution : .white)
                        Divider()
                        metric("timer", "参考间距", drive.reference, .aqua)
                        HStack {
                            Text("跟车时距")
                            Spacer()
                            Text(headway).monospacedDigit()
                                .foregroundStyle(drive.alert == .near ? Color.caution : Color.white)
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
        let color: Color = drive.alert == .speed ? .caution : .aqua
        let fraction = min((drive.speed ?? 0) / 160, 1)
        return ZStack {
            Circle().fill(RadialGradient(colors: [color.opacity(0.1), .clear], center: .center, startRadius: 0, endRadius: size / 2))
            Circle().trim(from: 0, to: 0.75)
                .stroke(.white.opacity(0.10), style: StrokeStyle(lineWidth: 6, lineCap: .round))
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
                Text(drive.speed.map { String(Int($0.rounded())) } ?? "–")
                    .font(.system(size: size * 0.395, weight: .semibold, design: .rounded))
                    .monospacedDigit().frame(width: size * 0.74, height: size * 0.46)
                    .foregroundStyle(drive.alert == .speed ? Color.caution : Color.white)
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

private struct RoadPanel: View {
    @EnvironmentObject var drive: Drive
    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.black
                if drive.mode == .live {
                    CameraSurface(session: drive.camera.session, angle: drive.rotation, ready: drive.ready)
                        .aspectRatio(16/9, contentMode: .fit)
                        .overlay { RoadOverlay() }
                } else { DemoScene() }
                VStack(alignment: .leading, spacing: 6) {
                    StatusRow()
                    if drive.focus {
                        Text((drive.speed.map { String(Int($0.rounded())) } ?? "–") + " km/h")
                            .font(.system(size: 34, weight: .bold, design: .rounded)).monospacedDigit()
                            .padding(.horizontal, 13).padding(.vertical, 6)
                            .background(.black.opacity(0.72), in: RoundedRectangle(cornerRadius: 14))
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

private struct DemoScene: View {
    @EnvironmentObject var drive: Drive
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let scale = max(h, w * 0.6)
            let near = drive.alert == .near
            let color = near ? Color.caution : Color.aqua
            ZStack {
                Image("NightRoad").resizable().scaledToFill().frame(width: w, height: h)
                LinearGradient(colors: [.ink.opacity(0.55), .clear, .clear, .ink.opacity(0.8)], startPoint: .top, endPoint: .bottom)
                RoundedRectangle(cornerRadius: 9).stroke(color, lineWidth: 2)
                    .frame(width: scale * 0.35, height: scale * 0.20)
                    .position(x: w/2, y: h/2 + scale * 0.212)
                Text("约 \(Int(drive.road.distance ?? 0)) m")
                    .font(.system(size: 14, weight: .bold)).monospacedDigit()
                    .foregroundStyle(Color.ink).padding(.horizontal, 10).padding(.vertical, 4)
                    .background(color, in: Capsule())
                    .position(x: w/2, y: h/2 + scale * 0.112 - 14)
                if drive.demoStep == 2 {
                    Path { path in
                        path.move(to: CGPoint(x: w/2 + 4, y: h/2))
                        path.addLine(to: CGPoint(x: w/2 + h * 0.65, y: h))
                    }.stroke(Color.caution, lineWidth: 5)
                }
            }.frame(width: w, height: h)
        }
        .allowsHitTesting(false)
    }
}
private struct StatusRow: View {
    @EnvironmentObject var drive: Drive
    var body: some View {
        HStack(spacing: 6) {
            if drive.mode == .demo {
                Label("演示 · 模拟数据", systemImage: "play.circle").foregroundStyle(Color.caution)
            } else {
                Circle().fill(drive.recording ? Color.red : .gray).frame(width: 8, height: 8)
                Text(drive.recording ? (drive.pinned ? "已保护" : "录像中") : "未录像")
                Image(systemName: "road.lanes").foregroundStyle(drive.road.lanes == nil ? Color.mist : Color.aqua)
                Text(drive.road.lanes == nil ? "车道待识别" : "车道线")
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
        }
        .lineLimit(1).minimumScaleFactor(0.72)
        .font(.system(size: 13, weight: .semibold))
        .padding(.horizontal, 13).frame(height: 34)
        .background(.black.opacity(0.67), in: Capsule())
    }
}

private struct EventStrip: View {
    @EnvironmentObject var drive: Drive
    private var status: String? {
        if drive.mode == .demo { return drive.alert?.rawValue ?? "模拟巡航 · 仅供体验" }
        if let alert = drive.alert { return alert.rawValue }
        if drive.stale { return "等待有效画面 · 视觉提醒暂停" }
        if !drive.road.hasModel { return "模型不可用 · 车辆与信号灯检测暂停" }
        if drive.warming { return "设备较热 · 已降低检测频率" }
        if drive.showRest { return "请在合适地点停车休息" }
        if drive.speed == nil { return "暂无可靠车速 · 语音提醒暂停" }
        if let route = drive.route { return route.name + "  " + drive.remaining }
        return nil
    }
    var body: some View {
        if let status {
            Text(status).font(.system(size: 15, weight: .bold))
                .lineLimit(1).minimumScaleFactor(0.7)
                .foregroundStyle(drive.alert != nil ? Color.ink : .white)
                .padding(.horizontal, 15).frame(height: 32)
                .background(drive.alert != nil ? Color.caution : Color.black.opacity(0.76), in: Capsule())
        }
    }
}

private struct ControlBar: View {
    @EnvironmentObject var drive: Drive
    @State private var ending = false
    private let scenes = ["自动", "巡航", "跟车", "偏离", "路口"]
    var body: some View {
        HStack(spacing: 6) {
            if drive.mode == .demo {
                ForEach(scenes.indices, id: \.self) { index in
                    let selected = (drive.demoScene ?? -1) + 1 == index
                    Button { drive.chooseScene(index == 0 ? nil : index - 1) } label: {
                        Text(scenes[index]).font(.system(size: 14, weight: .semibold))
                            .foregroundStyle(selected ? Color.ink : Color.white)
                            .frame(minWidth: 44, maxWidth: .infinity, minHeight: 46)
                            .background(selected ? Color.aqua : Color.slate, in: Capsule())
                    }.accessibilityAddTraits(selected ? .isSelected : [])
                }
                Button { drive.finish() } label: {
                    Image(systemName: "xmark").font(.system(size: 16, weight: .bold))
                        .frame(width: 46, height: 46).background(.white.opacity(0.13), in: Circle())
                }.accessibilityLabel("退出演示")
            } else {
                control(drive.recording ? "停录" : "录像", drive.recording ? "stop.circle.fill" : "record.circle") {
                    drive.camera.record(!drive.recording, quota: drive.settings.quotaGB)
                }
                control(drive.pinned ? "已保护" : "保护", drive.pinned ? "lock.fill" : "lock.open") { drive.camera.pin() }
                    .disabled(!drive.recording || drive.pinned)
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
                    } message: { Text("监测和录像会同时停止。") }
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
