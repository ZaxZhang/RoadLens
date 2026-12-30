import SwiftUI
import UniformTypeIdentifiers

struct Review: View {
    @EnvironmentObject private var drive: Drive
    @State private var importing = false
    @State private var url: URL?
    @State private var failed = false

    var body: some View {
        Group {
            if let url {
                ReviewPlayer(url: url) { self.url = nil }.id(url)
            } else {
                List {
                    Section {
                        Button { importing = true } label: {
                            Label("从文件导入视频", systemImage: "folder.badge.plus")
                        }
                        if failed { Text("无法导入，请确认文件可用。").foregroundStyle(Color.caution) }
                    } footer: {
                        Text("支持系统可解码的 MOV、MP4。相册视频可先存储到「文件」。仅在本机分析，不录音、不写入行程。")
                    }
                    if !drive.clips.isEmpty {
                        Section("本机行车录像") {
                            ForEach(drive.clips) { clip in
                                Button { self.url = clip.url } label: {
                                    Label(clip.date.formatted(date: .abbreviated, time: .standard), systemImage: "film")
                                }
                            }
                        }
                    }
                }
                .fileImporter(isPresented: $importing, allowedContentTypes: [.movie]) { result in
                    do { url = try result.get() } catch { failed = true }
                }
            }
        }.navigationTitle("离线视频分析")
    }
}

private struct ReviewPlayer: View {
    let url: URL
    let close: () -> Void
    @EnvironmentObject private var drive: Drive
    @Environment(\.scenePhase) private var phase
    @State private var session = VideoReview()
    @State private var frame: ReviewFrame?
    @State private var length = 0.0
    @State private var cursor = 0.0
    @State private var start: Double? = 0
    @State private var request = 0
    @State private var playing = false
    @State private var busy = true
    @State private var ended = false
    @State private var failed = false
    @State private var calibrated = false
    @State private var stationary = false
    @State private var height = 1.3
    @State private var horizon = 0.46
    @State private var inspectContinuity = false
    @State private var detailedReview = true
    @State private var showLights = false
    @State private var lastHint: Double?
    @State private var bottom = 0.94
    @State private var fov = 68.0
    @State private var log = ReviewLog()
    @State private var viewMode = 1

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width > geo.size.height
            let layout = wide ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 12))
            layout {
                ZStack {
                    Color.black
                    if let frame {
                        if viewMode == 2, let space = frame.road.space {
                            RoadWorld(space: space, edge: frame.road.edge)
                        } else {
                            ReviewPicture(frame: frame, overlay: viewMode != 0, showLights: showLights, hint: lastHint)
                        }
                    }
                    if busy && !playing { ProgressView().tint(.white) }
                }
                .frame(width: wide ? geo.size.width * 0.55 : geo.size.width,
                       height: wide ? geo.size.height : min(geo.size.height * 0.4, geo.size.width * 0.63))
                ScrollView {
                    VStack(alignment: .leading, spacing: 14) {
                        controls
                        if failed { Text("读取失败，请改用本机可播放的 MOV 或 MP4 文件。").foregroundStyle(Color.caution) }
                        if let frame { readings(frame) }
                        if !log.marks.isEmpty { timeline }
                        options
                        Button("更换视频", action: close)
                    }.padding(.horizontal, 14).padding(.bottom)
                }
            }
        }
        .onAppear { height = drive.settings.height; horizon = drive.settings.horizon }
        .task(id: request) { await run() }
        .onChange(of: phase) { _, value in if value != .active { playing = false } }
    }

    private var controls: some View {
        VStack {
            HStack {
                Text(String(format: "%.3f / %.1f s", cursor, length)).font(.caption.monospacedDigit())
                Spacer()
                Text("视频时间").font(.caption).foregroundStyle(.secondary)
            }
            Picker("道路视图", selection: $viewMode) {
                Text("原画").tag(0)
                Text("标注").tag(1)
                Text("3D 道路").tag(2)
            }.pickerStyle(.segmented)
            if viewMode == 2 {
                Text(frame?.road.space != nil ? "3D 估算 · 仅显示部分识别目标" :
                    (calibrated ? "缺少可靠车道或目标数据，已回到标注画面" : "请先在下方核对视频标定并启用估距，当前显示标注"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            Slider(value: $cursor, in: 0...max(length, 0.01), onEditingChanged: { editing in
                if !editing { seek(cursor) }
            }).disabled(busy || length <= 0).accessibilityLabel("定位视频时间")
            HStack {
                Button {
                    if playing { playing = false }
                    else if ended { seek(0, play: true) }
                    else { playing = true; request += 1 }
                } label: {
                    Label(playing ? "暂停" : ended ? "重播" : "连续分析", systemImage: playing ? "pause.fill" : "play.fill")
                }.disabled((busy && !playing) || failed)
                Spacer()
                Button("下一帧") { request += 1 }.disabled(busy || ended || failed)
            }.buttonStyle(.bordered)
        }
    }

    private var timeline: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("事件回看 · \(log.marks.count)", systemImage: "bookmark.fill").font(.headline)
            Text("暂停后点事件回看前 1 秒。仅保留本次分析最近 100 条，均需人工核实。")
                .font(.caption).foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack {
                    ForEach(log.marks) { mark in
                        Button {
                            viewMode = 1
                            seek(max(0, mark.time - 1))
                        } label: {
                            VStack(alignment: .leading) {
                                Text(mark.title).font(.subheadline.bold())
                                Text(String(format: "%.2f s", mark.time)).font(.caption.monospacedDigit())
                            }.padding(10).background(Color.ocean.opacity(0.12), in: RoundedRectangle(cornerRadius: 12))
                        }.disabled(busy || failed)
                    }
                }
            }.frame(height: 66)
        }
    }

    private func readings(_ f: ReviewFrame) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if f.road.condition.blocksVision {
                Label("视觉分析暂停 · " + f.road.condition.rawValue, systemImage: "eye.slash").foregroundStyle(Color.caution)
            } else {
                if f.road.condition == .dim { Text("光线较暗 · 请核实识别结果").foregroundStyle(Color.caution) }
                Text(f.road.hasModel ? "车辆 \(f.cars.count)  ·  车道线\(f.road.lanes != nil ? "双侧" : (f.road.markings.isEmpty ? (f.road.fragments.isEmpty ? "未知" : "局部候选") : "单侧候选"))" : "车辆模型不可用")
            }
            Text("信号灯  \(f.road.lamp?.rawValue ?? "–")   ·   地面箭头  \(f.road.arrow?.rawValue ?? "–")")
            if !f.road.fragments.isEmpty {
                Text("薄荷绿短线为当前帧的局部标线候选，不用于测距或预警。").font(.caption)
            }
            if f.road.reviewFallback && f.road.hasModel {
                Text("增强模型加载失败，已使用 Tiny。").foregroundStyle(Color.caution)
            }
            if !f.road.continuityBoxes.isEmpty {
                Text("蓝色虚框为大车低分候选，仅供复核，不计入车辆数或测距。").font(.caption)
            }
            if !f.road.nightCandidates.isEmpty {
                Text("黄色虚框为提亮后发现的疑似车辆，不参与估距或碰撞时间计算。").foregroundStyle(Color.yellow)
            }
            if f.street.unavailable {
                Text("行人和标牌识别暂不可用").foregroundStyle(Color.caution)
            }
            if !f.road.condition.blocksVision && !f.observations.isEmpty {
                Text(f.observations.joined(separator: " · ")).foregroundStyle(Color.caution).bold()
            }
            Text("紫框为疑似行人。横移不代表完成变道。切入方向和标牌数字仅供复核，不能判断道路适用限速。").font(.caption).foregroundStyle(.secondary)
            if f.measured {
                LabeledContent("本车视觉估速", value: f.road.visualSpeed.map { String(format: "%.0f km/h", $0) } ?? "–")
                if f.road.travelMetres > 0 {
                    LabeledContent("有效片段累计位移", value: String(format: "约 %.0f m", f.road.travelMetres))
                    Text("仅累计连续有效估速片段，跳转后清零。").font(.caption)
                }
                if f.road.poseMismatch {
                    Text("地平线或推算车道宽度与标定不符，已暂停测量。").foregroundStyle(Color.caution)
                } else if f.road.lanes == nil {
                    Text("缺少双侧标线，暂停估速和估距。")
                } else if (1...2).contains(f.road.leadSamples) {
                    Text("正在确认前车 · 连续有效观测 \(f.road.leadSamples)/3")
                } else if f.road.distance == nil {
                    Text("未确认本车道前车，或目标位置与标定不符。")
                }
                if f.road.visualSpeed == nil && f.road.lanes != nil && !f.road.poseMismatch {
                    Text("估速需要连续帧、清晰路面纹理与稳定视角。").font(.caption)
                }
                LabeledContent("前车估距", value: f.road.distance.map { String(format: "%.1f m", $0) } ?? "–")
                if let delta = f.road.rangeSensitivity {
                    Text(String(format: "当前检测框底边上下移动 2 个分析像素，单帧估距最多变化 %.1f m。仅反映像素敏感度，实际误差可能更大。", delta))
                        .font(.caption).foregroundStyle(.secondary)
                }
                LabeledContent("接近速度", value: f.approach.map { String(format: "%+.1f km/h", $0.closing * 3.6) } ?? "–")
                LabeledContent("预计碰撞时间", value: f.approach?.ttc.map { String(format: "%.1f s", $0) } ?? "–")
                Text("正值表示接近。按相对速度不变估算，仅显示 12 秒内的结果。横线代表无可用估计，不能据此判断安全。")
                    .font(.caption).foregroundStyle(.secondary)
            } else if calibrated { Text("仅 16:9 横屏视频支持估距。").foregroundStyle(Color.caution) }
        }.font(.subheadline.monospacedDigit())
    }

    private var options: some View {
        VStack(alignment: .leading, spacing: 10) {
            Divider()
            Toggle("增强车辆识别 · YOLOX M", isOn: $detailedReview)
                .onChange(of: detailedReview) { _, _ in log = ReviewLog(); seek(cursor) }
            Text("仅影响视频回放。分析较慢或发热时，关闭可切回 Tiny。").font(.caption)
            if detailedReview {
                Toggle("复核大车漏检", isOn: $inspectContinuity)
                    .onChange(of: inspectContinuity) { _, _ in seek(cursor) }
                Text("只在近期连续识别到大车、当前帧仍有相符候选时显示蓝色虚框。").font(.caption)
            }
            Toggle("标出侧方成排亮点", isOn: $showLights)
                .onChange(of: showLights) { _, _ in seek(cursor) }
            if showLights {
                Text("粉色虚框仅标注亮点，可能来自车灯、护栏或反光，不计入车辆数。").font(.caption)
            }
            Text("视频标定").font(.headline)
            Text("请核对原片参数，未知时保持关闭。初始高度和地平线来自当前车款，水平视场角为示例。修改仅用于本次回放。").font(.caption)
            if !calibrated {
                Stepper(String(format: "道路下沿 %.0f%%", bottom * 100), value: $bottom, in: 0.60...0.94, step: 0.01)
                    .onChange(of: bottom) { _, _ in log = ReviewLog(); seek(cursor) }
                Text("标注模式下，将黄线调到引擎盖上沿。下方不参与标线和测速采样。").font(.caption)
                if let frame, abs(Double(frame.image.width) / Double(frame.image.height) - 16.0/9) < 0.025,
                   let fit = frame.road.suggestion {
                    Button(String(format: "采用建议 %.2f m · 地平线 %.1f%%", fit.height, fit.horizon * 100)) {
                        height = fit.height
                        horizon = fit.horizon
                        seek(cursor)
                    }
                }
                if let y = lastHint {
                    Button(String(format: "采用最近的多帧地平线 %.1f%%", y * 100)) {
                        horizon = y
                        seek(cursor)
                    }
                    Text("请先核对橙色虚线。此操作不修改镜头高度，也不会开启测量。").font(.caption)
                }
                Text(String(format: "连续分析平直道路后可提供建议，假设车道宽 %.2f m。请核实视场角及实际高度。", drive.laneWidth)).font(.caption)
                Stepper(String(format: "镜头高度 %.2f m", height), value: $height, in: 0.8...2.4, step: 0.05)
                Stepper(String(format: "地平线 %.1f%%", horizon * 100), value: $horizon, in: 0.32...0.59, step: 0.005)
                Stepper(String(format: "水平视场角 %.0f°", fov), value: $fov, in: 35...100)
                    .onChange(of: fov) { _, _ in seek(cursor) }
            }
            Toggle("已核对参数，启用实验估距和估速", isOn: $calibrated)
                .onChange(of: calibrated) { _, _ in log = ReviewLog(); seek(cursor) }
            if calibrated {
                Toggle("本车静止，检查前车起步", isOn: $stationary)
                    .onChange(of: stationary) { _, _ in log = ReviewLog(); seek(cursor) }
            }
            Text("仅用于停车复盘，非实时预警。连续分析速度由设备性能决定。跳转后重新建立追踪。").font(.caption).foregroundStyle(.secondary)
        }.font(.subheadline).disabled(busy || failed)
    }

    private func seek(_ seconds: Double, play: Bool = false) {
        lastHint = nil
        start = min(seconds, max(0, length - 0.1))
        log.discontinuity(); frame = nil; playing = play; busy = true; request += 1
    }

    @MainActor private func run() async {
        busy = true
        defer { if !Task.isCancelled { busy = false; playing = false } }
        do {
            if let start {
                length = try await session.open(url, from: start)
                try Task.checkCancellation()
                self.start = nil; ended = false
            }
            let mount = Mount(height: height, horizon: horizon, fieldOfView: fov, calibrated: calibrated, laneWidth: drive.laneWidth, measureMotion: calibrated, inspectContinuity: inspectContinuity, detailedReview: detailedReview, showLightRows: showLights, reviewBottom: bottom)
            repeat {
                let next = try await session.next(mount: mount, stationary: stationary && calibrated)
                try Task.checkCancellation()
                guard let next else { ended = true; break }
                if let y = next.road.horizonHint { lastHint = y }
                if next.road.condition.blocksVision { lastHint = nil }
                frame = next; cursor = next.time
                log.record(next.observations, at: next.time)
                if playing { try await Task.sleep(for: .milliseconds(20)) }
            } while playing
        } catch { if !Task.isCancelled { failed = true } }
    }
}

private struct ReviewPicture: View {
    let frame: ReviewFrame
    let overlay: Bool
    let showLights: Bool
    let hint: Double?
    var body: some View {
        Image(decorative: frame.image, scale: 1).resizable().scaledToFit()
            .overlay {
                if overlay {
                    GeometryReader { geo in
                        let w = geo.size.width, h = geo.size.height
                        let bottom = frame.road.visibleBottom
                        Rectangle().fill(Color.yellow.opacity(0.7)).frame(width: w, height: 1)
                            .position(x: w / 2, y: bottom * h)
                        if showLights, let row = frame.road.lightRow {
                            Rectangle().stroke(Color.pink, style: StrokeStyle(lineWidth: 2, dash: [3, 3]))
                                .frame(width: row.width*w, height: row.height*h)
                                .position(x: row.midX*w, y: row.midY*h)
                        }
                        if let y = hint {
                            Path { line in
                                line.move(to: CGPoint(x: 0, y: y*h))
                                line.addLine(to: CGPoint(x: w, y: y*h))
                            }.stroke(Color.orange, style: StrokeStyle(lineWidth: 1, dash: [6, 5]))
                        }
                        if !frame.road.fragments.isEmpty {
                            Path { path in
                                for fragment in frame.road.fragments {
                                    path.move(to: CGPoint(x: fragment.start.x*w, y: fragment.start.y*h))
                                    path.addLine(to: CGPoint(x: fragment.end.x*w, y: fragment.end.y*h))
                                }
                            }.stroke(Color.mint, lineWidth: 3)
                        }
                        if !frame.road.markings.isEmpty {
                            Path { path in
                                for lane in frame.road.markings {
                                    let side = lane.slope < 0 ? 0 : 1
                                    if let trace = frame.road.traces.first(where: { $0.index == side }) {
                                        if let first = trace.points.first { path.move(to: CGPoint(x:first.x*w,y:first.y*h)) }
                                        for point in trace.points.dropFirst() { path.addLine(to: CGPoint(x:point.x*w,y:point.y*h)) }
                                        continue
                                    }
                                    let y = (frame.road.lanes?.vanishingY ?? ((0.5 - lane.intercept) / lane.slope)) + 0.06
                                    path.move(to: CGPoint(x: lane.x(y)*w, y: y*h))
                                    path.addLine(to: CGPoint(x: lane.x(bottom)*w, y: bottom*h))
                                }
                            }.stroke(frame.road.lanes == nil ? Color.orange : Color.cyan, lineWidth: 2)
                        }
                        ForEach(frame.road.continuityBoxes.indices, id: \.self) { index in
                            let box = frame.road.continuityBoxes[index]
                            Rectangle().stroke(Color.blue, style: StrokeStyle(lineWidth: 2, dash: [9, 4]))
                                .frame(width: box.width*w, height: box.height*h)
                                .position(x: box.midX*w, y: box.midY*h)
                        }
                        ForEach(frame.road.nightCandidates.indices, id: \.self) { index in
                            let box = frame.road.nightCandidates[index]
                            Rectangle().stroke(Color.yellow, style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                                .frame(width: box.width*w, height: box.height*h)
                                .position(x: box.midX*w, y: box.midY*h)
                        }
                        ForEach(frame.street.people.indices, id: \.self) { index in
                            let rect = frame.street.people[index]
                            RoundedRectangle(cornerRadius: 4).stroke(Color.purple, lineWidth: 2.5)
                                .frame(width: rect.width*w, height: rect.height*h)
                                .position(x: rect.midX*w, y: rect.midY*h)
                        }
                        ForEach(frame.cars) { car in
                            let box = car.rect
                            Rectangle().stroke((car.id == frame.lead || frame.entries[car.id] != nil) ? Color.orange : Color.white, lineWidth: 1.5)
                                .frame(width: box.width*w, height: box.height*h)
                                .position(x: box.midX*w, y: box.midY*h)
                            Text(frame.entries[car.id] ?? "#\(car.id)").font(.caption2.bold()).foregroundStyle(.white).padding(2).background(.black.opacity(0.7))
                                .position(x: box.midX*w, y: max(9, box.minY*h-9))
                        }
                    }.clipped()
                }
            }
    }
}
