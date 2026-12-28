import SwiftUI
import MapKit

struct Routes: View {
    @EnvironmentObject var drive: Drive
    @StateObject private var planner = Planner()
    @State private var query = ""
    @State private var choice = 0
    var body: some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    TextField("输入目的地", text: $query)
                        .textFieldStyle(.roundedBorder)
                        .submitLabel(.search)
                        .onSubmit { search() }
                    Button("搜索") { search() }
                }
                if drive.denied {
                    Button("请在系统设置中允许定位") {
                        UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!)
                    }
                } else if drive.location == nil { Text("等待 GPS 定位…").font(.caption) }
                if planner.busy { ProgressView() }
                if !planner.message.isEmpty {
                    Text(planner.message).foregroundStyle(Color.caution).font(.caption)
                }
                if planner.options.isEmpty {
                    ScrollView {
                        VStack(alignment: .leading, spacing: 11) {
                            if let plan = drive.route {
                                Text("当前目的地 · " + plan.name).font(.headline)
                                Button("清除路线", role: .destructive) { drive.route = nil }
                                Divider()
                            }
                            ForEach(planner.results.indices, id: \.self) { index in
                                let item = planner.results[index]
                                Button {
                                    choice = 0
                                    planner.calculate(to: item, from: drive.location)
                                } label: {
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(item.name ?? "地图地点").font(.system(size: 15, weight: .bold))
                                        Text(item.placemark.title ?? "").font(.caption).foregroundStyle(Color.mist)
                                    }.frame(maxWidth: .infinity, alignment: .leading)
                                }.multilineTextAlignment(.leading)
                                Divider()
                            }
                        }
                    }
                } else {
                    ScrollView {
                        ForEach(planner.options.indices, id: \.self) { i in
                            let route = planner.options[i]
                            Button { choice = i } label: {
                                HStack {
                                    Image(systemName: choice == i ? "checkmark.circle.fill" : "circle")
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text((i == 0 ? "预计最快 · " : "") + "\(max(1, Int(ceil(route.expectedTravelTime / 60)))) 分钟")
                                        Text(route.name + String(format: "  %.1f km", route.distance / 1000))
                                            .font(.caption).foregroundStyle(Color.mist)
                                    }
                                    Spacer()
                                }.padding(.vertical, 6)
                            }
                        }
                    }
                    Button("使用所选路线") {
                        guard let item = planner.selected, planner.options.indices.contains(choice) else { return }
                        drive.route = PlannedTrip(destination: item, route: planner.options[choice])
                        drive.sheet = nil
                    }.buttonStyle(PrimaryStyle())
                }
            }
            .frame(minWidth: 225, maxWidth: 340)
            VStack(spacing: 6) {
                if let route = displayedRoute {
                    Map {
                        MapPolyline(route.polyline).stroke(Color.aqua, lineWidth: 5)
                    }.id(ObjectIdentifier(route))
                } else {
                    Map(initialPosition: .userLocation(fallback: .automatic)) { UserAnnotation() }
                }
                Text("按预计时间排序 · 不评估安全性 · 行程中只显示剩余距离")
                    .font(.caption2).foregroundStyle(Color.mist)
            }
        }
        .padding(.horizontal).padding(.bottom, 8)
        .navigationTitle("路线规划")
        .onAppear { drive.requestLocation() }
        .onDisappear { if drive.mode == .parked { drive.stopLocation() } }
    }
    var displayedRoute: MKRoute? {
        planner.options.indices.contains(choice) ? planner.options[choice] : drive.route?.route
    }
    func search() { choice = 0; planner.search(query, near: drive.location) }
}
