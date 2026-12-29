import SwiftUI

struct NavigationHub: View {
    @AppStorage("preferAmap") private var preferAmap = false
    var body: some View {
        VStack(spacing: 12) {
            Picker("导航服务", selection: $preferAmap) {
                Text("Apple 地图").tag(false)
                Text("高德地图").tag(true)
            }.pickerStyle(.segmented).frame(maxWidth: 390).padding(.horizontal)
            if preferAmap { AmapSearch() } else { Routes() }
        }.navigationTitle("导航")
    }
}

private struct AmapSearch: View {
    @EnvironmentObject var drive: Drive
    @State private var query = ""
    @State private var missing = false
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 15) {
                TextField("高德地图搜索地点", text: $query)
                    .textFieldStyle(.roundedBorder).submitLabel(.search)
                    .onSubmit { search() }
                NearbySearch { query = $0; search() }
                Text("点快捷词会打开高德搜索").font(.caption).foregroundStyle(Color.mist)
                Button("在高德地图中搜索") { search() }.buttonStyle(PrimaryStyle())
                    .disabled(Companions.amap(query) == nil).opacity(Companions.amap(query) == nil ? 0.5 : 1)
                if let route = drive.route {
                    Button("填入已选目的地 · " + route.name) { query = route.name }
                    Button("清除路眸中的路线", role: .destructive) { drive.route = nil }
                }
                Text("只将搜索词发给高德。请核对目的地后在高德开始导航，开启语音播报，再切回路眸开始监测。高德路线不会同步到路眸。")
                    .font(.subheadline).foregroundStyle(Color.mist)
                if missing {
                    Text("未能打开高德地图，请检查是否已安装。").foregroundStyle(Color.caution)
                    Link("在 App Store 查看高德地图", destination: URL(string: "https://apps.apple.com/cn/app/id461703208")!)
                }
            }.frame(maxWidth: 500).padding()
        }.scrollDismissesKeyboard(.interactively)
    }
    private func search() {
        guard drive.mode == .parked, let link = Companions.amap(query) else { return }
        UIApplication.shared.open(link, options: [:]) { ok in missing = !ok }
    }
}

struct MusicHub: View {
    @AppStorage("musicLink") private var saved = ""
    @AppStorage("musicName") private var savedName = ""
    @State private var name = ""
    @State private var pasted = ""
    @State private var missing = false
    @State private var invalid = false
    @EnvironmentObject var drive: Drive
    var body: some View {
        Form {
            Section {
                Button { launch(URL(string: "orpheus://")!) } label: {
                    Label("打开网易云音乐", systemImage: "music.note.list")
                }
                if let link = Companions.musicLink(saved) {
                    Button { launch(link) } label: {
                        Label(savedName.isEmpty ? "我的歌单" : savedName, systemImage: "heart.fill")
                    }
                    Button("移除快捷方式", role: .destructive) { saved = ""; savedName = "" }
                }
                if missing {
                    Text("无法打开，请检查是否已安装网易云音乐。").foregroundStyle(Color.caution)
                    Link("在 App Store 查看", destination: URL(string: "https://apps.apple.com/cn/app/id590338362")!)
                }
            } footer: {
                Text("在网易云音乐开始播放，再返回路眸。请用锁屏、控制中心或耳机切歌。监测期间离开路眸会结束行程。")
            }
            Section {
                TextField("快捷名称，例如「通勤」", text: $name)
                TextField("粘贴网易云音乐分享链接或分享文字", text: $pasted)
                    .textInputAutocapitalization(.never).autocorrectionDisabled()
                if invalid { Text("请检查网易云音乐的 HTTPS 分享链接。").foregroundStyle(Color.caution) }
                Button(saved.isEmpty ? "保存歌单快捷方式" : "替换歌单快捷方式") {
                    guard let link = Companions.musicLink(pasted) else { invalid = true; return }
                    saved = link.absoluteString
                    savedName = String(name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(32))
                    name = ""; pasted = ""; invalid = false
                }
            } header: { Text("常用歌单") }
            footer: { Text("名称和链接只保存在本机。点击后由系统打开 App 或网页，路眸不读取账号、歌曲或播放记录。") }
        }
        .navigationTitle("网易云音乐")
    }
    private func launch(_ link: URL) {
        guard drive.mode == .parked else { return }
        UIApplication.shared.open(link, options: [:]) { ok in missing = !ok }
    }
}

struct NearbySearch: View {
    let search: (String) -> Void
    private let places = ["停车场", "充电站", "加油站", "高速服务区", "汽车维修", "洗车"]
    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(places, id: \.self) { place in
                    Button { search(place) } label: {
                        Text(place).font(.subheadline.weight(.medium))
                            .padding(.horizontal, 13).frame(height: 34)
                            .background(Color.ocean.opacity(0.10), in: Capsule()).frame(height: 44)
                    }.accessibilityLabel("搜索" + place)
                }
            }
        }.frame(height: 44)
    }
}
