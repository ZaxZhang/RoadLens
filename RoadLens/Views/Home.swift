import SwiftUI
import MapKit

struct StartScreen: View {
    @EnvironmentObject var drive: Drive
    @Environment(\.colorScheme) private var scheme
    @AppStorage("appearance") private var appearance = 0
    @AppStorage("preferAmap") private var preferAmap = false

    @AppStorage("mapExpanded") private var expanded = false
    @AppStorage("musicLink") private var musicLink = ""
    @AppStorage("musicName") private var musicName = ""
    @State private var failedLink = false

    var body: some View {
        GeometryReader { geo in
            let portrait = geo.size.height > geo.size.width
            let compact = geo.size.height < 710
            if portrait {
                VStack(spacing: compact ? 10 : 15) {
                    HStack {
                        Label("路眸", systemImage: "road.lanes").font(.title2.bold())
                        Spacer()
                        clock
                        more
                    }
                    HomeMap(expanded: $expanded)
                    if !expanded { HStack(spacing: 10) {
                        tripCard
                        musicCard(compact: geo.size.width < 400)
                    }.frame(height: compact ? 89 : 102) }
                    launch(compact: false).frame(height: compact ? 68 : 76)
                    dock(vertical: false).frame(height: 78)
                }.padding(.horizontal, 14).padding(.vertical, 8)
            } else {
                let sidebar = min(254, max(196, geo.size.width * 0.29))
                HStack(spacing: 12) {
                    dock(vertical: true).frame(width: 73)
                    HomeMap(expanded: $expanded)
                    if expanded {
                        VStack(spacing: 10) {
                            more
                            Spacer()
                            Button { drive.sheet = .music } label: {
                                Image(systemName: "music.note").frame(width: 48, height: 48).background(Color.slate, in: Circle())
                            }.accessibilityLabel("音乐与歌单")
                            Button { drive.align() } label: {
                                Image(systemName: "road.lanes").font(.title2.bold()).foregroundStyle(.white)
                                    .frame(width: 50, height: 64).background(Color.actionBlue, in: Capsule())
                            }.accessibilityLabel("开始监测")
                        }
                    } else { VStack(spacing: 10) {
                        HStack { clock; Spacer(); more }
                        tripCard
                        musicCard(compact: false)
                        launch(compact: sidebar < 220)
                    }.frame(width: sidebar) }
                }.padding(10)
            }
        }
        .foregroundStyle(.primary)
        .buttonStyle(.plain)
        .background(LinearGradient(colors: [Color.canvasTop, Color.ink], startPoint: .topLeading, endPoint: .bottomTrailing).ignoresSafeArea())
        .disabled(drive.saving)
        .alert("无法打开歌单", isPresented: $failedLink) {
            Button("管理快捷方式") { drive.sheet = .music }
            Button("取消", role: .cancel) {}
        }
    }

    private var clock: some View {
        TimelineView(.everyMinute) { tick in
            Text(Trip.timeOfDay(tick.date))
                .font(.system(size: 26, weight: .semibold, design: .rounded)).monospacedDigit()
        }
    }

    private var more: some View {
        Menu {
            Button { drive.sheet = .history } label: { Label("今日行程", systemImage: "flag.checkered") }
            Button { drive.sheet = .music } label: { Label("音乐与歌单", systemImage: "music.note.list") }
            Button { drive.demo() } label: { Label("体验演示", systemImage: "play.circle") }
            Button { drive.reload(); drive.sheet = .review } label: { Label("离线视频分析", systemImage: "film") }
            Picker("识别性能", selection: $drive.analysisMode) {
                ForEach(AnalysisMode.allCases, id: \.self) { mode in Text(mode.title).tag(mode) }
            }
            Picker("外观", selection: $appearance) {
                Label("跟随系统", systemImage: "circle.lefthalf.filled").tag(0)
                Label("日间模式", systemImage: "sun.max.fill").tag(1)
                Label("夜间模式", systemImage: "moon.fill").tag(2)
            }
            Button { drive.sheet = .settings } label: { Label("行车设置", systemImage: "gearshape") }
        } label: {
            Image(systemName: "ellipsis").font(.system(size: 17, weight: .bold))
                .frame(width: 42, height: 34).background(Color.slate, in: Capsule()).frame(minHeight: 44)
        }.accessibilityLabel("更多选项")
    }

    private var tripCard: some View {
        let trips = drive.trips.filter { Calendar.current.isDateInToday($0.start) }
        let km = trips.reduce(0.0) { $0 + $1.meters } / 1000
        let empty = !trips.isEmpty && !trips.contains { $0.sampledSeconds > 0 }
        return Button { drive.sheet = .history } label: {
            VStack(alignment: .leading, spacing: 7) {
                HStack {
                    Label("今日行程", systemImage: "flag.checkered").font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Image(systemName: "chevron.right").font(.caption.bold())
                }.foregroundStyle(Color.mist)
                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text(empty ? "–" : String(format: "%.1f", km)).font(.system(size: 28, weight: .semibold, design: .rounded))
                    Text("km").font(.system(size: 14, weight: .medium))
                    Spacer(minLength: 1)
                    Text(Trip.clock(trips.reduce(0) { $0 + $1.seconds })).font(.system(size: 12, design: .rounded)).foregroundStyle(Color.mist)
                }.monospacedDigit()
            }.lineLimit(1).minimumScaleFactor(0.7).padding(.horizontal, 14)
                .frame(maxWidth: .infinity, maxHeight: .infinity).panel()
        }
    }

    private func musicCard(compact: Bool) -> some View {
        let link = Companions.musicLink(musicLink)
        let title = musicName.isEmpty ? "我的歌单" : musicName
        return HStack(spacing: 0) {
            Button {
                guard drive.mode == .parked else { return }
                guard let link else { drive.sheet = .music; return }
                UIApplication.shared.open(link, options: [:]) { ok in failedLink = !ok }
            } label: {
                HStack(spacing: compact ? 6 : 10) {
                    Image(systemName: link == nil ? "music.note" : "arrow.up.right")
                        .font(.system(size: 18, weight: .bold)).foregroundStyle(.white)
                        .frame(width: compact ? 34 : 40, height: compact ? 34 : 40)
                        .background(LinearGradient(colors: [.pink, .red], startPoint: .topLeading, endPoint: .bottomTrailing), in: Circle())
                    VStack(alignment: .leading, spacing: 4) {
                        Text(link == nil ? "网易云音乐" : title).font(.system(size: 15, weight: .semibold))
                        Text(link == nil ? "添加常用歌单" : "打开歌单").font(.system(size: 12)).foregroundStyle(Color.mist)
                    }
                    Spacer(minLength: 0)
                }.lineLimit(1).minimumScaleFactor(0.75).padding(.leading, compact ? 9 : 12)
                    .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
            }
            if link != nil {
                Button { drive.sheet = .music } label: {
                    Image(systemName: "music.note.list").font(.body.weight(.medium))
                        .frame(width: 44, height: 48).contentShape(Rectangle())
                }.accessibilityLabel("管理音乐快捷方式")
            }
        }.panel()
    }

    private func launch(compact: Bool) -> some View {
        Button { drive.align() } label: {
            HStack(spacing: 10) {
                Image(systemName: "road.lanes").font(.system(size: 27, weight: .medium))
                VStack(alignment: .leading, spacing: 3) {
                    Text(drive.saving ? "正在保存" : "开始监测").font(.system(size: 18, weight: .bold))
                    Text(drive.recordingPolicy.description + " · 停车校准").font(.system(size: 12)).opacity(0.93)
                }
                Spacer(minLength: 0)
                if !compact { Image(systemName: "arrow.right.circle.fill").font(.system(size: 24)) }
            }.lineLimit(1).minimumScaleFactor(0.7)
                .padding(.horizontal, 15).frame(maxWidth: .infinity, maxHeight: .infinity)
                .foregroundStyle(.white)
                .background(LinearGradient(colors: [Color(red: 0.12, green: 0.48, blue: 1), Color(red: 0.21, green: 0.25, blue: 0.87)],
                                           startPoint: .topLeading, endPoint: .bottomTrailing),
                            in: RoundedRectangle(cornerRadius: 22, style: .continuous))
        }
    }

    private func dock(vertical: Bool) -> some View {
        let layout = vertical ? AnyLayout(VStackLayout(spacing: 0)) : AnyLayout(HStackLayout(spacing: 0))
        return layout {
            app("location.north.fill", preferAmap ? "高德" : "导航", .blue, .indigo) { drive.sheet = .routes }
            app("play.rectangle.fill", "录像", .orange, .red) { drive.reload(); drive.sheet = .library }
            app(scheme == .dark ? "moon.stars.fill" : "sun.max.fill", "外观", .purple, .indigo) {
                appearance = scheme == .dark ? 1 : 2
            }
            app("gearshape.fill", "设置", .gray, Color(red: 0.25, green: 0.29, blue: 0.36)) { drive.sheet = .settings }
        }.padding(vertical ? .vertical : .horizontal, 6).panel()
    }

    private func app(_ icon: String, _ title: String, _ start: Color, _ end: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 4) {
                Image(systemName: icon).font(.system(size: 22, weight: .semibold))
                    .frame(width: 44, height: 44).foregroundStyle(.white)
                    .background(LinearGradient(colors: [start, end], startPoint: .top, endPoint: .bottomTrailing),
                                in: RoundedRectangle(cornerRadius: 13, style: .continuous))
                Text(title).font(.system(size: 12, weight: .medium))
            }.frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        }
    }
}

private struct HomeMap: View {
    @Binding var expanded: Bool
    @EnvironmentObject var drive: Drive
    @Environment(\.scenePhase) private var phase
    @AppStorage("preferAmap") private var preferAmap = false
    @State private var position = MapCameraPosition.automatic
    @State private var following = true
    @State private var awaiting = false
    private var plan: PlannedTrip? { preferAmap ? nil : drive.route }

    var body: some View {
        Map(position: $position, interactionModes: [.pan, .zoom]) {
            if let fix = drive.location {
                Annotation("当前位置", coordinate: fix.coordinate) {
                    Circle().fill(Color.blue).frame(width: 20, height: 20)
                        .overlay(Circle().stroke(.white, lineWidth: 3))
                        .background(Circle().fill(Color.blue.opacity(0.18)).frame(width: 50, height: 50))
                        .shadow(color: .black.opacity(0.25), radius: 4)
                }.annotationTitles(.hidden)
            }
            if let plan {
                MapPolyline(plan.route.polyline).stroke(Color.blue, lineWidth: 6)
                Marker(plan.name, coordinate: plan.destination.placemark.coordinate).tint(.red)
            }
        }
        .mapStyle(.standard(elevation: .flat, emphasis: .muted))
        .mapControls { }
        .overlay(alignment: .top) {
            HStack(spacing: 8) {
                Button { drive.sheet = .routes } label: {
                    HStack(spacing: 9) {
                        Image(systemName: "magnifyingglass").foregroundStyle(Color.ocean)
                        Text(plan?.name ?? (preferAmap ? "高德搜索目的地" : "想去哪里？")).lineLimit(1)
                        Spacer(minLength: 1)
                    }.font(.system(size: 16, weight: .medium)).padding(.horizontal, 14)
                        .frame(height: 46).background(.regularMaterial, in: Capsule())
                }
                Button { locate() } label: {
                    Image(systemName: following ? "location.fill" : "location")
                        .font(.system(size: 19, weight: .semibold)).foregroundStyle(Color.ocean)
                        .frame(width: 46, height: 46).background(.regularMaterial, in: Circle())
                }.accessibilityLabel("回到我的位置")
                Button { expanded.toggle() } label: {
                    Image(systemName: expanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right")
                        .font(.system(size: 17, weight: .semibold))
                        .frame(width: 46, height: 46).background(.regularMaterial, in: Circle())
                }.accessibilityLabel(expanded ? "恢复座舱" : "展开地图")
            }.padding(12).shadow(color: .black.opacity(0.12), radius: 6, y: 3)
        }
        .overlay(alignment: .bottom) {
            if let plan {
                Button { showRoute() } label: {
                    TimelineView(.everyMinute) { tick in
                        let duration = plan.route.expectedTravelTime
                        let arrival = Trip.timeOfDay(tick.date.addingTimeInterval(duration))
                        HStack(spacing: 9) {
                            Text(arrival + " 到达").foregroundStyle(Color.ocean)
                            Divider().frame(height: 16)
                            Text(String(format: "%d 分钟 · %.1f km", max(1, Int(ceil(duration / 60))), plan.route.distance / 1000))
                        }.font(.subheadline.bold()).monospacedDigit().lineLimit(1).minimumScaleFactor(0.7)
                            .padding(12).background(.regularMaterial, in: Capsule())
                    }
                }.padding(.bottom, 36)
            } else if drive.location == nil {
                Button { locate() } label: {
                    Label(drive.denied ? "打开定位设置" : (awaiting ? "正在定位…" : "显示我的位置"), systemImage: "location.circle.fill")
                        .font(.subheadline.bold()).padding(13).background(.regularMaterial, in: Capsule())
                }.padding(.bottom, 38)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .onAppear { if plan != nil { showRoute() } }
        .onChange(of: plan.map { ObjectIdentifier($0.route) }) { _, _ in
            if plan != nil { showRoute() } else { following = true; center() }
        }
        .onChange(of: position.positionedByUser) { _, manual in if manual { following = false } }
        .onChange(of: drive.location?.timestamp) { _, _ in if following { center() } }
        .task(id: phase == .active && drive.sheet == nil && drive.mode == .parked) {
            guard phase == .active, drive.sheet == nil, drive.mode == .parked else { return }
            if drive.gps.authorizationStatus != .notDetermined {
                drive.requestLocation()
                awaiting = !drive.denied
                if following { center() }
            }
        }
    }

    private func locate() {
        if drive.denied {
            UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!)
        } else {
            following = true; awaiting = true
            drive.requestLocation()
            center()
        }
    }
    private func center() {
        guard let fix = drive.location else { return }
        position = .region(MKCoordinateRegion(center: fix.coordinate, latitudinalMeters: 1150, longitudinalMeters: 1150))
    }
    private func showRoute() {
        guard let route = plan?.route else { return }
        following = false
        let box = route.polyline.boundingMapRect
        position = .rect(box.insetBy(dx: -max(100, box.width * 0.2), dy: -max(100, box.height * 0.46)))
    }
}

extension View {
    func panel() -> some View {
        self.background(Color.slate, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 22).strokeBorder(Color.primary.opacity(0.055)))
            .shadow(color: .black.opacity(0.045), radius: 8, y: 3)
    }
}
