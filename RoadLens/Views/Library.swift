import SwiftUI
import AVKit

struct Library: View {
    @EnvironmentObject var drive: Drive
    @State private var pending: Clip?
    @State private var lockedOnly = false
    private var visible: [Clip] { drive.clips.filter { !lockedOnly || $0.pinned } }

    var body: some View {
        List {
            NavigationLink { Review() } label: { Label("离线视频分析", systemImage: "film") }
            Section {
                let bytes = drive.clips.reduce(Int64(0)) { $0 + $1.bytes }
                let quota = Double(drive.settings.quotaGB) * 1_000_000_000
                VStack(alignment: .leading, spacing: 9) {
                    HStack {
                        Label("循环录像", systemImage: "video.fill")
                        Spacer()
                        Text(ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file) + " / \(drive.settings.quotaGB) GB")
                            .foregroundStyle(Color.mist)
                    }.font(.subheadline)
                    ProgressView(value: min(1, Double(bytes) / max(1, quota)))
                        .tint(Double(bytes) > quota * 0.9 ? Color.caution : Color.ocean)
                    Text("已保护片段不会被自动覆盖。向左轻扫可删除。")
                        .font(.caption).foregroundStyle(Color.mist)
                }.padding(.vertical, 4)
                Picker("筛选", selection: $lockedOnly) {
                    Text("全部 \(drive.clips.count)").tag(false)
                    Text("已保护 \(drive.clips.filter(\.pinned).count)").tag(true)
                }.pickerStyle(.segmented)
            }
            if visible.isEmpty {
                ContentUnavailableView(lockedOnly ? "暂无保护片段" : "还没有录像", systemImage: "video",
                    description: Text(lockedOnly ? "点击片段旁的锁，即可保护录像。" : "行程结束后，可在这里回放、保护或导出片段。"))
            } else {
                ForEach(visible) { clip in
                    NavigationLink {
                        Playback(clip: clip)
                    } label: {
                        HStack(spacing: 11) {
                            ClipPreview(clip: clip)
                            VStack(alignment: .leading, spacing: 3) {
                                Text(clip.date.formatted(date: .omitted, time: .standard)).font(.headline.monospacedDigit())
                                Text(clip.date.formatted(date: .numeric, time: .omitted) + " · " + clip.size)
                                    .font(.caption).foregroundStyle(Color.mist)
                                if clip.url.lastPathComponent.contains("Recovered") {
                                    Text("中断恢复").font(.caption).foregroundStyle(Color.caution)
                                }
                            }
                            Spacer(minLength: 1)
                            Button { drive.change(clip, delete: false) } label: {
                                Image(systemName: clip.pinned ? "lock.fill" : "lock.open")
                                    .foregroundStyle(clip.pinned ? Color.ocean : Color.mist)
                                    .frame(width: 44, height: 44)
                            }.buttonStyle(.borderless).accessibilityLabel(clip.pinned ? "取消保护" : "保护片段")
                        }
                    }.swipeActions(allowsFullSwipe: false) {
                        Button("删除", role: .destructive) { pending = clip }
                        ShareLink(item: clip.url) { Label("导出", systemImage: "square.and.arrow.up") }.tint(Color.blue)
                    }
                }
            }
        }
        .navigationTitle("录像库")
        .alert("永久删除录像？", isPresented: Binding(get: { pending != nil }, set: { if !$0 { pending = nil } }), presenting: pending) { clip in
            Button("删除", role: .destructive) { drive.change(clip, delete: true) }
            Button("取消", role: .cancel) { }
        } message: { clip in
            Text((clip.pinned ? "此片段已受保护。" : "") + "删除后无法恢复。")
        }
    }
}

struct Playback: View {
    var startSeconds: Double = 0
    let clip: Clip
    @State private var player: AVPlayer?
    var body: some View {
        VideoPlayer(player: player)
            .onAppear {
                player = AVPlayer(url: clip.url)
                if startSeconds > 0 { player?.seek(to: CMTime(seconds: startSeconds, preferredTimescale: 600), toleranceBefore: .zero, toleranceAfter: .zero) }
                player?.play()
            }
            .onDisappear { player?.pause(); player = nil }
            .navigationTitle(clip.date.formatted(date: .omitted, time: .standard))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { ShareLink(item: clip.url) }
            }
    }
}

private struct ClipPreview: View {
    let clip: Clip
    @State private var frame: UIImage?
    @State private var length: String?

    var body: some View {
        ZStack {
            Color.slate
            if let frame { Image(uiImage: frame).resizable().scaledToFill() }
            else { Image(systemName: "play.fill").foregroundStyle(Color.ocean) }
        }
        .frame(width: 94, height: 56)
        .overlay(alignment: .bottomTrailing) {
            if let length {
                Text(length).font(.caption2.monospacedDigit()).padding(3)
                    .background(.black.opacity(0.7), in: RoundedRectangle(cornerRadius: 4)).padding(3)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 9))
        .task(id: clip.url) {
            let asset = AVURLAsset(url: clip.url)
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: 320, height: 180)
            if let time = try? await asset.load(.duration), time.seconds.isFinite, (0...86400).contains(time.seconds) {
                length = String(format: "%d:%02d", Int(time.seconds) / 60, Int(time.seconds) % 60)
            }
            guard !Task.isCancelled else { return }
            if let result = try? await generator.image(at: .zero), !Task.isCancelled {
                frame = UIImage(cgImage: result.image)
            }
        }
    }
}
