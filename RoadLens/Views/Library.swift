import SwiftUI
import AVKit

struct Library: View {
    @EnvironmentObject var drive: Drive
    @State private var pending: Clip?
    var body: some View {
        Group {
            if drive.clips.isEmpty {
                ContentUnavailableView("还没有录像", systemImage: "video", description: Text("行程结束后，可在这里查看、保护或导出片段。"))
            } else {
                List {
                    Section {
                        ForEach(drive.clips) { clip in
                            HStack {
                                NavigationLink {
                                    Playback(clip: clip)
                                } label: {
                                    Image(systemName: "play.rectangle.fill").font(.title).foregroundStyle(Color.aqua)
                                    VStack(alignment: .leading, spacing: 3) {
                                        Text(clip.date.formatted(date: .abbreviated, time: .standard))
                                        Text(clip.size + (clip.pinned ? "  ·  已保护" : "") +
                                             (clip.url.lastPathComponent.contains("Recovered") ? "  ·  中断恢复" : ""))
                                            .font(.caption).foregroundStyle(Color.mist)
                                    }
                                }
                                Button {
                                    drive.change(clip, delete: false)
                                } label: {
                                    Image(systemName: clip.pinned ? "lock.fill" : "lock.open").frame(width: 42, height: 42)
                                }.buttonStyle(.borderless).accessibilityLabel(clip.pinned ? "取消保护" : "保护片段")
                                ShareLink(item: clip.url) { Image(systemName: "square.and.arrow.up").frame(width: 42, height: 42) }
                                    .buttonStyle(.borderless)
                                Button(role: .destructive) { pending = clip } label: {
                                    Image(systemName: "trash").frame(width: 42, height: 42)
                                }.buttonStyle(.borderless).accessibilityLabel("删除")
                            }
                        }
                    } header: {
                        let bytes = drive.clips.reduce(Int64(0)) { $0 + $1.bytes }
                        Text("本机已用 " + ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file) + " · 保护片段不会被循环覆盖")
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

private struct Playback: View {
    let clip: Clip
    @State private var player: AVPlayer?
    var body: some View {
        VideoPlayer(player: player)
            .onAppear {
                player = AVPlayer(url: clip.url)
                player?.play()
            }
            .onDisappear { player?.pause(); player = nil }
            .navigationTitle(clip.date.formatted(date: .omitted, time: .standard))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) { ShareLink(item: clip.url) }
            }
    }
}
