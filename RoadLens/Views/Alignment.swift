import SwiftUI

struct AlignmentScreen: View {
    @EnvironmentObject var drive: Drive
    @State private var accepted: MountSuggestion?
    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.height <= 380
            let width = min(290, geo.size.width * (compact ? 0.39 : 0.37))
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: compact ? 4 : 8) {
                    HStack {
                        Text("停车校准").font(.system(size: 21, weight: .bold)).fixedSize()
                        Spacer()
                        Button("返回") { drive.finish() }
                    }
                    Text("车身停正，横线对准消失点。")
                        .font(.system(size: 12)).foregroundStyle(Color.mist)
                    Text(drive.alignmentStatus)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundColor(drive.road.condition.blocksVision ? Color.caution : Color.ocean)
                        .font(.system(size: 13))
                    Spacer(minLength: 0)
                    HStack {
                        Text("后摄镜头离地")
                        Spacer()
                        Text(String(format: "%.2f m", drive.settings.height)).foregroundStyle(Color.ocean).monospacedDigit()
                    }.font(.system(size: 14, weight: .medium))
                    Slider(value: $drive.settings.height, in: 0.8...2.4, step: 0.05)
                    HStack {
                        Text("地平线位置")
                        Spacer()
                        Text("\(Int((drive.settings.horizon * 100).rounded()))%").foregroundStyle(Color.ocean).monospacedDigit()
                    }.font(.system(size: 14, weight: .medium))
                    Slider(value: $drive.settings.horizon, in: 0.32...0.59, step: 0.005)
                    Spacer(minLength: 0)
                    Text("仅供测试，可能误判，不能控制车辆。")
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(Color.caution)
                    Button(drive.canStart ? "已校准，开始监测" : drive.ready ? "请检查画面与支架" : "正在打开相机") { drive.startLive() }
                        .buttonStyle(PrimaryStyle()).disabled(!drive.canStart)
                }
                .padding(.vertical, 8).padding(.leading, 10).frame(width: width)
                VStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Label(drive.settings.vehicles.selected.title, systemImage: "car.fill")
                            .foregroundStyle(Color.ocean).lineLimit(1)
                        Text("· \(drive.captureHeight)p · 镜头\(drive.settings.lensLabel) · 朝正前方").fixedSize()
                    }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.mist)
                    CameraSurface(session: drive.camera.session, angle: drive.rotation, ready: drive.ready)
                        .aspectRatio(16/9, contentMode: .fit)
                        .overlay(alignment: .topLeading) { PerformanceBadge().padding(6) }
                        .overlay {
                            GeometryReader { frame in
                                let w = frame.size.width, h = frame.size.height
                                Path { path in
                                    let y = h * drive.settings.horizon
                                    path.move(to: CGPoint(x: 0, y: y))
                                    path.addLine(to: CGPoint(x: w, y: y))
                                    path.move(to: CGPoint(x: w / 2, y: 0))
                                    path.addLine(to: CGPoint(x: w / 2, y: h))
                                }.stroke(Color.ocean, style: StrokeStyle(lineWidth: 2, dash: [7, 3]))
                                Circle().stroke(.white, lineWidth: 2).frame(width: 17, height: 17)
                                    .position(x: w / 2, y: h * drive.settings.horizon)
                            }
                        }
                        .background(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    if let fit = drive.road.suggestion {
                        Button {
                            drive.settings.height = (fit.height * 100).rounded() / 100
                            drive.settings.horizon = fit.horizon
                            accepted = fit
                        } label: {
                            Text(String(format: "%@ · %.2f m / %.0f%% · 车道 %.2f m", accepted == nil ? "应用视觉建议" : "重新估算并应用", fit.height, fit.horizon * 100, drive.laneWidth))
                                .font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.75)
                                .padding(.horizontal, 10).frame(height: 44)
                                .background(Color.ocean.opacity(0.12), in: Capsule())
                        }
                    } else {
                        Text(String(format: "按 %.2f m 车道估算 · 保持水平并核对高度", drive.laneWidth))
                            .font(.system(size: 12)).foregroundStyle(Color.mist).frame(height: 44)
                    }
                    Text(drive.denied ? "无定位权限，行车预警暂停" :
                            (!drive.allowRecording ? "仅监测 · 不保存视频" : drive.settings.autoRecord ? "开始后自动循环录像 · 仅保存到本机" : "自动录像关闭 · 可在行程中手动开启"))
                        .font(.system(size: 12)).foregroundStyle(Color.mist)
                }.padding(.trailing, 10)
            }
        }
    }
}

struct RoadOverlay: View {
    @EnvironmentObject var drive: Drive
    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            if !drive.road.traces.isEmpty {
                ForEach(drive.road.traces, id: \.index) { line in
                    let warn = (line.index == 0 && drive.road.edge == .left) || (line.index == 1 && drive.road.edge == .right)
                    Path { path in
                        path.addLines(line.points.filter { $0.y <= drive.road.visibleBottom }.map { CGPoint(x: $0.x*w, y: $0.y*h) })
                    }.stroke(warn ? Color.orange : (line.outer ? Color.white : Color.cyan),
                             style: StrokeStyle(lineWidth: line.outer ? 2 : 3, lineCap: .round,
                                                dash: line.style == .broken ? [12,9] : []))
                        .opacity(line.style == .uncertain && !warn ? 0.4 : 1)
                }
            } else if let lanes = drive.road.lanes, drive.road.visibleBottom > max(0.54, lanes.vanishingY + 0.06) {
                let top = max(0.54, lanes.vanishingY + 0.06)
                let bottom = drive.road.visibleBottom
                Path { path in
                    path.move(to: CGPoint(x: lanes.left.x(top) * w, y: top * h))
                    path.addLine(to: CGPoint(x: lanes.right.x(top) * w, y: top * h))
                    path.addLine(to: CGPoint(x: lanes.right.x(bottom) * w, y: bottom * h))
                    path.addLine(to: CGPoint(x: lanes.left.x(bottom) * w, y: bottom * h))
                    path.closeSubpath()
                }.fill(Color.ocean.opacity(0.10))
                ForEach(0..<2, id: \.self) { i in
                    let line = i == 0 ? lanes.left : lanes.right
                    let warn = drive.road.edge == (i == 0 ? RoadAlert.left : RoadAlert.right)
                    Path { path in
                        path.move(to: CGPoint(x: line.x(top) * w, y: top * h))
                        path.addLine(to: CGPoint(x: line.x(bottom) * w, y: bottom * h))
                    }.stroke(warn ? Color.caution : Color.ocean, lineWidth: 3)
                }
            }
            ForEach(Array(drive.road.users.prefix(8).enumerated()), id: \.offset) { _, user in
                let rect = user.rect
                let color: Color = user.crossing ? .orange : .cyan
                RoundedRectangle(cornerRadius: 5).stroke(color, lineWidth: 2)
                    .frame(width: rect.width * w, height: rect.height * h)
                    .overlay(alignment: .top) {
                        Text("疑似" + user.title).font(.system(size: 10, weight: .bold)).fixedSize()
                            .foregroundStyle(.black).padding(3).background(color, in: Capsule()).offset(y: -18)
                    }
                    .position(x: rect.midX * w, y: rect.midY * h)
            }
            if let box = drive.road.vehicle, let distance = drive.road.distance {
                let color = drive.alert == .near ? Color.orange : Color.actionBlue
                RoundedRectangle(cornerRadius: 5)
                    .stroke(color, lineWidth: 2)
                    .frame(width: box.width * w, height: box.height * h)
                    .position(x: box.midX * w, y: box.midY * h)
                Text("约 \(Int(distance.rounded())) m")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(4).background(color, in: Capsule())
                    .position(x: box.midX * w, y: max(12, box.minY * h - 13))
            }
        }.clipped().allowsHitTesting(false)
    }
}
