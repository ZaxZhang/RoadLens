import Foundation

struct Clip: Identifiable, Equatable {
    var id: URL { url }
    let url: URL
    let date: Date
    let bytes: Int64
    var pinned: Bool { url.lastPathComponent.hasPrefix("Keep-") }
    var size: String { ByteCountFormatter.string(fromByteCount: bytes, countStyle: .file) }
}
enum LibraryError: LocalizedError {
    case full
    var errorDescription: String? { "录像空间不足，请清理已保护的片段或释放手机存储。" }
}

struct ClipStore {
    let directory: URL
    static let reserve: Int64 = 450_000_000
    static let segment: Int64 = 90_000_000

    func prepare() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        #if os(iOS)
        var path = directory
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try path.setResourceValues(values)
        #endif
    }
    func list() throws -> [Clip] {
        let keys: Set<URLResourceKey> = [.creationDateKey, .fileSizeKey, .isRegularFileKey]
        return try FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: Array(keys))
            .filter { $0.pathExtension == "mov" && !$0.lastPathComponent.hasPrefix("Writing-") }
            .compactMap { url -> Clip? in
                let meta = try url.resourceValues(forKeys: keys)
                guard meta.isRegularFile == true else { return nil }
                return Clip(url: url, date: meta.creationDate ?? .distantPast, bytes: Int64(meta.fileSize ?? 0))
            }.sorted { $0.date > $1.date }
    }
    func toggleProtection(_ clip: Clip) throws {
        let name = clip.url.lastPathComponent
        let newName = clip.pinned ? String(name.dropFirst(5)) : "Keep-" + name
        try FileManager.default.moveItem(at: clip.url, to: directory.appendingPathComponent(newName))
    }
    // Preflight first. Don't erase any clips if deleting all eligible ones would still fail.
    static func removals(_ clips: [Clip], limit: Int64, free: Int64) throws -> [Clip] {
        var required = max(clips.reduce(Int64(0)) { $0 + $1.bytes } + segment - limit, reserve + segment - free)
        var remove = [Clip]()
        for clip in clips.sorted(by: { $0.date < $1.date }) where !clip.pinned && required > 0 {
            remove.append(clip)
            required -= clip.bytes
        }
        guard required <= 0 else { throw LibraryError.full }
        return remove
    }
    func nextURL(quotaGB: Int) throws -> URL {
        try prepare()
        let disk = try FileManager.default.attributesOfFileSystem(forPath: directory.path)
        guard let free = (disk[.systemFreeSize] as? NSNumber)?.int64Value else { throw LibraryError.full }
        let expired = try Self.removals(list(), limit: Int64(quotaGB) * 1_000_000_000, free: free)
        for clip in expired { try FileManager.default.removeItem(at: clip.url) }
        return directory.appendingPathComponent("Writing-" + UUID().uuidString + ".mov")
    }
}
