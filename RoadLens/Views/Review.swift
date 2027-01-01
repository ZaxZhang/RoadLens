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
    @State private var coverage = ReviewCoverage()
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
    @State private var inspectPatches = false
    @State private var lastHint: Double?
    @State private var bottom = 0.94
    @State private var fov = 68.0
    @State private var log = ReviewLog()
    @State private var viewMode = 1
    @State private var eventReview: EventReview?
    @State private var segment = ReviewLoop()
    @GestureState private var comparing = false
    @State private var expanded = false
    @State private var details = false
    @State private var tuning = false

    var body: some View {
        GeometryReader { geo in
            let wide = geo.size.width > geo.size.height
            let layout = wide ? AnyLayout(HStackLayout(spacing: 12)) : AnyLayout(VStackLayout(spacing: 12))
            layout {
                ZStack {
                    Color.black
                    if let frame {
                        if comparing {
                            Image(decorative:frame.image,scale:1).resizable().scaledToFit()
                        } else if viewMode == 2, let space = frame.road.space {
                            RoadWorld(space: space, edge: frame.road.edge)
                        } else {
                            ReviewPicture(frame: frame, mode: viewMode, showLights: showLights, hint: lastHint)
                        }
                    }
                    if busy && !playing { ProgressView().tint(.white) }
                    if expanded && failed { Text("读取失败，请退出全屏并更换视频").foregroundStyle(.white) }
                }
                .frame(width: expanded ? geo.size.width : (wide ? geo.size.width * 0.61 : geo.size.width),
                       height: expanded || wide ? geo.size.height : min(geo.size.height * 0.4, geo.size.width * 9/16))
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).updating($comparing) { _, held, _ in
                    held = !busy && viewMode != 0 && frame != nil
                })
                .overlay(alignment:.topLeading) {
                    if comparing || segment.active {
                        Text(comparing ? "原画" : "A–B 循环").font(.caption.bold()).foregroundStyle(.white)
                            .padding(.horizontal,10).padding(.vertical,5).background(.black.opacity(0.65),in:Capsule()).padding(10)
                            .allowsHitTesting(false)
                    }
                }
                .overlay(alignment: .topTrailing) { expandButton }
                .overlay(alignment: .bottom) {
                    if expanded { expandedControls }
                }
                if !expanded {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 16) {
                            controls
                            if failed { Text("读取失败，请改用本机可播放的 MOV 或 MP4 文件。").foregroundStyle(Color.caution) }
                            if let frame {
                                summary(frame)
                                loopControls(frame)
                                DisclosureGroup("分析详情", isExpanded: $details) { readings(frame).padding(.top,8) }
                            }
                            if !log.marks.isEmpty { timeline }
                            DisclosureGroup("识别与标定", isExpanded: $tuning) { options }
                            Button("更换视频", action: close)
                        }.padding(.horizontal, 14).padding(.bottom)
                    }
                }
            }
        }
        .toolbar(expanded ? .hidden : .visible, for: .navigationBar)
        .onAppear { height = drive.settings.height; horizon = drive.settings.horizon }
        .task(id: request) { await run() }
        .onChange(of: phase) { _, value in
            if value != .active { playing = false; eventReview = nil }
        }
    }

    private var expandButton: some View {
        Button {
            expanded.toggle()
        } label: {
            Image(systemName: expanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                .font(.system(size:15,weight:.semibold)).foregroundStyle(.white)
                .frame(width:36,height:36).background(.black.opacity(0.5),in:Circle()).frame(width:48,height:48)
        }.accessibilityLabel(expanded ? "退出全屏" : "全屏查看")
    }

    private var transport: some View {
        HStack(spacing:12) {
            Button {
                if playing { playing = false; eventReview = nil }
                else if segment.atEnd(cursor), let first = segment.first { seek(first, play:true) }
                else if ended { seek(0, play: true) }
                else { playing = true; request += 1 }
            } label: {
                Image(systemName: playing ? "pause.fill" : ended ? "arrow.counterclockwise" : "play.fill")
                    .frame(width:44,height:44).foregroundStyle(.black)
                    .background(Color(red:0.34,green:0.92,blue:0.92),in:Circle())
            }.disabled((busy && !playing) || failed).accessibilityLabel(playing ? "暂停" : ended ? "重播" : "连续分析")
            Slider(value: $cursor, in: 0...max(length, 0.01), onEditingChanged: { editing in
                if !editing { seek(cursor) }
            }).disabled(busy || length <= 0).accessibilityLabel("定位视频时间").tint(.teal)
            Button {
                if segment.atEnd(cursor), let first = segment.first { seek(first) }
                else { request += 1 }
            } label: {
                Image(systemName:"forward.frame.fill").frame(width:44,height:44)
            }.disabled(busy || ended || failed).accessibilityLabel("下一帧")
        }.buttonStyle(.plain)
    }

    private var expandedControls: some View {
        VStack(spacing:4) {
            if let f = frame {
                if f.road.condition != .normal {
                    Text(f.road.condition.rawValue).foregroundStyle(.orange)
                } else if let first = f.observations.first { Text(first).foregroundStyle(.orange) }
            }
            if let eventReview { eventStatus(eventReview) }
            transport.frame(maxWidth:530)
        }.font(.subheadline.bold()).foregroundStyle(.white)
            .padding(.horizontal,18).padding(.bottom,8).padding(.top,12)
            .background(LinearGradient(colors:[.clear,.black.opacity(0.8)],startPoint:.top,endPoint:.bottom))
    }

    private var controls: some View {
        VStack(spacing:8) {
            Picker("道路视图", selection: $viewMode) {
                Text("原画").tag(0)
                Text("座舱").tag(1)
                Text("3D").tag(2)
                Text("复核").tag(3)
            }.pickerStyle(.segmented)
            if viewMode == 2 {
                Text(frame?.road.space != nil ? "3D 估算 · 仅显示部分识别目标" :
                    (calibrated ? "缺少可靠车道或目标数据，已显示座舱画面" : "请在识别与标定中核对参数并启用估距，当前显示座舱"))
                    .font(.caption).foregroundStyle(.secondary)
            }
            if let eventReview { eventStatus(eventReview) }
            transport
            HStack {
                Text(String(format: "%.3f s", cursor))
                Spacer()
                Text(String(format: "%.1f s", length))
            }.font(.caption.monospacedDigit()).foregroundStyle(.secondary)
        }
    }

    private func loopControls(_ current: ReviewFrame) -> some View {
        VStack(alignment:.leading,spacing:6) {
            HStack {
                Button {
                    segment.setStart(current.time)
                    eventReview = nil
                } label: {
                    Label(segment.first == nil ? "设起点" : "重设",systemImage:"a.circle")
                        .frame(minHeight:44)
                }.disabled(busy || failed || ended)
                Spacer()
                if segment.active {
                    Button("退出循环") { segment = ReviewLoop() }.frame(minHeight:44)
                } else if let first = segment.first {
                    Button {
                        if segment.setEnd(current.time) { seek(first,play:true) }
                    } label: {
                        Label("循环",systemImage:"b.circle").frame(minHeight:44)
                    }.disabled(busy || failed || current.time <= first)
                    Button { segment = ReviewLoop() } label: {
                        Image(systemName:"xmark.circle").frame(width:44,height:44)
                    }.accessibilityLabel("清除起点")
                }
            }.font(.subheadline.weight(.medium))
            if let first = segment.first {
                if let last = segment.last {
                    Text(String(format:"A %.3f  →  B %.3f s",first,last)).monospacedDigit()
                } else {
                    Text(String(format:"A %.3f s · 前进到终点，暂停后点 B 循环",first))
                }
            } else {
                Text("暂停后按住画面看原画，松开恢复。设 A、B 两点可循环分析。")
            }
        }.font(.caption)
    }

    private func summary(_ f: ReviewFrame) -> some View {
        VStack(alignment:.leading,spacing:10) {
            if f.road.condition.blocksVision || !f.road.hasModel {
                Label(f.road.hasModel ? f.road.condition.rawValue : "车辆模型不可用",systemImage:"eye.slash").foregroundStyle(Color.caution)
            } else {
                HStack(spacing:8) {
                    metric("车辆", String(f.cars.count))
                    metric("标线", f.road.lanes != nil ? "双侧" : f.road.markings.isEmpty ? "—" : "单侧")
                    metric("前车估距", f.road.distance.map { String(format:"约%.0fm",$0) } ?? "—")
                }
                if f.road.condition == .dim { Text("光线较暗 · 请核实识别结果").foregroundStyle(Color.caution) }
                if f.road.lamp != nil || f.road.arrow != nil {
                    Text([f.road.lamp?.rawValue, f.road.arrow?.rawValue].compactMap { $0 }.joined(separator:" · "))
                        .font(.subheadline.weight(.medium))
                }
                if !f.observations.isEmpty {
                    Text(f.observations.joined(separator:" · ")).foregroundStyle(Color.caution).bold()
                }
                if f.road.poseMismatch { Text("机位与标定不符，已暂停测量").foregroundStyle(Color.caution) }
                if f.road.reviewFallback { Text("增强模型不可用，已切回 Tiny").foregroundStyle(Color.caution) }
                if f.street.unavailable { Text("行人和标牌识别暂不可用").foregroundStyle(Color.caution) }
                Text("仅供停车复盘 · 横移不代表完成变道").font(.caption).foregroundStyle(.secondary)
            }
        }.font(.subheadline)
    }

    private func metric(_ title: String, _ value: String) -> some View {
        VStack(alignment:.leading,spacing:4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(value).font(.system(size:22,weight:.semibold,design:.rounded)).monospacedDigit()
                .lineLimit(1).minimumScaleFactor(0.6)
        }.frame(maxWidth:.infinity,alignment:.leading)
    }

    private func eventStatus(_ event: EventReview) -> some View {
        let found = event.reached(cursor) && frame != nil
        return VStack(alignment:.leading, spacing:5) {
            HStack {
                Image(systemName:found ? "bookmark.fill" : "scope")
                Text(event.mark.title).lineLimit(1)
                Spacer()
                Text(found ? "已定位" : "正在回看").font(.caption)
                Text(String(format:"%.2f s",event.mark.time)).monospacedDigit()
            }.font(.subheadline.weight(.medium))
            if !found {
                ProgressView(value:event.progress(cursor)).tint(.teal)
            } else if frame?.observations.contains(event.mark.title) != true {
                Text("原记录位置 · 本次未再次识别该事件").font(.caption).foregroundStyle(Color.caution)
            }
        }
    }

    private var timeline: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("事件回看 · \(log.marks.count)", systemImage: "bookmark.fill").font(.headline)
            Text("点事件会从前 2 秒开始重新分析，停在记录帧。保留最近 100 条，需人工核实。")
                .font(.caption).foregroundStyle(.secondary)
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack {
                    ForEach(log.marks) { mark in
                        Button {
                            viewMode = 1
                            let event = EventReview(mark: mark)
                            seek(event.start, play: true, event: event)
                        } label: {
                            VStack(alignment: .leading) {
                                Text(mark.title).font(.subheadline.bold())
                                Text(String(format: "%.2f s", mark.time)).font(.caption.monospacedDigit())
                            }.padding(10).background(Color.ocean.opacity(eventReview?.mark.id == mark.id ? 0.25 : 0.10), in: RoundedRectangle(cornerRadius: 12))
                        }.disabled(busy || failed)
                    }
                }
            }.frame(height: 66)
        }
    }

    private var coverageSummary: some View {
        VStack(alignment: .leading, spacing: 5) {
            LabeledContent("本段已分析", value: "\(coverage.total) 帧")
            ProgressView(value: Double(coverage.pairs), total: Double(max(1,coverage.total)))
                .accessibilityLabel("双侧拟合占比")
            Text("双侧拟合 \(coverage.pairs) 帧 · 低光 \(coverage.dim) 帧 · 估距 \(coverage.ranged) 帧")
            Text("视觉暂停 \(coverage.blocked) 帧 · 最长连续 \(coverage.longest) 帧")
            Text("各项可重叠。跳转或循环重置，帧数不代表准确率。").foregroundStyle(.secondary)
            ShareLink(item: coverage.report) { Label("分享本段统计", systemImage: "square.and.arrow.up") }
            Text("仅分享统计及视频内时间，不含位置和原片。").foregroundStyle(.secondary)
        }.font(.caption)
    }

    private func readings(_ f: ReviewFrame) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            LabeledContent("标线依据", value: PaintEvidence(f.road).rawValue)
            if coverage.total > 0 { coverageSummary }
            Text("信号灯  \(f.road.lamp?.rawValue ?? "–")   ·   地面箭头  \(f.road.arrow?.rawValue ?? "–")")
            if viewMode == 3 && !f.road.fragments.isEmpty {
                Text("薄荷绿短线为当前帧的局部标线候选，不用于测距或预警。").font(.caption)
            }
            if viewMode == 3 && !f.road.continuityBoxes.isEmpty {
                Text("蓝色虚框为大车低分候选，仅供复核，不计入车辆数或测距。").font(.caption)
            }
            if viewMode == 3 && !f.road.nightCandidates.isEmpty {
                Text("黄色虚框为提亮后发现的疑似车辆，不参与估距或碰撞时间计算。").foregroundStyle(Color.yellow)
            }
            Text("复核模式的紫框为疑似行人。横移不代表完成变道。切入方向和标牌数字仅供复核，不能判断道路适用限速。").font(.caption).foregroundStyle(.secondary)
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
                    .onChange(of: inspectContinuity) { _, enabled in if enabled { viewMode = 3 }; seek(cursor) }
                Text("复核模式下，只在近期连续识别到大车、当前帧仍有相符候选时显示蓝色虚框。").font(.caption)
            }
            Toggle("局部标线模型（实验）", isOn: $inspectPatches)
                .onChange(of: inspectPatches) { _, enabled in if enabled { viewMode = 3 }; seek(cursor) }
            if inspectPatches {
                Text("复核模式的紫色虚线为模型候选，仅在双侧基础车道可用时尝试。仅供对照，不参与估距、预警或双侧拟合统计。").font(.caption)
            }
            Toggle("标出侧方成排亮点", isOn: $showLights)
                .onChange(of: showLights) { _, enabled in if enabled { viewMode = 3 }; seek(cursor) }
            if showLights {
                Text("复核模式用粉色虚框标注亮点，可能来自车灯、护栏或反光，不计入车辆数。").font(.caption)
            }
            Text("视频标定").font(.headline)
            Text("请核对原片参数，未知时保持关闭。初始高度和地平线来自当前车款，水平视场角为示例。修改仅用于本次回放。").font(.caption)
            if !calibrated {
                Stepper(String(format: "道路下沿 %.0f%%", bottom * 100), value: $bottom, in: 0.60...0.94, step: 0.01)
                    .onChange(of: bottom) { _, _ in viewMode = 3; log = ReviewLog(); seek(cursor) }
                Text("复核模式下，将黄线调到引擎盖上沿。下方不参与标线和测速采样。").font(.caption)
                if let frame, abs(Double(frame.image.width) / Double(frame.image.height) - 16.0/9) < 0.025,
                   frame.road.condition == .normal, let fit = frame.road.suggestion {
                    Button(String(format: "采用建议 %.2f m · 地平线 %.1f%%", fit.height, fit.horizon * 100)) {
                        height = fit.height
                        horizon = fit.horizon
                        seek(cursor)
                    }
                }
                if let y = lastHint {
                    Button(String(format: "采用当前多帧地平线 %.1f%%", y * 100)) {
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

    private func seek(_ seconds: Double, play: Bool = false, event: EventReview? = nil) {
        if event != nil { segment = ReviewLoop() }
        else { segment.seek(seconds) }
        eventReview = event
        lastHint = nil
        start = segment.active ? seconds : min(seconds, max(0, length - 0.1))
        cursor = start ?? 0
        coverage = ReviewCoverage()
        log.discontinuity(); frame = nil; playing = play; busy = true; request += 1
    }

    @MainActor private func run() async {
        if let eventReview, eventReview.reached(cursor), frame != nil { self.eventReview = nil }
        busy = true
        defer { if !Task.isCancelled { busy = false; playing = false } }
        #if DEBUG && targetEnvironment(simulator)
        if UserDefaults.standard.bool(forKey:"PreviewRecognition") {
            let scene = DemoScene(clean:true).environmentObject(drive).frame(width:960,height:540)
            guard let image = ImageRenderer(content:scene).cgImage else { failed = true; return }
            let boxes = [CGRect(x:0.41,y:0.582,width:0.18,height:0.166),
                         CGRect(x:0.13,y:0.463,width:0.08,height:0.074),
                         CGRect(x:0.79,y:0.463,width:0.08,height:0.074)]
            let lanes = Lanes(left:Boundary(slope:-0.567,intercept:0.689),right:Boundary(slope:0.567,intercept:0.311))
            let road = RoadState(lanes:lanes,vehicle:boxes[0],distance:32,markings:[lanes.left,lanes.right],boxes:boxes)
            let cars = boxes.enumerated().map { TrackedCar(id:$0.offset,rect:$0.element) }
            frame = ReviewFrame(image:image,time:15,road:road,cars:cars,lead:0,approach:nil,
                                measured:true,street:StreetReading(),entries:[:])
            cursor = 15; length = 42
            return
        }
        #endif
        do {
            if let start {
                length = try await session.open(url, from: start)
                try Task.checkCancellation()
                self.start = nil; ended = false
            }
            let mount = Mount(height: height, horizon: horizon, fieldOfView: fov, calibrated: calibrated, laneWidth: drive.laneWidth, measureMotion: calibrated, inspectContinuity: inspectContinuity, detailedReview: detailedReview, showLightRows: showLights, inspectPatches: inspectPatches, reviewBottom: bottom)
            repeat {
                if start == nil, frame != nil, segment.atEnd(cursor), let first = segment.first {
                    length = try await session.open(url, from: first)
                    try Task.checkCancellation()
                    lastHint = nil
                    coverage = ReviewCoverage()
                    log.discontinuity()
                }
                let next = try await session.next(mount: mount, stationary: stationary && calibrated)
                try Task.checkCancellation()
                guard let next else { ended = true; eventReview = nil; segment = ReviewLoop(); break }
                lastHint = next.road.condition == .normal ? next.road.horizonHint : nil
                frame = next; cursor = next.time
                coverage.observe(next.road, time: next.time, measured: next.measured)
                if let event = eventReview {
                    if event.reached(next.time) { playing = false; break }
                } else if !segment.active {
                    log.record(next.observations, at: next.time)
                }
                if playing { try await Task.sleep(for: .milliseconds(20)) }
            } while playing
        } catch { if !Task.isCancelled { segment = ReviewLoop(); eventReview = nil; failed = true } }
    }
}

private struct ReviewPicture: View {
    let frame: ReviewFrame
    let mode: Int
    let showLights: Bool
    let hint: Double?
    var body: some View {
        Image(decorative: frame.image, scale: 1).resizable().scaledToFit()
            .overlay {
                if mode == 1 || mode == 2 {
                    CockpitOverlay(road: frame.road, people: frame.street.people,
                                   movements: frame.cars.compactMap { car in
                                       frame.entries[car.id].map { (car.rect, $0) }
                                   })
                } else if mode == 3 {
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
                        if !frame.road.patchCurves.isEmpty {
                            Path { path in
                                for curve in frame.road.patchCurves {
                                    guard let first = curve.points.first else { continue }
                                    path.move(to:CGPoint(x:first.x*w,y:first.y*h))
                                    for p in curve.points.dropFirst() { path.addLine(to:CGPoint(x:p.x*w,y:p.y*h)) }
                                }
                            }.stroke(Color.purple, style:StrokeStyle(lineWidth:4,dash:[7,5]))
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

#if DEBUG && targetEnvironment(simulator)
struct RecognitionPreview: View {
    var body: some View {
        NavigationStack {
            ReviewPlayer(url:URL(fileURLWithPath:"/preview.mov"),close:{})
                .navigationTitle("离线视频分析 · 模拟数据").navigationBarTitleDisplayMode(.inline)
        }
    }
}
#endif
