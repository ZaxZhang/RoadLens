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
struct Instruments: View {
    @EnvironmentObject var drive: Drive
    var gps: String {
        if drive.mode == .demo { return "模拟数据" }
        if drive.mode == .parked { return "未启动" }
        if drive.denied { return "未授权定位" }
        return drive.speed == nil ? "等待 GPS" : "GPS"
    }
    var body: some View {
        GeometryReader { geo in
            let small = geo.size.height < 347 || geo.size.width <= 190
            VStack(spacing: 0) {
                HStack(spacing: 8) {
                    Image("Mark").resizable().frame(width: 30, height: 30)
                    Text("路眸").font(.system(size: 20, weight: .bold))
                    Text("ROADLENS").tracking(1).font(.system(size: 9, weight: .bold)).foregroundStyle(Color.mist)
                }.lineLimit(1).minimumScaleFactor(0.8)
                Spacer(minLength: 3)
                HStack(spacing: 5) {
                    Image(systemName: drive.mode == .demo ? "play.circle.fill" : "location.fill")
                    Text(gps)
                }
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(drive.mode == .demo ? Color.caution : drive.speed == nil ? Color.mist : Color.aqua)
                Text(drive.speed.map { String(Int($0.rounded())) } ?? "– –")
                    .font(.system(size: small ? 63 : min(86, geo.size.width * 0.405), weight: .semibold, design: .rounded))
                    .monospacedDigit().lineLimit(1).minimumScaleFactor(0.64)
                    .contentTransition(.numericText())
                    .frame(height: small ? 72 : 93)
                Text("km/h").font(.system(size: 15, weight: .semibold)).foregroundStyle(Color.mist)
                Spacer(minLength: 4)
                VStack(spacing: small ? 10 : 15) {
                    metric("car.rear.fill", "前车估距", drive.road.distance.map { Int($0.rounded()) },
                           drive.alert == .near ? .caution : .white)
                    Divider().overlay(.white.opacity(0.08))
                    metric("timer", "参考间距", drive.reference, .aqua)
                }
                .padding(.horizontal, 12).padding(.vertical, small ? 10 : 15)
                .background(Color.slate, in: RoundedRectangle(cornerRadius: 18))
                Spacer(minLength: 5)
                HStack(spacing: 5) {
                    Image(systemName: "clock")
                    if drive.active {
                        Text(String(format: "%02d:%02d:%02d", drive.elapsed / 3600, drive.elapsed / 60 % 60, drive.elapsed % 60))
                            .monospacedDigit()
                    } else { Text(Date.now, style: .time) }
                    Text("·")
                    Text(String(format: "%.1f 秒", drive.settings.seconds))
                }.font(.system(size: 12, weight: .medium)).foregroundStyle(Color.mist)
            }
            .padding(.top, small ? 8 : 17).padding(.bottom, 12).padding(.horizontal, 11)
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .foregroundStyle(.white)
        .background(LinearGradient(colors: [.slate.opacity(0.4), .ink, .ink], startPoint: .topLeading, endPoint: .bottom))
    }

    func metric(_ icon: String, _ title: String, _ value: Int?, _ color: Color) -> some View {
        HStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 13, weight: .semibold)).frame(width: 17)
            Text(title).font(.system(size: 12, weight: .medium))
            Spacer(minLength: 2)
            Text(value.map(String.init) ?? "–").font(.system(size: 21, weight: .bold, design: .rounded)).foregroundStyle(color)
            Text("m").font(.caption)
        }.foregroundStyle(Color.mist).lineLimit(1).minimumScaleFactor(0.68)
    }
}

struct RoadPanel: View {
    @EnvironmentObject var drive: Drive
    var body: some View {
        GeometryReader { geo in
            let live = drive.mode == .live
            let height = geo.size.height
            let width = geo.size.width
            ZStack {
                if live {
                    ZStack {
                        CameraSurface(session: drive.camera.session)
                        RoadOverlay()
                    }
                    .aspectRatio(16/9, contentMode: .fit)
                    .frame(width: width, height: height - 64)
                    .background(Color.black)
                    .padding(.bottom, 64)
                } else {
                    Image("NightRoad").resizable().frame(width: width, height: height)
                    LinearGradient(stops: [
                        .init(color: .ink.opacity(0.68), location: 0),
                        .init(color: .clear, location: 0.38),
                        .init(color: .clear, location: 0.78),
                        .init(color: .ink.opacity(0.96), location: 1)
                    ], startPoint: .top, endPoint: .bottom)
                    if drive.mode == .demo { DemoScene() }
                }
                VStack(spacing: 6) {
                    if drive.active { StatusRow() } else { Welcome() }
                    Spacer()
                    if drive.active { EventStrip() }
                    ControlBar()
                }.padding(.horizontal, 12).padding(.top, 12).padding(.bottom, 8)
            }.frame(width: width, height: height)
                .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.1)))
        }
    }
}

private struct Welcome: View {
    @EnvironmentObject var drive: Drive
    var body: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 7) {
                    Circle().fill(Color.aqua).frame(width: 7, height: 7)
                    Text(drive.route?.name ?? "准备出发").font(.system(size: 19, weight: .bold))
                }
                Text("仅供辅助提醒，请始终自主驾驶").font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.white.opacity(0.8))
            }.lineLimit(1).padding(.leading, 6).padding(.top, 3)
            Spacer()
            Button { drive.demo() } label: {
                Label("体验演示", systemImage: "play.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .padding(.horizontal, 14).frame(height: 42)
                    .background(.white.opacity(0.12), in: Capsule())
            }.buttonStyle(.plain).disabled(drive.saving)
        }
    }
}

private struct DemoScene: View {
    @EnvironmentObject var drive: Drive
    var body: some View {
        GeometryReader { geo in
            let close = drive.demoStep == 1
            let x = geo.size.width / 2
            let y = geo.size.height * (close ? 0.53 : 0.49)
            Image(systemName: "car.rear.fill").font(.system(size: close ? 36 : 21))
                .foregroundStyle(.white).shadow(radius: 2).position(x: x, y: y)
            Text("\(Int(drive.road.distance ?? 0)) m")
                .font(.system(size: 13, weight: .bold)).monospacedDigit()
                .foregroundStyle(Color.ink).padding(.horizontal, 9).padding(.vertical, 4)
                .background(close ? Color.caution : Color.aqua, in: Capsule())
                .position(x: x, y: y - (close ? 38 : 28))
            if drive.demoStep == 2 {
                Path { path in
                    path.move(to: CGPoint(x: x, y: geo.size.height * 0.49))
                    path.addLine(to: CGPoint(x: geo.size.width * 0.87, y: geo.size.height))
                }.stroke(Color.caution, lineWidth: 5)
            }
        }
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
        if drive.mode == .demo { return drive.alert?.rawValue ?? "模拟路况 · 仅供体验" }
        if let alert = drive.alert { return alert.rawValue }
        if drive.stale { return "等待有效画面 · 视觉提醒暂停" }
        if !drive.road.hasModel { return "模型不可用 · 车辆与信号灯检测暂停" }
        if drive.warming { return "设备较热 · 已降低检测频率" }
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
    var body: some View {
        HStack(spacing: 10) {
            if drive.mode == .demo {
                Spacer()
                Button("退出演示") { drive.finish() }.buttonStyle(PrimaryStyle()).frame(width: 156)
                Spacer()
            } else if drive.mode == .parked {
                control("路线", "map.fill") { drive.sheet = .routes }
                control("录像库", "play.rectangle.fill") { drive.reload(); drive.sheet = .library }
                control("设置", "slider.horizontal.3") { drive.sheet = .settings }
                Spacer(minLength: 3)
                Button { drive.align() } label: {
                    Label(drive.saving ? "正在保存" : "开始行程", systemImage: "location.fill")
                }.buttonStyle(PrimaryStyle()).frame(maxWidth: 186)
            } else {
                control(drive.recording ? "停录" : "录像", drive.recording ? "stop.circle.fill" : "record.circle") {
                    drive.camera.record(!drive.recording, quota: drive.settings.quotaGB)
                }
                control("保护", drive.pinned ? "lock.fill" : "lock.open") { drive.camera.pin() }
                    .disabled(!drive.recording || drive.pinned)
                control(drive.settings.speak ? "语音开" : "语音关", drive.settings.speak ? "speaker.wave.2.fill" : "speaker.slash.fill") {
                    drive.settings.speak.toggle()
                }
                Spacer(minLength: 2)
                Button("结束行程") { drive.finish() }.buttonStyle(PrimaryStyle(stop: true)).frame(maxWidth: 156)
            }
        }.disabled(drive.saving)
    }
    func control(_ label: String, _ icon: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 3) {
                Image(systemName: icon).font(.system(size: 18, weight: .medium))
                Text(label).font(.system(size: 10, weight: .semibold))
            }.frame(width: 57, height: 48).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }
}
