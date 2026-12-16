import Foundation

// MARK: - 站点（接口里的 sites 数组）

struct Site: Codable, Identifiable, Hashable {
    var key: String
    var name: String
    var type: Int
    var api: String
    var searchable: Bool

    var id: String { key }
    var supported: Bool { type == 0 || type == 1 }

    init(key: String, name: String, type: Int, api: String, searchable: Bool) {
        self.key = key
        self.name = name
        self.type = type
        self.api = api
        self.searchable = searchable
    }

    init?(dict: [String: Any]) {
        guard let api = dict["api"] as? String, !api.isEmpty else { return nil }
        let key = (dict["key"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? UUID().uuidString
        let name = (dict["name"] as? String) ?? "未命名站点"
        let type = Site.intValue(dict["type"]) ?? 1
        let searchable = (Site.intValue(dict["searchable"]) ?? 1) != 0
        self.init(key: key, name: name, type: type, api: api, searchable: searchable)
    }

    static func intValue(_ any: Any?) -> Int? {
        if let value = any as? Int { return value }
        if let value = any as? String { return Int(value) }
        if let value = any as? Double { return Int(value) }
        if let value = any as? Bool { return value ? 1 : 0 }
        return nil
    }
}

// MARK: - 分类

struct Category: Identifiable, Hashable {
    let id: String
    let name: String
}

// MARK: - 影片条目

struct VodItem: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var pic: String
    var remarks: String
    var year: String
    var area: String
    var typeName: String
    var siteKey: String

    init(id: String, name: String, pic: String = "", remarks: String = "",
         year: String = "", area: String = "", typeName: String = "", siteKey: String) {
        self.id = id
        self.name = name
        self.pic = pic
        self.remarks = remarks
        self.year = year
        self.area = area
        self.typeName = typeName
        self.siteKey = siteKey
    }

    init?(dict: [String: Any], siteKey: String) {
        let id = VodItem.text(dict["vod_id"])
        let name = VodItem.text(dict["vod_name"])
        guard !id.isEmpty, !name.isEmpty else { return nil }
        self.init(id: id,
                  name: name,
                  pic: VodItem.text(dict["vod_pic"]),
                  remarks: VodItem.text(dict["vod_remarks"]).isEmpty ? VodItem.text(dict["vod_note"]) : VodItem.text(dict["vod_remarks"]),
                  year: VodItem.text(dict["vod_year"]),
                  area: VodItem.text(dict["vod_area"]),
                  typeName: VodItem.text(dict["vod_class"]),
                  siteKey: siteKey)
    }

    static func text(_ any: Any?) -> String {
        if let value = any as? String { return value }
        if let value = any as? Int { return String(value) }
        if let value = any as? Double { return String(Int(value)) }
        return ""
    }
}

// MARK: - 剧集与线路

struct Episode: Codable, Hashable, Identifiable {
    var name: String
    var url: String
    var id: String { name + url }
}

struct PlayLine: Codable, Hashable, Identifiable {
    var name: String
    var episodes: [Episode]
    var id: String { name }
}

// MARK: - 详情

struct VodDetail {
    var item: VodItem
    var content: String
    var lines: [PlayLine]
    var director: String
    var actors: String
}

// MARK: - 播放请求

struct PlayRequest: Identifiable, Hashable {
    var id: String { "\(title)-\(lineIndex)-\(episodeIndex)" }
    var title: String
    var episodeName: String
    var url: String
    var lineIndex: Int
    var episodeIndex: Int
}

// MARK: - 历史

struct HistoryEntry: Codable, Identifiable, Hashable {
    var item: VodItem
    var lineIndex: Int
    var episodeIndex: Int
    var episodeName: String
    var position: Double
    var date: Date

    var id: String { item.siteKey + "|" + item.id }
}

// MARK: - 播放地址拆分

enum PlayParser {

    /// "线路A$$$线路B" + "第1集$url#第2集$url$$$第1集$url"
    static func lines(from: String, urls: String) -> [PlayLine] {
        let lineNames = from.components(separatedBy: "$$$").filter { !$0.isEmpty }
        let groups = urls.components(separatedBy: "$$$")
        var result: [PlayLine] = []

        for (index, group) in groups.enumerated() {
            var episodes: [Episode] = []
            for chunk in group.components(separatedBy: "#") {
                if chunk.isEmpty { continue }
                let parts = chunk.components(separatedBy: "$")
                if parts.count >= 2 {
                    let name = parts[0].trimmingCharacters(in: .whitespaces)
                    let url = parts[1].trimmingCharacters(in: .whitespaces)
                    if !url.isEmpty {
                        episodes.append(Episode(name: name.isEmpty ? "正片" : name, url: url))
                    }
                } else if chunk.hasPrefix("http") {
                    episodes.append(Episode(name: "第\(episodes.count + 1)集", url: chunk))
                }
            }
            if episodes.isEmpty { continue }
            let name: String
            if index < lineNames.count {
                name = lineNames[index]
            } else {
                name = "线路\(index + 1)"
            }
            result.append(PlayLine(name: name.isEmpty ? "线路\(index + 1)" : name, episodes: episodes))
        }
        return result
    }
}

// MARK: - 小工具

enum TextUtil {
    /// 去掉 HTML 标签和多余空白，详情简介用
    static func plain(_ html: String) -> String {
        var text = html
        if let regex = try? NSRegularExpression(pattern: "<[^>]+>", options: []) {
            text = regex.stringByReplacingMatches(in: text, options: [],
                                                  range: NSRange(location: 0, length: (text as NSString).length),
                                                  withTemplate: "")
        }
        text = text.replacingOccurrences(of: "&nbsp;", with: " ")
        text = text.replacingOccurrences(of: "&amp;", with: "&")
        text = text.replacingOccurrences(of: "&lt;", with: "<")
        text = text.replacingOccurrences(of: "&gt;", with: ">")
        text = text.replacingOccurrences(of: "&quot;", with: "\"")
        return text.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}