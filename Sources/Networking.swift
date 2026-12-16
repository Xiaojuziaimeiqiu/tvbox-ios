import Foundation

// MARK: - 错误

enum ClientError: LocalizedError {
    case badURL
    case http(Int)
    case parse
    case unsupported

    var errorDescription: String? {
        switch self {
        case .badURL: return "接口地址无效"
        case .http(let code): return "服务器返回 \(code)"
        case .parse: return "数据解析失败"
        case .unsupported: return "该站点类型暂不支持"
        }
    }
}

// MARK: - 网络

enum HTTP {

    static let userAgent = "Mozilla/5.0 (iPad; CPU OS 16_6 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/16.6 Mobile/15E148 Safari/604.1"

    static func data(_ url: URL, timeout: TimeInterval = 20) async throws -> Data {
        var request = URLRequest(url: url)
        request.timeoutInterval = timeout
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("text/html,application/json,*/*", forHTTPHeaderField: "Accept")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw ClientError.http(http.statusCode)
        }
        return data
    }

    static func text(_ url: URL, encoding: String.Encoding = .utf8) async throws -> String {
        let data = try await self.data(url)
        if let text = String(data: data, encoding: encoding) { return text }
        if let text = String(data: data, encoding: .utf8) { return text }
        if let text = String(data: data, encoding: .init(rawValue: 0x80000632)) { return text }
        throw ClientError.parse
    }

    /// 把参数拼到接口地址上，同名参数会被替换
    static func url(_ api: String, _ params: [String: String]) -> URL? {
        let trimmed = api.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed) ?? trimmed
        guard var components = URLComponents(string: encoded) else { return nil }

        var items = components.queryItems ?? []
        for key in params.keys {
            items.removeAll { $0.name == key }
        }
        for (key, value) in params {
            items.append(URLQueryItem(name: key, value: value))
        }
        components.queryItems = items.isEmpty ? nil : items
        return components.url
    }
}

// MARK: - JSON 便捷读取

typealias JSONObject = [String: Any]

enum JSONHelp {

    static func object(_ data: Data) -> JSONObject? {
        if let object = try? JSONSerialization.jsonObject(with: data) as? JSONObject {
            return object
        }
        // 部分接口返回里带 BOM 或前后杂字符，做一次裁剪再试
        guard var text = String(data: data, encoding: .utf8) else { return nil }
        if let start = text.firstIndex(of: "{"), let end = text.lastIndex(of: "}") {
            text = String(text[start...end])
            if let cut = text.data(using: .utf8),
               let object = try? JSONSerialization.jsonObject(with: cut) as? JSONObject {
                return object
            }
        }
        return nil
    }

    static func array(_ any: Any?) -> [JSONObject] {
        if let list = any as? [JSONObject] { return list }
        if let list = any as? [Any] {
            return list.compactMap { $0 as? JSONObject }
        }
        return []
    }

    /// 兼容 {"list": [...]} 与 {"data": {"list": [...]}}
    static func list(_ root: JSONObject) -> [JSONObject] {
        if let list = root["list"] as? [Any], !list.isEmpty {
            return array(list)
        }
        if let data = root["data"] as? JSONObject {
            if let list = data["list"] as? [Any] {
                return array(list)
            }
        }
        return []
    }
}

// MARK: - 极简 XML 树

final class XMLNode {
    var name: String
    var attributes: [String: String]
    var children: [XMLNode] = []
    var text: String = ""

    init(name: String, attributes: [String: String] = [:]) {
        self.name = name
        self.attributes = attributes
    }

    func all(_ name: String) -> [XMLNode] {
        children.filter { $0.name == name }
    }

    func first(_ name: String) -> XMLNode? {
        children.first { $0.name == name }
    }

    func value(_ name: String) -> String {
        (first(name)?.text ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

final class XMLTreeParser: NSObject, XMLParserDelegate {

    private(set) var root: XMLNode?
    private var stack: [XMLNode] = []
    private var buffer: String = ""

    static func parse(_ data: Data) -> XMLNode? {
        let builder = XMLTreeParser()
        let parser = XMLParser(data: data)
        parser.delegate = builder
        parser.shouldProcessNamespaces = false
        parser.parse()
        return builder.root
    }

    func parser(_ parser: XMLParser, didStartElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?,
                attributes attributeDict: [String: String] = [:]) {
        let node = XMLNode(name: elementName, attributes: attributeDict)
        if let parent = stack.last {
            parent.children.append(node)
        } else {
            root = node
        }
        stack.append(node)
        buffer = ""
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        buffer += string
    }

    func parser(_ parser: XMLParser, didEndElement elementName: String,
                namespaceURI: String?, qualifiedName qName: String?) {
        guard let node = stack.last else { return }
        node.text = (node.text + buffer).trimmingCharacters(in: .whitespacesAndNewlines)
        buffer = ""
        stack.removeLast()
    }
}