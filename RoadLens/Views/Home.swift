import SwiftUI

/// The startup view uses the available safe area, without checking hardware identifiers.
struct StartScreen: View {
    @EnvironmentObject var drive: Drive
    private var today: [Trip] { drive.trips.filter { Calendar.current.isDateInToday($0.start) } }

    var body: some View {
        GeometryReader { geo in
            let isTall = geo.size.height > geo.size.width
            let compact = geo.size.height < (isTall ? 665 : 385)
            if isTall {
                VStack(spacing: compact ? 11 : 17) {
                    header
                    panorama
                    dailyStats(stacked: false)
                    shortcuts(isTall: true)
                    launch
                }
                .padding(.horizontal, min(24, geo.size.width * 0.045))
                .padding(.top, compact ? 8 : 14)
                .padding(.bottom, compact ? 9 : 16)
            } else {
                HStack(spacing: compact ? 12 : 18) {
                    VStack(spacing: compact ? 9 : 15) {
                        header
                        dailyStats(stacked: true)
                        shortcuts(isTall: false)
                    }
                    .frame(width: min(304, max(214, geo.size.width * 0.33)))
                    VStack(spacing: compact ? 10 : 14) {
                        panorama
                        launch
                    }
                }.padding(.horizontal, compact ? 10 : 14).padding(.vertical, compact ? 10 : 14)
            }
        }
        .background(
            RadialGradient(colors: [Color(red: 0.07, green: 0.16, blue: 0.22), .ink],
                           center: .topLeading, startRadius: 0, endRadius: 540).ignoresSafeArea()
        )
        .foregroundStyle(.white)
        .buttonStyle(.plain)
        .disabled(drive.saving)
    }

    private var header: some View {
        HStack(spacing: 9) {
            Image("Mark").resizable().frame(width: 36, height: 36)
            VStack(alignment: .leading, spacing: 0) {
                Text("路眸").font(.system(size: 20, weight: .bold))
                Text("ROADLENS").tracking(1.9).font(.system(size: 9, weight: .heavy)).foregroundStyle(Color.mist)
            }
            Spacer(minLength: 0)
            Button { drive.sheet = .settings } label: {
                Image(systemName: "slider.horizontal.3").font(.system(size: 18, weight: .medium))
                    .frame(width: 44, height: 44).background(.white.opacity(0.075), in: Circle())
            }.accessibilityLabel("行车设置")
        }
    }

    private var panorama: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            ZStack(alignment: .top) {
                // Keep the horizon level and the main car in frame on tall and wide devices.
                Image("NightRoad").resizable().scaledToFill()
                    .frame(width: min(w, h * 1.95), height: h)
                    .scaleEffect(x: max(1, w / max(1,h * 1.95)), y: 1)
                    .frame(width: w, height: h)
                LinearGradient(stops: [.init(color: .ink.opacity(0.65), location: 0),
                                       .init(color: .clear, location: 0.37),
                                       .init(color: .clear, location: 0.77),
                                       .init(color: .ink.opacity(0.85), location: 1)],
                               startPoint: .top, endPoint: .bottom)
                HStack {
                    Label(drive.settings.autoRecord ? (drive.fullHD ? "1080p" : "720p") : "手动录像",
                          systemImage: drive.settings.autoRecord ? "video.fill" : "video.slash")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color.aqua)
                    Spacer()
                    Button { drive.demo() } label: {
                        Label("体验演示", systemImage: "play.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 14).frame(height: 36)
                            .background(.ultraThinMaterial, in: Capsule())
                            .overlay(Capsule().stroke(.white.opacity(0.15)))
                            .frame(minHeight: 44)
                    }
                }.padding(.leading, 17).padding(.trailing, 12).padding(.top, 8)
                VStack {
                    Spacer()
                    HStack(spacing: 6) {
                        Image(systemName: "info.circle")
                        Text("仅供辅助提醒 · 请始终自主驾驶")
                    }
                    .font(.system(size: 12, weight: .medium))
                    .shadow(radius: 3)
                    .foregroundStyle(.white.opacity(0.92))
                    .padding(.bottom, 13)
                }
            }.frame(width: w, height: h)
        }
        .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 26).strokeBorder(.white.opacity(0.1)))
    }

    private func dailyStats(stacked: Bool) -> some View {
        let records = today
        let total = records.reduce(0.0) { $0 + $1.meters }
        let seconds = records.reduce(0) { $0 + $1.seconds }
        let noSamples = !records.isEmpty && !records.contains { $0.sampledSeconds > 0 }
        return Button { drive.sheet = .history } label: {
            VStack(alignment: .leading, spacing: stacked ? 6 : 13) {
                HStack {
                    Text("今日行程").font(.system(size: 15, weight: .semibold))
                    Spacer()
                    HStack(spacing: 4) {
                        Text("历史")
                        Image(systemName: "chevron.right").font(.system(size: 11, weight: .bold))
                    }.font(.system(size: 13)).foregroundStyle(Color.mist)
                }
                if stacked { Spacer(minLength: 0) }
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(noSamples ? "–" : String(format: "%.1f", total / 1000))
                        .font(.system(size: stacked ? 48 : 39, weight: .semibold, design: .rounded))
                        .monospacedDigit()
                    Text("km").foregroundStyle(Color.aqua).font(.system(size: 16, weight: .bold))
                    if !stacked {
                        Spacer()
                        HStack(spacing: 14) {
                            mini(String(records.count), "行程数")
                            mini(Trip.clock(seconds), "监测时长")
                        }
                    }
                }
                if stacked {
                    Spacer(minLength: 0)
                    HStack {
                        mini(String(records.count), "行程数")
                        Spacer()
                        mini(Trip.clock(seconds), "监测时长")
                    }
                }
            }
            .lineLimit(1).minimumScaleFactor(0.70)
            .padding(.horizontal, 17).padding(.vertical, 15)
            .panel()
        }
        .fixedSize(horizontal: false, vertical: !stacked)
    }
    private func mini(_ number: String, _ title: String) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(title).font(.system(size: 12, weight: .medium)).foregroundStyle(Color.mist)
            Text(number).font(.system(size: 17, weight: .semibold, design: .rounded)).monospacedDigit()
        }
    }

    private func shortcuts(isTall: Bool) -> some View {
        HStack(spacing: 10) {
            shortcut("arrow.triangle.turn.up.right.diamond.fill", drive.route?.name ?? "路线规划",
                     isTall ? (drive.route == nil ? "选择目的地" : "更改目的地") : nil) { drive.sheet = .routes }
            shortcut("play.rectangle.fill", "录像库", isTall ? "回放与导出" : nil) { drive.reload(); drive.sheet = .library }
        }
    }

    private func shortcut(_ icon: String, _ name: String, _ subtitle: String?, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: subtitle == nil ? .center : .leading, spacing: 7) {
                Image(systemName: icon).font(.system(size: 20, weight: .semibold)).foregroundStyle(Color.aqua)
                Text(name).font(.system(size: subtitle == nil ? 13 : 16, weight: .semibold)).lineLimit(1)
                if let subtitle { Text(subtitle).font(.system(size: 12)).foregroundStyle(Color.mist) }
            }
            .frame(maxWidth: .infinity, alignment: subtitle == nil ? .center : .leading)
            .padding(.horizontal, subtitle == nil ? 6 : 16).padding(.vertical, subtitle == nil ? 10 : 14).panel()
        }.fixedSize(horizontal: false, vertical: true)
    }

    private var launch: some View {
        Button { drive.align() } label: {
            HStack(spacing: 10) {
                Image(systemName: "location.north.fill")
                Text(drive.saving ? "正在保存录像" : "开始行程")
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
