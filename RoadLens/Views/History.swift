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
        .alert("删除 \(pending.count) 次行程？", isPresented: Binding(get: { !pending.isEmpty }, set: { if !$0 { pending = [] } })) {
            Button("删除", role: .destructive) { drive.removeTrips(pending) }
            Button("取消", role: .cancel) { }
        } message: { Text("这些统计数据将无法恢复，录像库不受影响。") }
    }
}

struct TripDetails: View {
    @EnvironmentObject var drive: Drive
    let trip: Trip

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 9) {
                    Label(trip.start.formatted(date: .long, time: .shortened), systemImage: "calendar")
                        .font(.subheadline).foregroundStyle(Color.mist)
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
                if !drive.trips.contains(where: { $0.id == trip.id }) {
                    Text("未存入历史，仅本次显示。").font(.footnote).foregroundStyle(Color.caution)
                }
                Text("仅用连续有效的 GPS 车速估算里程和均速。定位中断会导致里程偏低，数据不足时显示横线。提醒次数已合并短时间内的重复提示。")
                    .font(.footnote).foregroundStyle(Color.mist)
            }.padding(.horizontal, 17).padding(.vertical, 12)
        }.background(Color.ink).navigationTitle("行程报告")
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
