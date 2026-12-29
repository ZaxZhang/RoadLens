import SwiftUI
import MapKit

struct StartScreen: View {
    @EnvironmentObject var drive: Drive
    @AppStorage("preferAmap") private var preferAmap = false
    private var today: [Trip] { drive.trips.filter { Calendar.current.isDateInToday($0.start) } }

    var body: some View {
        GeometryReader { geo in
            let tall = geo.size.width < geo.size.height
            let gap: CGFloat = geo.size.height < 700 ? 12 : 19
            if tall {
                VStack(spacing: gap) {
                    HStack {
                        brand
                        Spacer()
                        clock(size: 24)
                    }
                    panorama
                    summary
                    dock(vertical: false)
                    launch
                }.padding(.horizontal, 17).padding(.vertical, 14)
            } else {
                HStack(spacing: 13) {
                    dock(vertical: true).frame(width: 78)
                    panorama
                    VStack(alignment: .leading, spacing: 10) {
                        brand
                        Spacer(minLength: 0)
                        clock(size: 44)
                        Text(Date.now, format: .dateTime.month().day().weekday(.wide))
                            .font(.system(size: 14)).foregroundStyle(Color.mist)
                        Spacer(minLength: 0)
                        summary
                        launch
                    }.frame(width: min(248, max(189, geo.size.width * 0.288)))
                }.padding(.horizontal, 10).padding(.vertical, 12)
            }
        }
        .background(LinearGradient(colors: [Color(red: 0.063, green: 0.13, blue: 0.19), .ink, .ink],
                                   startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea())
        .foregroundStyle(.white).buttonStyle(.plain).disabled(drive.saving)
    }

    private var brand: some View {
        HStack(spacing: 9) {
            Image("Mark").resizable().frame(width: 30, height: 30)
            Text("路眸").font(.system(size: 19, weight: .bold))
            Text("ROADLENS").tracking(1.2).font(.system(size: 9, weight: .heavy)).foregroundStyle(Color.mist)
        }
    }

    private func clock(size: CGFloat) -> some View {
        TimelineView(.everyMinute) { timeline in
            Text(timeline.date, format: .dateTime.hour(.twoDigits(amPM: .omitted)).minute())
                .font(.system(size: size, weight: .medium, design: .rounded)).monospacedDigit()
        }
    }

    private var panorama: some View {
        GeometryReader { geo in
            ZStack {
                if let plan = drive.route, !preferAmap {
                    Map(interactionModes: []) {
                        MapPolyline(plan.route.polyline).stroke(Color.aqua, lineWidth: 5)
                        Marker(plan.name, coordinate: plan.destination.placemark.coordinate).tint(.orange)
                    }.id(ObjectIdentifier(plan.route))
                } else {
                    Image("NightRoad").resizable().scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                }
                LinearGradient(colors: [.ink.opacity(0.72), .clear, .clear, .ink.opacity(0.94)],
                               startPoint: .top, endPoint: .bottom).allowsHitTesting(false)
                VStack(spacing: 0) {
                    HStack {
                        Label(drive.recordingPolicy.description, systemImage: drive.allowRecording ? "video.fill" : "video.slash")
                            .font(.system(size: 13, weight: .medium))
                        Spacer()
                        Button { drive.demo() } label: {
                            Label("体验演示", systemImage: "play.fill").font(.system(size: 13, weight: .semibold))
                                .padding(.horizontal, 13).frame(height: 36)
                                .background(.ultraThinMaterial, in: Capsule()).frame(height: 44)
                        }
                    }
                    Spacer(minLength: 0)
                    if let plan = drive.route, !preferAmap {
                        Button { drive.sheet = .routes } label: {
                            HStack {
                                VStack(alignment: .leading, spacing: 5) {
                                    Text(plan.name).font(.headline)
                                    Text(String(format: "%.1f km · 预计 %d 分钟", plan.route.distance / 1000, max(1, Int(ceil(plan.route.expectedTravelTime / 60)))))
                                        .font(.subheadline).foregroundStyle(Color.aqua)
                                }
                                Spacer()
                                Image(systemName: "chevron.right")
                            }.padding(14).background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 17))
                        }
                    } else {
                        Text("仅供辅助提醒 · 请始终自主驾驶")
                            .font(.system(size: 12, weight: .medium)).shadow(radius: 3)
                    }
                }.padding(.top, 9).padding(.horizontal, 14).padding(.bottom, 15).lineLimit(1).minimumScaleFactor(0.8)
            }.frame(width: geo.size.width, height: geo.size.height)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(.white.opacity(0.1)))
    }

    private var summary: some View {
        let trips = today
        let km = trips.reduce(0.0) { $0 + $1.meters } / 1000
        let empty = !trips.isEmpty && !trips.contains { $0.sampledSeconds > 0 }
        return Button { drive.sheet = .history } label: {
            VStack(alignment: .leading, spacing: 9) {
                HStack {
                    Text("今日行程")
                    Spacer()
                    Text("历史").foregroundStyle(Color.mist)
                    Image(systemName: "chevron.right").font(.caption2).foregroundStyle(Color.mist)
                }.font(.system(size: 13, weight: .semibold))
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(empty ? "–" : String(format: "%.1f", km)).font(.system(size: 26, weight: .semibold, design: .rounded))
                    Text("km").font(.system(size: 14)).foregroundStyle(Color.aqua)
                    Spacer(minLength: 3)
                    Text(Trip.clock(trips.reduce(0) { $0 + $1.seconds })).font(.system(size: 14, design: .rounded))
                        .foregroundStyle(Color.mist)
                }.monospacedDigit()
            }.lineLimit(1).minimumScaleFactor(0.7).padding(15).panel()
        }.fixedSize(horizontal: false, vertical: true)
    }

    private func dock(vertical: Bool) -> some View {
        let layout = vertical ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            shortcut("location.north.fill", preferAmap ? "高德地图" : "导航", .blue) { drive.sheet = .routes }
            shortcut("music.note", "网易云", Color(red: 0.95, green: 0.23, blue: 0.32)) { drive.sheet = .music }
            shortcut("play.rectangle.fill", "录像库", Color(red: 0.03, green: 0.62, blue: 0.55)) { drive.reload(); drive.sheet = .library }
            shortcut("gearshape.fill", "设置", Color(red: 0.35, green: 0.43, blue: 0.55)) { drive.sheet = .settings }
        }.padding(.vertical, 8).frame(height: vertical ? nil : 91).panel()
    }

    private func shortcut(_ icon: String, _ name: String, _ color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 5) {
                Image(systemName: icon).font(.system(size: 21, weight: .semibold))
                    .frame(width: 43, height: 43)
                    .background(color.gradient, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                Text(name).font(.system(size: 12, weight: .medium)).lineLimit(1)
            }.frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        }
    }

    private var launch: some View {
        Button { drive.align() } label: {
            HStack(spacing: 10) {
                Image(systemName: "location.north.fill")
                Text(drive.saving ? "正在保存录像" : "开始监测")
                Spacer()
                Image(systemName: "arrow.right").font(.system(size: 18, weight: .semibold))
            }.padding(.horizontal, 21)
        }.buttonStyle(PrimaryStyle())
    }
}

extension View {
    func panel() -> some View {
        self.background(LinearGradient(colors: [Color.slate, Color.slate.opacity(0.58)], startPoint: .topLeading, endPoint: .bottomTrailing), in: RoundedRectangle(cornerRadius: 21, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 21, style: .continuous).strokeBorder(.white.opacity(0.08)))
    }
}
