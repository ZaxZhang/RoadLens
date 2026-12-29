import Foundation

enum Companions {
    static func amap(_ query: String) -> URL? {
        let name = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, name.count <= 200 else { return nil }
        var uri = URLComponents()
        uri.scheme = "iosamap"
        uri.host = "poi"
        uri.queryItems = [URLQueryItem(name: "sourceApplication", value: "RoadLens"),
                          URLQueryItem(name: "name", value: name)]
        uri.percentEncodedQuery = uri.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        return uri.url
    }

    // Accept a pasted share message, never an arbitrary URL scheme or embedded credentials.
    static func musicLink(_ text: String) -> URL? {
        guard text.count <= 4096, let match = text.range(of: #"https://[a-zA-Z0-9./_~?&=%+#:-]+"#, options: .regularExpression),
              let url = URL(string: String(text[match])), url.user == nil, url.password == nil,
              url.port == nil, let host = url.host?.lowercased(),
              ["music.163.com", "y.music.163.com", "163cn.tv"].contains(host),
              !url.path.isEmpty, url.path != "/" || url.fragment != nil else { return nil }
        return url
    }
}

enum RecordingPolicy: Int {
    case off, manual, automatic
    init(allowed: Bool, auto: Bool) { self = allowed ? (auto ? .automatic : .manual) : .off }
    var description: String {
        switch self {
        case .off: return "仅监测"
        case .manual: return "手动录像"
        case .automatic: return "自动录像"
        }
    }
}
