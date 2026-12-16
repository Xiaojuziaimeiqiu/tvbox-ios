import Foundation

/// 采集站客户端：type 1 = 苹果CMS JSON，type 0 = 苹果CMS XML
struct CMSClient {

    let site: Site

    // MARK: - 分类

    func categories() async throws -> [Category] {
        switch site.type {
        case 1: return try await jsonCategories()
        case 0: return try await xmlCategories()
        default: throw ClientError.unsupported
        }
    }

    private func jsonCategories() async throws -> [Category] {
        guard let url = HTTP.url(site.api, ["ac": "list"]) else { throw ClientError.badURL }
        let data = try await HTTP.data(url)
        guard let root = JSONHelp.object(data) else { throw ClientError.parse }
        return categories(from: JSONHelp.array(root["class"]))
    }

    private func categories(from list: [JSONObject]) -> [Category] {
        var result: [Category] = []
        var seen = Set<String>()
        for dict in list {
            let id = VodItem.text(dict["type_id"])
            var name = VodItem.text(dict["type_name"])
            if name.isEmpty { name = VodItem.text(dict["type"]) }
            guard !id.isEmpty, !name.isEmpty, !seen.contains(id) else { continue }
            seen.insert(id)
            result.append(Category(id: id, name: name))
        }
        return result
    }

    private func xmlCategories() async throws -> [Category] {
        let root = try await xmlRoot(["ac": "list"])
        var nodes: [XMLNode] = root.all("ty")
        if nodes.isEmpty, let classNode = root.first("class") {
            nodes = classNode.all("ty")
        }
        return nodes.compactMap { node in
            let id = node.attributes["id"] ?? ""
            let name = node.text
            guard !id.isEmpty, !name.isEmpty else { return nil }
            return Category(id: id, name: name)
        }
    }

    // MARK: - 列表

    func videos(categoryId: String, page: Int = 1) async throws -> [VodItem] {
        switch site.type {
        case 1:
            var params: [String: String] = ["ac": "list", "pg": String(page)]
            if !categoryId.isEmpty { params["t"] = categoryId }
            guard let url = HTTP.url(site.api, params) else { throw ClientError.badURL }
            let data = try await HTTP.data(url)
            guard let root = JSONHelp.object(data) else { throw ClientError.parse }
            return JSONHelp.list(root).compactMap { VodItem(dict: $0, siteKey: site.key) }
        case 0:
            var params: [String: String] = ["ac": "list", "pg": String(page)]
            if !categoryId.isEmpty { params["t"] = categoryId }
            let root = try await xmlRoot(params)
            return videos(from: root)
        default:
            throw ClientError.unsupported
        }
    }

    private func videos(from root: XMLNode) -> [VodItem] {
        var nodes = root.all("video")
        if nodes.isEmpty, let listNode = root.first("list") {
            nodes = listNode.all("video")
        }
        return nodes.compactMap { node in
            let id = node.value("id")
            let name = node.value("name")
            guard !id.isEmpty, !name.isEmpty else { return nil }
            var remarks = node.value("note")
            if remarks.isEmpty { remarks = node.value("last") }
            return VodItem(id: id,
                           name: name,
                           pic: node.value("pic"),
                           remarks: remarks,
                           year: node.value("year"),
                           area: node.value("area"),
                           typeName: node.value("type"),
                           siteKey: site.key)
        }
    }

    // MARK: - 详情

    func detail(id: String) async throws -> VodDetail {
        switch site.type {
        case 1: return try await jsonDetail(id: id)
        case 0: return try await xmlDetail(id: id)
        default: throw ClientError.unsupported
        }
    }

    private func jsonDetail(id: String) async throws -> VodDetail {
        // 不同采集站的参数写法不完全一样，按常见顺序挨个试
        let attempts: [[String: String]] = [
            ["ac": "detail", "ids": id],
            ["ac": "videolist", "ids": id],
            ["ac": "detail", "id": id],
            ["ac": "videolist", "id": id]
        ]

        for params in attempts {
            guard let url = HTTP.url(site.api, params) else { continue }
            guard let data = try? await HTTP.data(url),
                  let root = JSONHelp.object(data),
                  let dict = JSONHelp.list(root).first,
                  let item = VodItem(dict: dict, siteKey: site.key) else { continue }

            let content = TextUtil.plain(VodItem.text(dict["vod_content"]).isEmpty
                                         ? VodItem.text(dict["vod_blurb"])
                                         : VodItem.text(dict["vod_content"]))
            let from = VodItem.text(dict["vod_play_from"])
            let urls = VodItem.text(dict["vod_play_url"])
            var lines = PlayParser.lines(from: from, urls: urls)
            if lines.isEmpty { lines = JSONLines(dict["vod_play_url"]) }

            return VodDetail(item: item,
                             content: content,
                             lines: lines,
                             director: VodItem.text(dict["vod_director"]),
                             actors: VodItem.text(dict["vod_actor"]))
        }
        throw ClientError.parse
    }

    /// 兜底：vod_play_url 直接是个数组结构时
    private func JSONLines(_ any: Any?) -> [PlayLine] {
        guard let list = any as? [Any] else { return [] }
        var episodes: [Episode] = []
        for (index, value) in list.enumerated() {
            guard let dict = value as? JSONObject else { continue }
            let url = VodItem.text(dict["url"])
            guard !url.isEmpty else { continue }
            let name = VodItem.text(dict["name"]).isEmpty ? "第\(index + 1)集" : VodItem.text(dict["name"])
            episodes.append(Episode(name: name, url: url))
        }
        return episodes.isEmpty ? [] : [PlayLine(name: "线路1", episodes: episodes)]
    }

    private func xmlDetail(id: String) async throws -> VodDetail {
        let attempts: [[String: String]] = [
            ["ac": "videolist", "ids": id],
            ["ac": "detail", "ids": id]
        ]
        for params in attempts {
            guard let root = try? await xmlRoot(params) else { continue }
            var node = root.all("video").first
            if node == nil, let listNode = root.first("list") {
                node = listNode.all("video").first
            }
            if node == nil, root.name == "video" { node = root }
            guard let video = node else { continue }

            let item = VodItem(id: video.value("id").isEmpty ? id : video.value("id"),
                               name: video.value("name"),
                               pic: video.value("pic"),
                               remarks: video.value("note"),
                               year: video.value("year"),
                               area: video.value("area"),
                               typeName: video.value("type"),
                               siteKey: site.key)

            let content = TextUtil.plain(video.value("des").isEmpty ? video.value("content") : video.value("des"))
            let lines = xmlLines(video)
            return VodDetail(item: item, content: content, lines: lines,
                             director: video.value("director"), actors: video.value("actor"))
        }
        throw ClientError.parse
    }

    private func xmlLines(_ video: XMLNode) -> [PlayLine] {
        guard let dl = video.first("dl") else { return [] }
        var result: [PlayLine] = []
        for (index, lineNode) in dl.all("dd").enumerated() {
            let name = lineNode.attributes["flag"] ?? "线路\(index + 1)"
            var episodes: [Episode] = []
            for (epIndex, ep) in lineNode.all("dd").enumerated() {
                let url = ep.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !url.isEmpty else { continue }
                let epName = ep.attributes["flag"] ?? "第\(epIndex + 1)集"
                episodes.append(Episode(name: epName, url: url))
            }
            if !episodes.isEmpty {
                result.append(PlayLine(name: name.isEmpty ? "线路\(index + 1)" : name, episodes: episodes))
            }
        }
        return result
    }

    // MARK: - 搜索

    func search(_ keyword: String) async throws -> [VodItem] {
        let trimmed = keyword.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        switch site.type {
        case 1:
            let attempts: [[String: String]] = [
                ["wd": trimmed],
                ["ac": "detail", "wd": trimmed],
                ["ac": "list", "wd": trimmed]
            ]
            for params in attempts {
                guard let url = HTTP.url(site.api, params) else { continue }
                guard let data = try? await HTTP.data(url),
                      let root = JSONHelp.object(data) else { continue }
                let items = JSONHelp.list(root).compactMap { VodItem(dict: $0, siteKey: site.key) }
                if !items.isEmpty { return items }
            }
            return []
        case 0:
            guard let root = try? await xmlRoot(["wd": trimmed]) else { return [] }
            return videos(from: root)
        default:
            throw ClientError.unsupported
        }
    }

    // MARK: - 私有

    private func xmlRoot(_ params: [String: String]) async throws -> XMLNode {
        guard let url = HTTP.url(site.api, params) else { throw ClientError.badURL }
        let data = try await HTTP.data(url)
        guard let root = XMLTreeParser.parse(data) else { throw ClientError.parse }
        return root
    }
}