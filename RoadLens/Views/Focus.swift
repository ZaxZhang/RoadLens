import SwiftUI

struct RecordBadge: View {
    @EnvironmentObject var drive: Drive
    var body: some View {
        if drive.allowRecording {
            HStack(spacing: 5) {
                Circle().fill(drive.recording ? Color.red : Color.mist).frame(width: 8, height: 8)
                Text(drive.recording ? (drive.pinned ? "已保护" : "录像中") : "未录像")
            }
        } else {
            Label("仅监测", systemImage: "video.slash")
        }
    }
}

/// Anchor speed to the screen, independent of lane jitter or a missing detection.
struct FocusView: View {
    @AppStorage("monitor3D") private var monitor3D = false
    @EnvironmentObject var drive: Drive
    @State private var ending = false
    @AppStorage("minimalFocus") private var minimal = false
    private var demo: Bool { drive.mode == .demo }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let tall = w < h
            let viewHeight = min(h - 36, tall ? w * 1.04 : w * 9 / 16)
            let viewWidth = min(w, viewHeight * 16 / 9)
            ZStack {
                Color.ink
                Group {
                    if demo {
                        SimulatedRoad()
                    } else if monitor3D, let space = drive.road.space, !drive.stale {
                        RoadWorld(space: space, warning: drive.alert == .near, edge: drive.road.edge)
                    } else {
                        CameraSurface(session: drive.camera.session, angle: drive.rotation, ready: drive.ready)
                            .overlay { RoadOverlay() }
                    }
                }
                .frame(width: viewWidth, height: viewHeight).clipped()
                .mask(LinearGradient(stops: [
                    .init(color: demo ? .clear : .white, location: 0), .init(color: .white, location: 0.085),
                    .init(color: .white, location: 0.915), .init(color: demo ? .clear : .white, location: 1)
                ], startPoint: .leading, endPoint: .trailing))
                .position(x: w / 2, y: tall ? h * 0.46 : viewHeight / 2)
                VStack(spacing: 4) {
                    status
                    if w <= 504 { EventStrip() }
                    if !minimal { PerformanceBadge() }
                    Spacer(minLength: 0)
                    if tall {
                        readout(font: 71)
                            .padding(.bottom, 12)
                    }
                    controls(compact: !tall && w < 760)
                }.padding(.horizontal, 12).padding(.vertical, 10)
                    .background(LinearGradient(stops: [
                        .init(color: .ink.opacity(0.93), location: 0), .init(color: .clear, location: 0.22),
                        .init(color: .clear, location: 0.74), .init(color: .ink, location: 1)
                    ], startPoint: .top, endPoint: .bottom))
                if !tall {
                    readout(font: min(64, max(46, h * 0.15)))
                        .position(x: w / 2, y: h - 45)
                        .allowsHitTesting(false)
                }
            }.frame(width: w, height: h)
        }.foregroundStyle(.primary)
    }

    private func readout(font: CGFloat) -> some View {
        let color: Color = drive.alert == .speed ? .caution : .ocean
        return VStack(spacing: -3) {
            Text(drive.displaySpeed.map { String(Int($0.rounded())) } ?? "–")
                .font(.system(size: font, weight: .bold, design: .rounded)).monospacedDigit()
                .foregroundStyle(drive.alert == .speed ? Color.caution : Color.primary)
            HStack(spacing: 9) {
                Capsule().fill(color.opacity(0.8)).frame(width: 31, height: 2)
                Text(drive.visualOnly ? "视觉估算 km/h" : "km/h").font(.system(size: 14, weight: .semibold))
                if let speed = drive.speed, speed >= 15, let gap = drive.road.distance, !drive.stale || demo {
                    let seconds = gap * 3.6 / speed
                    Text(String(format: "时距 %.1f s", seconds)).font(.system(size: 14, weight: .semibold)).monospacedDigit()
                        .foregroundStyle(drive.alert == .near ? Color.caution : Color.primary)
                } else {
                    Capsule().fill(color.opacity(0.8)).frame(width: 31, height: 2)
                }
            }.foregroundStyle(color)
        }.padding(.horizontal, 12).padding(.vertical, 3).background(Color.ink.opacity(0.91), in: RoundedRectangle(cornerRadius: 19))
    }

    private var status: some View {
        HStack(spacing: 6) {
            if demo {
                Label("演示 · 模拟数据", systemImage: "play.circle").foregroundStyle(Color.caution)
            } else {
                RecordBadge()
                if monitor3D { Text(drive.road.space != nil && !drive.stale ? "3D 估算" : "相机") }
            }
            Spacer(minLength: 0)
            if let light = drive.road.lamp {
                Circle().fill(light == .red ? Color.red : light == .amber ? Color.yellow : Color.green).frame(width: 10, height: 10)
                Text("疑似" + light.rawValue + "灯")
            }
            if let arrow = drive.road.arrow { Image(systemName: arrow.icon); Text(arrow.rawValue) }
            if !demo && drive.road.lanes == nil {
                Image(systemName: "road.lanes").foregroundStyle(Color.mist)
                Text("待识别")
            }
        }
        .font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.75)
        .frame(height: 36)
        .overlay {
            GeometryReader { g in
                if g.size.width > 480 {
                    EventStrip().frame(width: g.size.width * 0.42, height: g.size.height)
                        .position(x: g.size.width / 2, y: g.size.height / 2)
                }
            }
        }
    }

    private func controls(compact: Bool) -> some View {
        HStack(spacing: compact ? 4 : 8) {
            Button { minimal.toggle() } label: {
                Image(systemName: minimal ? "ellipsis" : "chevron.down")
                    .font(.body.bold()).frame(width: 44, height: 48)
                    .background(.ultraThinMaterial, in: Capsule())
            }.accessibilityLabel(minimal ? "展开控制栏" : "收起控制栏")
            if !minimal {
                Button { drive.focus = false } label: { control("gauge.with.dots.needle.50percent", "仪表") }
                if demo {
                    Menu {
                        Button("自动轮播") { drive.chooseScene(nil) }
                        ForEach(0..<9, id: \.self) { i in
                            Button(["巡航", "跟车", "偏离", "路口", "排队", "切入", "横穿", "弯道", "风险"][i]) { drive.chooseScene(i) }
                        }
                    } label: { control("rectangle.stack", "场景") }
                } else if drive.allowRecording {
                    Button { drive.toggleRecording() } label: {
                        control(drive.recording ? "stop.circle.fill" : "record.circle", drive.recording ? "停录" : "录像")
                    }
                }
            }
            Spacer(minLength: 0)
            if drive.recording && !demo {
                Button { drive.protectManually() } label: {
                    control(drive.pinned ? "lock.fill" : "lock.open", drive.pinned ? "已保护" : "保护")
                }.disabled(drive.pinned)
            }
            if !demo && !minimal {
                Button { drive.settings.speak.toggle() } label: {
                    control(drive.settings.speak ? "speaker.wave.2.fill" : "speaker.slash.fill", drive.settings.speak ? "语音开" : "语音关")
                }
            }
            Button { if demo { drive.finish() } else { ending = true } } label: {
                control("xmark", demo ? "退出" : "结束").foregroundStyle(Color.red)
            }
            .alert("结束本次行程？", isPresented: $ending) {
                Button("结束行程", role: .destructive) { drive.finish(showSummary: true) }
                Button("继续监测", role: .cancel) {}
            }
        }.buttonStyle(.plain)
    }

    private func control(_ icon: String, _ title: String) -> some View {
        VStack(spacing: 4) {
            Image(systemName: icon).font(.system(size: 19, weight: .medium))
            Text(title).font(.system(size: 11, weight: .medium))
        }.frame(width: 54, height: 52).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 16))
    }
}
