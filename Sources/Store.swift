import Foundation
import Combine

/// 一个接口（配置源）
struct Source: Codable, Identifiable, Hashable {
    var id: UUID
    var name: String
    var url: String
    var sites: [Site]
    var updatedAt: Date

    init(id: UUID = UUID(), name: String, url: String, sites: [Site], updatedAt: Date = Date()) {
        self.id = id
        self.name = name
        self.url = url
        self.sites = sites
        self.updatedAt = updatedAt
    }

    var supportedSites: [Site] { sites.filter { $0.supported } }
}

// MARK: - 配置加载

enum ConfigLoader {

    /// 支持单仓（sites）和多仓（urls）两种写法
    static func load(address: String) async throws -> [Source] {
        let normalized = normalize(address)
        guard let url = URL(string: normalized) else { throw ClientError.badURL }
        let data = try await HTTP.data(url, timeout: 25)
        return try await parse(data: data, address: normalized, depth: 0)
    }

    static func parse(data: Data, address: String, depth: Int) async throws -> [Source] {
        guard let root = JSONHelp.object(data) else { throw ClientError.parse }

        // 多仓：{"urls": ["http://...", "http://..."]}
        if let urls = root["urls"] as? [String], depth == 0 {
            var result: [Source] = []
            for item in urls.prefix(20) {
                let childAddress = normalize(item, relativeTo: address)
                guard let childURL = URL(string: childAddress) else { continue }
                guard let childData = try? await HTTP.data(childURL, timeout: 25) else { continue }
                if let childs = try? await parse(data: childData, address: childAddress, depth: depth + 1) {
                    result.append(contentsOf: childs)
                }
            }
            if result.isEmpty { throw ClientError.parse }
            return result
        }

        // 单仓：{"sites": [...]}
        guard let rawSites = root["sites"] as? [Any] else { throw ClientError.parse }
        let sites = rawSites.compactMap { $0 as? JSONObject }
            .compactMap { Site(dict: $0) }
            .filter { $0.supported }

        guard !sites.isEmpty else { throw ClientError.parse }

        let name = (root["name"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? defaultName(for: address)
        return [Source(name: name, url: address, sites: sites)]
    }

    static func normalize(_ address: String, relativeTo base: String? = nil) -> String {
        var text = address.trimmingCharacters(in: .whitespacesAndNewlines)
        if text.isEmpty { return text }
        if text.lowercased().hasPrefix("http://") || text.lowercased().hasPrefix("https://") {
            return text
        }
        // 相对路径：拼到上级地址
        if text.hasPrefix("/"),
           let baseURL = base.flatMap({ URL(string: $0) }),
           let scheme = baseURL.scheme, let host = baseURL.host {
            var port = ""
            if let p = baseURL.port { port = ":\(p)" }
            return "\(scheme)://\(host)\(port)\(text)"
        }
        if base != nil && !text.contains("://") {
            if let baseURL = URL(string: base!), let scheme = baseURL.scheme, let host = baseURL.host {
                var port = ""
                if let p = baseURL.port { port = ":\(p)" }
                return "\(scheme)://\(host)\(port)/\(text)"
            }
        }
        return "https://" + text
    }

    static func defaultName(for address: String) -> String {
        if let host = URL(string: address)?.host { return host }
        return "接口"
    }
}

// MARK: - 本地存储

enum Paths {
    static var dataDir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        let dir = base.appendingPathComponent("Data", isDirectory: true)
        if !FileManager.default.fileExists(atPath: dir.path) {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        return dir
    }

    static func file(_ name: String) -> URL {
        dataDir.appendingPathComponent(name)
    }
}

final class Store: ObservableObject {

    @Published var sources: [Source] = []
    @Published var favorites: [VodItem] = []
    @Published var history: [HistoryEntry] = []
    @Published var selectedSiteKey: String? {
        didSet { UserDefaults.standard.set(selectedSiteKey, forKey: "selectedSiteKey") }
    }

    private let decoder = JSONDecoder()
    private let encoder = JSONEncoder()

    init() {
        decoder.dateDecodingStrategy = .iso8601
        encoder.dateEncodingStrategy = .iso8601
        selectedSiteKey = UserDefaults.standard.string(forKey: "selectedSiteKey")
        loadAll()
    }

    // MARK: 计算属性

    var allSites: [Site] {
        sources.flatMap { $0.supportedSites }
    }

    var searchableSites: [Site] {
        allSites.filter { $0.searchable }
    }

    func site(_ key: String?) -> Site? {
        guard let key = key else { return allSites.first }
        return allSites.first { $0.key == key }
    }

    var currentSite: Site? {
        site(selectedSiteKey)
    }

    // MARK: 读写

    private func loadAll() {
        sources = decode([Source].self, from: "sources.json") ?? []
        favorites = decode([VodItem].self, from: "favorites.json") ?? []
        history = decode([HistoryEntry].self, from: "history.json") ?? []
    }

    private func decode<T: Decodable>(_ type: T.Type, from name: String) -> T? {
        let url = Paths.file(name)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? decoder.decode(type, from: data)
    }

    private func write<T: Encodable>(_ value: T, to name: String) {
        guard let data = try? encoder.encode(value) else { return }
        try? data.write(to: Paths.file(name), options: .atomic)
    }

    func persistSources() { write(sources, to: "sources.json") }
    func persistFavorites() { write(favorites, to: "favorites.json") }
    func persistHistory() { write(history, to: "history.json") }

    // MARK: 源管理

    func addSources(_ new: [Source]) {
        for source in new {
            if let index = sources.firstIndex(where: { $0.url == source.url }) {
                sources[index] = source
            } else {
                sources.append(source)
            }
        }
        persistSources()
        if selectedSiteKey == nil || site(selectedSiteKey) == nil {
            selectedSiteKey = allSites.first?.key
        }
    }

    func removeSource(_ source: Source) {
        sources.removeAll { $0.id == source.id }
        persistSources()
        if site(selectedSiteKey) == nil {
            selectedSiteKey = allSites.first?.key
        }
    }

    func refreshAll() async {
        let old = sources
        for source in old {
            if let loaded = try? await ConfigLoader.load(address: source.url), let first = loaded.first {
                if let index = sources.firstIndex(where: { $0.url == source.url }) {
                    sources[index] = first
                }
            }
        }
        persistSources()
    }

    func siteObject(_ key: String) -> Site? {
        allSites.first { $0.key == key }
    }

    // MARK: 收藏

    func isFavorite(_ item: VodItem) -> Bool {
        favorites.contains { $0.id == item.id && $0.siteKey == item.siteKey }
    }

    func toggleFavorite(_ item: VodItem) {
        if let index = favorites.firstIndex(where: { $0.id == item.id && $0.siteKey == item.siteKey }) {
            favorites.remove(at: index)
        } else {
            favorites.insert(item, at: 0)
        }
        persistFavorites()
    }

    // MARK: 历史

    func record(_ item: VodItem, lineIndex: Int, episodeIndex: Int, episodeName: String, position: Double) {
        let entry = HistoryEntry(item: item, lineIndex: lineIndex, episodeIndex: episodeIndex,
                                 episodeName: episodeName, position: position, date: Date())
        history.removeAll { $0.id == entry.id }
        history.insert(entry, at: 0)
        if history.count > 100 { history.removeLast(history.count - 100) }
        persistHistory()
    }

    func historyEntry(for item: VodItem) -> HistoryEntry? {
        history.first { $0.id == item.siteKey + "|" + item.id }
    }

    func removeHistory(_ entry: HistoryEntry) {
        history.removeAll { $0.id == entry.id }
        persistHistory()
    }

    func clearHistory() {
        history.removeAll()
        persistHistory()
    }
}
