import SwiftUI
import CoreTransferable
import UniformTypeIdentifiers

private struct HistoryExport: Transferable {
    let trips: [Trip]
    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .commaSeparatedText) { (file: HistoryExport) in
            Data(Trip.csv(file.trips).utf8)
        }.suggestedFileName("RoadLens.csv")
    }
}

struct TripHistory: View {
    @EnvironmentObject var drive: Drive
    @State private var period = TripPeriod.all
    @State private var pending = Set<UUID>()

    var body: some View {
        Group {
            if drive.trips.isEmpty {
                ContentUnavailableView("暂无行程", systemImage: "clock.arrow.circlepath",
                    description: Text(drive.saveHistory ? "监测至少 5 秒后自动保存汇总。演示不计入历史。" : "历史保存已关闭，可在行车设置中开启。"))
            } else {
                let selected = period.filter(drive.trips)
                List {
                    Section {
                        Picker("统计范围", selection: $period) {
                            ForEach(TripPeriod.allCases, id: \.self) { item in
                                Text(item.rawValue).tag(item)
                            }
                        }.pickerStyle(.segmented)
                        if selected.isEmpty {
                            Text("这段时间没有已保存的行程").foregroundStyle(.secondary)
                        } else {
                            TripOverview(totals: TripTotals(selected))
                            ShareLink(item: HistoryExport(trips: selected), preview: SharePreview("RoadLens.csv")) {
                                Label("导出所选范围 CSV（\(selected.count) 次）", systemImage: "square.and.arrow.up")
                            }
                        }
                    } footer: {
                        Text("按行程开始日期统计。均速只计算有效 GPS 时段，覆盖率为有效测速时长占比。")
                    }
                    Section {
                        ForEach(selected) { trip in
                            NavigationLink {
                                TripDetails(trip: trip)
                            } label: {
                                HStack {
                                    VStack(alignment: .leading, spacing: 6) {
                                        Text(trip.start.formatted(date: .abbreviated, time: .shortened))
                                        Text(Trip.clock(trip.seconds) + "  ·  \(trip.reminders) 次提醒")
                                            .font(.caption).foregroundStyle(Color.mist)
                                    }
                                    Spacer()
                                    Text(trip.distance + " km").font(.headline.monospacedDigit()).foregroundStyle(Color.ocean)
                                }
                                .padding(.vertical, 4)
                            }.swipeActions {
                                Button("删除", role: .destructive) { pending = [trip.id] }
                            }
                        }
                    } header: { Text("已选 \(selected.count) 次监测") }
                    footer: { Text("最多保留 60 次汇总，未记录路线和坐标。删除行程不会删除录像。") }
                    Section {
                        if period == .all {
                            Button("清空历史", role: .destructive) { pending = Set(drive.trips.map(\.id)) }
                        }
                    }
                }
            }
        }
        .navigationTitle("行程历史")
        .toolbar {
            ToolbarItem(placement: .topBarLeading) {
                NavigationLink("示例报告") { TripDetails(trip: .example, sample: true) }
            }
        }
        .alert("删除 \(pending.count) 次行程？", isPresented: Binding(get: { !pending.isEmpty }, set: { if !$0 { pending = [] } })) {
            Button("删除", role: .destructive) { drive.removeTrips(pending) }
            Button("取消", role: .cancel) { }
        } message: { Text("这些统计数据将无法恢复，录像库不受影响。") }
    }
}

struct TripDetails: View {
    @EnvironmentObject var drive: Drive
    let trip: Trip
    var sample = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 9) {
                    if sample {
                        Label("模拟行程 · 不保存", systemImage: "play.circle.fill").foregroundStyle(Color.ocean)
                    } else {
                        Label(trip.start.formatted(date: .long, time: .shortened), systemImage: "calendar")
                        .font(.subheadline).foregroundStyle(Color.mist)
                    }
                    Text("估算里程").font(.subheadline)
                    HStack(alignment: .firstTextBaseline) {
                        Text(trip.distance).font(.system(size: 54, weight: .semibold, design: .rounded))
                        Text("km").font(.title3.bold()).foregroundStyle(Color.ocean)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(19).panel()
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 136), spacing: 10)], spacing: 10) {
                    stat("监测时长", Trip.clock(trip.seconds), "clock")
                    stat("有效测速时长", Trip.clock(Int(trip.sampledSeconds.rounded())), "location.fill")
                    stat("平均速度", speed(trip.average), "speedometer")
                    stat("最高速度", speed(trip.peak), "arrow.up.right")
                    stat("行车提醒", "\(trip.reminders) 次", "bell.fill")
                }
                if let vision = trip.vision {
                    VisionReport(vision: vision, seconds: trip.seconds)
                }
                if let events = trip.events {
                    EventReport(events: events, sample: sample, duration: trip.seconds)
                }
                if !sample && !drive.trips.contains(where: { $0.id == trip.id }) {
                    Text("未存入历史，仅本次显示。").font(.footnote).foregroundStyle(Color.caution)
                }
                Text("仅用连续有效的 GPS 车速估算里程和均速。定位中断会导致里程偏低，数据不足时显示横线。提醒次数已合并短时间内的重复提示。")
                    .font(.footnote).foregroundStyle(Color.mist)
            }.padding(.horizontal, 17).padding(.vertical, 12)
        }.background(Color.ink).navigationTitle(sample ? "示例报告" : "行程报告")
        .onAppear { if !sample && !drive.saving { drive.reload() } }
    }
    private func speed(_ value: Double?) -> String {
        (value.map { String(format: "%.1f", $0) } ?? "–") + " km/h"
    }
    private func stat(_ title: String, _ text: String, _ icon: String) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Label(title, systemImage: icon).font(.caption).foregroundStyle(Color.mist)
            Text(text).font(.system(size: 20, weight: .semibold, design: .rounded)).monospacedDigit()
        }.lineLimit(1).minimumScaleFactor(0.75).frame(maxWidth: .infinity, alignment: .leading).padding(15).panel()
    }
}

private struct TripOverview: View {
    let totals: TripTotals
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("估算总里程").font(.caption).foregroundStyle(.secondary)
            Text(totals.sampled > 0 ? String(format: "%.2f km", totals.meters / 1000) : "– km")
                .font(.system(size: 32, weight: .bold, design: .rounded)).foregroundStyle(Color.ocean)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 124), alignment: .leading)], alignment: .leading, spacing: 12) {
                value("监测时长", Trip.clock(totals.elapsed))
                value("提醒次数", String(totals.alerts))
                value("平均速度", speed(totals.average))
                value("最高速度", speed(totals.peak))
            }
            LabeledContent("GPS 覆盖率", value: totals.coverage.map { "\($0)%" } ?? "–").font(.caption)
            ProgressView(value: Double(totals.coverage ?? 0), total: 100).accessibilityHidden(true)
        }.monospacedDigit().padding(.vertical, 5)
    }
    private func value(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            Text(text).font(.subheadline.bold())
        }
    }
    private func speed(_ n: Double?) -> String {
        n.map { String(format: "%.1f km/h", $0) } ?? "–"
    }
}

private struct EventReport: View {
    @EnvironmentObject private var drive: Drive
    let events: [TripEvent]
    let sample: Bool
    let duration: Int
    @State private var filter = 0
    private var visible: [TripEvent] {
        switch filter {
        case 1: return events.filter { $0.level != nil }
        case 2: return events.filter(\.mechanical)
        default: return events
        }
    }
    private var timeline: some View {
        VStack(spacing: 4) {
            Canvas { context, size in
                let width = max(0, size.width - 4)
                for event in visible {
                    let fraction = min(1, max(0, event.seconds / Double(max(1, duration))))
                    let height = CGFloat(event.level?.rawValue ?? 1) * 9
                    let rect = CGRect(x: width * CGFloat(fraction), y: size.height - height, width: 4, height: height)
                    context.fill(Path(roundedRect: rect, cornerRadius: 2), with: .color(event.level?.tint ?? Color.mist))
                }
            }.frame(height: 30).background(Color.mist.opacity(0.08), in: RoundedRectangle(cornerRadius: 5))
            HStack {
                Text("00:00")
                Spacer()
                Text("共 " + String(visible.count) + " 条")
                Spacer()
                Text(Trip.clock(duration))
            }.font(.caption.monospacedDigit()).foregroundStyle(.secondary)
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("事件回看", systemImage: "clock.arrow.circlepath").font(.headline)
            if events.isEmpty {
                Text("本次未记录事件").foregroundStyle(.secondary)
            } else {
                HStack {
                    counter(TripEvent.brake)
                    Spacer()
                    counter(TripEvent.impact)
                    Spacer()
                    counter(TripEvent.manual)
                }
                Picker("事件筛选", selection: $filter) {
                    Text("全部事件").tag(0)
                    Text("风险提醒").tag(1)
                    Text("急刹与冲击").tag(2)
                }.pickerStyle(.segmented)
                if visible.isEmpty {
                    Text("没有符合条件的事件").foregroundStyle(.secondary)
                } else { timeline }
                ForEach(visible) { event in
                    Divider()
                    if let clip = event.clip(in: drive.clips), let offset = event.offset {
                        NavigationLink {
                            Playback(startSeconds: max(0, offset - 5), clip: clip)
                        } label: {
                            row(event, clip.pinned ? "已保护 · 回放" : "回放", available: true)
                        }.buttonStyle(.plain)
                    } else {
                        row(event, status(event), available: false)
                    }
                }
                Text("仅显示最近 80 条。时间从监测开始计算。事件可能误判，不代表已发生碰撞。")
                    .font(.footnote).foregroundStyle(Color.mist)
            }
        }.padding(16).panel()
    }

    private func status(_ event: TripEvent) -> String {
        if sample { return "示例" }
        if event.clipID == nil { return "未录像" }
        return drive.saving ? "保存中" : "片段不可用"
    }
    private func counter(_ title: String) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.caption).foregroundStyle(Color.mist)
            Text(String(events.filter { $0.title == title }.count)).font(.title2.bold())
        }
    }
    private func row(_ event: TripEvent, _ status: String, available: Bool) -> some View {
        HStack {
            VStack(alignment: .leading, spacing: 5) {
                if let level = event.level {
                    HStack(spacing: 5) {
                        Circle().fill(level.tint).frame(width: 8, height: 8)
                        Text(level.label).bold()
                        if let gap = event.headway { Text(String(format: "时距 %.1fs", gap)) }
                        if let ttc = event.ttc { Text(String(format: "TTC ≈%.1fs", ttc)) }
                    }.font(.caption.monospacedDigit())
                }
                Text(event.title).font(.subheadline.bold()).foregroundStyle(event.mechanical ? Color.caution : .primary)
                Text(Trip.clock(Int(event.seconds)) + (event.speed.map { String(format: " · %.0f km/h", $0) } ?? ""))
                    .font(.caption.monospacedDigit()).foregroundStyle(Color.mist)
            }
            Spacer()
            Text(status).font(.caption.bold()).foregroundStyle(available ? Color.ocean : Color.mist)
            if available { Image(systemName: "play.circle.fill").foregroundStyle(Color.ocean) }
        }.frame(minHeight: 46).contentShape(Rectangle())
    }
}

private struct VisionReport: View {
    let vision: VisionDurations
    let seconds: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("视觉分析时长", systemImage: "eye").font(.headline)
            duration("可用画面", vision.available, .ocean)
            duration("双侧标线", vision.lanes, .mint)
            duration("前车估距", vision.range, .orange)
            Text("按整段行程计时。暗光和超时不计入可用画面。无前车时也不会产生估距，时长不能代表准确率。")
                .font(.caption).foregroundStyle(.secondary)
        }.padding(16).panel()
    }

    private func duration(_ label: String, _ value: Double, _ color: Color) -> some View {
        VStack(spacing: 4) {
            HStack {
                Text(label)
                Spacer()
                Text(Trip.clock(min(seconds, Int(value)))).monospacedDigit()
            }.font(.subheadline)
            ProgressView(value: min(1, value / Double(max(1, seconds)))).tint(color)
        }
    }
}
