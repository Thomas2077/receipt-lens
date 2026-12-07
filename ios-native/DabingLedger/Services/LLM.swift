import Foundation
import Security

typealias JSON = [String: Any]

/// 可选的模型服务商。除了 Claude，其他都走「OpenAI 兼容接口」。
enum Provider: String, CaseIterable, Identifiable {
    case claude, openai, gemini, deepseek, custom
    var id: String { rawValue }
    var name: String {
        switch self {
        case .claude: "Claude"
        case .openai: "OpenAI"
        case .gemini: "Gemini"
        case .deepseek: "DeepSeek"
        case .custom: "自定义"
        }
    }

    static var current: Provider {
        get { Provider(rawValue: UserDefaults.standard.string(forKey: "llmProvider") ?? "") ?? .claude }
        set { UserDefaults.standard.set(newValue.rawValue, forKey: "llmProvider") }
    }

    /// 只接受 https，Key 不走明文网络。
    var baseURL: URL? {
        let text: String
        switch self {
        case .claude: text = "https://api.anthropic.com/v1"
        case .openai: text = "https://api.openai.com/v1"
        case .gemini: text = "https://generativelanguage.googleapis.com/v1beta/openai"
        case .deepseek: text = "https://api.deepseek.com/v1"
        case .custom: text = customBase.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        guard let url = URL(string: text), url.scheme == "https", url.host() != nil else { return nil }
        return url
    }

    var customBase: String { UserDefaults.standard.string(forKey: "llmBaseURL") ?? "" }

    var model: String {
        let saved = UserDefaults.standard.string(forKey: "llmModel.\(rawValue)") ?? ""
        return saved.isEmpty && self == .claude ? "claude-haiku-5-5" : saved
    }
    func setModel(_ value: String) {
        UserDefaults.standard.set(value.trimmingCharacters(in: .whitespacesAndNewlines), forKey: "llmModel.\(rawValue)")
    }

    // MARK: Key（只存在钥匙串里，每个服务商一份）

    private var query: [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: "anthropic",
            // Claude 沿用旧的账户名，已经保存的 Key 不用重填。
            kSecAttrAccount as String: self == .claude ? "api-key" : "api-key-\(rawValue)",
        ]
    }
    var apiKey: String? {
        var q = query
        q[kSecReturnData as String] = true
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
    func saveKey(_ key: String) {
        SecItemDelete(query as CFDictionary)
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var q = query
        q[kSecValueData as String] = Data(trimmed.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }
}

/// App 内部统一用 Claude Messages 的格式；别的服务商在这里来回转换。
enum LLM {
    static var configured: Bool {
        let p = Provider.current
        return p.apiKey != nil && !p.model.isEmpty && p.baseURL != nil && consented(p)
    }

    /// 用户同意过把账目内容发给这个服务器。按域名记，换了自定义地址要重新问。
    static func consented(_ p: Provider) -> Bool {
        UserDefaults.standard.bool(forKey: consentKey(p))
    }
    static func consent(_ p: Provider) {
        UserDefaults.standard.set(true, forKey: consentKey(p))
    }
    private static func consentKey(_ p: Provider) -> String { "llmConsent.\(p.baseURL?.host() ?? "")" }

    static func send(_ body: JSON, timeout: TimeInterval = 60) async throws -> JSON {
        let provider = Provider.current
        guard configured else { throw AppError("还没配置好模型，请到设置里填 API Key、选择模型，并同意发送数据。") }
        var payload = provider == .claude ? body : OpenAIFormat.request(body, provider: provider)
        payload["model"] = provider.model
        // 只有较新的 Claude 模型认识 effort。
        if provider == .claude && provider.model.hasPrefix("claude-haiku-4") { payload["output_config"] = nil }
        let path = provider == .claude ? "messages" : "chat/completions"
        let json = try await call(provider, path: path, body: payload, timeout: timeout)
        return provider == .claude ? json : try OpenAIFormat.response(json)
    }

    /// 这个 Key 能用的模型。
    static func models(_ provider: Provider) async throws -> [String] {
        let json = try await call(provider, path: "models", query: provider == .claude ? "limit=100" : nil, body: nil, timeout: 30)
        let ids = (json["data"] as? [JSON] ?? []).compactMap { $0["id"] as? String }
            .map { $0.hasPrefix("models/") ? String($0.dropFirst(7)) : $0 }
        guard !ids.isEmpty else { throw AppError("没有拿到模型列表，请手动填写模型名。") }
        return ids.sorted()
    }

    private static func call(_ provider: Provider, path: String, query: String? = nil, body: JSON?, timeout: TimeInterval) async throws -> JSON {
        guard let key = provider.apiKey else { throw AppError("请先保存 \(provider.name) 的 API Key。") }
        guard var url = provider.baseURL?.appending(path: path) else { throw AppError("接口地址要以 https:// 开头。") }
        if let query { url = URL(string: url.absoluteString + "?" + query) ?? url }
        var request = URLRequest(url: url)
        request.timeoutInterval = timeout
        if provider == .claude {
            request.setValue(key, forHTTPHeaderField: "x-api-key")
            request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        } else {
            request.setValue("Bearer \(key)", forHTTPHeaderField: "authorization")
        }
        if let body {
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "content-type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }
        let data: Data, response: URLResponse
        do { (data, response) = try await URLSession.shared.data(for: request) }
        catch { throw AppError("连不上 \(provider.name)，检查一下网络。") }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let object = try? JSONSerialization.jsonObject(with: data)
        // Gemini 的错误有时包在数组里。
        let json = object as? JSON ?? (object as? [JSON])?.first ?? [:]
        let detail = (json["error"] as? JSON)?["message"] as? String ?? ""
        switch status {
        case 200: return json
        case 401: throw AppError("API Key 不对，请到设置里检查。")
        case 403: throw AppError("这个 API Key 没有权限使用这个模型。")
        case 404: throw AppError("找不到这个模型或接口地址，请到设置里检查。\(detail)")
        case 429: throw AppError("请求太频繁或额度不够，稍后再试。")
        case 400: throw AppError("请求有问题：\(detail)")
        default: throw AppError("\(provider.name) 出错了（\(status)），稍后再试。")
        }
    }

    /// 让模型调用一个 strict 工具，返回它的参数。
    static func extract(tool: JSON, content: [JSON], maxTokens: Int) async throws -> JSON {
        let name = tool["name"] as! String
        // 较大的 Claude 模型不接受强制调用工具，只能靠提示词。
        let force = Provider.current != .claude || Provider.current.model.contains("haiku")
        let response = try await send([
            "max_tokens": maxTokens,
            "tools": [tool],
            "tool_choice": force ? ["type": "tool", "name": name] : ["type": "auto"],
            "messages": [["role": "user", "content": content]],
        ], timeout: 180)
        let stop = response["stop_reason"] as? String
        if stop == "refusal" { throw AppError("这张图片识别不了，换一张试试。") }
        if stop == "max_tokens" { throw AppError("内容太长了，没读完。请分批导入。") }
        let blocks = response["content"] as? [JSON] ?? []
        guard let input = blocks.first(where: { $0["type"] as? String == "tool_use" })?["input"] as? JSON else {
            throw AppError("没有拿到识别结果，再试一次，或换一个模型。")
        }
        return input
    }
}

private enum OpenAIFormat {
    static func request(_ body: JSON, provider: Provider) -> JSON {
        var messages: [JSON] = []
        if let system = body["system"] as? String { messages.append(["role": "system", "content": system]) }
        for message in body["messages"] as? [JSON] ?? [] {
            messages += convert(message)
        }
        var out: JSON = ["messages": messages]
        if let tools = body["tools"] as? [JSON] {
            out["tools"] = tools.map { t in
                ["type": "function", "function": [
                    "name": t["name"] ?? "", "description": t["description"] ?? "", "parameters": t["input_schema"] ?? [:] as JSON,
                ] as JSON] as JSON
            }
        }
        if let choice = body["tool_choice"] as? JSON, choice["type"] as? String == "tool" {
            out["tool_choice"] = ["type": "function", "function": ["name": choice["name"] ?? ""]] as JSON
        }
        if let max = body["max_tokens"] as? Int {
            if provider == .openai { out["max_completion_tokens"] = max }
            else { out["max_tokens"] = provider == .deepseek ? min(max, 8000) : max }
        }
        return out
    }

    private static func convert(_ message: JSON) -> [JSON] {
        let role = message["role"] as? String ?? "user"
        guard let blocks = message["content"] as? [JSON] else { return [message] }
        if role == "assistant" {
            // 原样发回服务商给的消息：有些模型要求带回自己的附加字段。
            if let raw = blocks.compactMap({ $0["raw"] as? JSON }).first { return [raw] }
            return [["role": role, "content": blocks.compactMap { $0["text"] as? String }.joined()]]
        }
        var results: [JSON] = []
        var parts: [JSON] = []
        for block in blocks {
            switch block["type"] as? String {
            case "tool_result":
                results.append(["role": "tool", "tool_call_id": block["tool_use_id"] ?? "", "content": block["content"] ?? ""])
            case "image":
                let source = block["source"] as? JSON ?? [:]
                let url = "data:\(source["media_type"] as? String ?? "image/jpeg");base64,\(source["data"] as? String ?? "")"
                parts.append(["type": "image_url", "image_url": ["url": url]])
            default:
                parts.append(["type": "text", "text": block["text"] ?? ""])
            }
        }
        return results + (parts.isEmpty ? [] : [["role": role, "content": parts]])
    }

    static func response(_ json: JSON) throws -> JSON {
        guard let choice = (json["choices"] as? [JSON])?.first, let message = choice["message"] as? JSON else {
            throw AppError("没有拿到模型的回答，再试一次。")
        }
        var content: [JSON] = []
        if let text = message["content"] as? String { content.append(["type": "text", "text": text, "raw": message]) }
        let calls = message["tool_calls"] as? [JSON] ?? []
        for call in calls {
            let function = call["function"] as? JSON ?? [:]
            let arguments = Data((function["arguments"] as? String ?? "").utf8)
            guard let input = (try? JSONSerialization.jsonObject(with: arguments)) as? JSON else {
                if choice["finish_reason"] as? String == "length" { return ["stop_reason": "max_tokens", "content": [JSON]()] }
                throw AppError("模型返回的内容读不懂，换一个模型试试。")
            }
            content.append(["type": "tool_use", "id": call["id"] ?? "", "name": function["name"] ?? "", "input": input, "raw": message])
        }
        let stop: String
        switch choice["finish_reason"] as? String {
        case "length": stop = "max_tokens"
        case "content_filter": stop = "refusal"
        default: stop = calls.isEmpty ? "end_turn" : "tool_use"
        }
        return ["stop_reason": stop, "content": content]
    }
}

// MARK: - JSON Schema 小工具

func field(_ type: String, _ description: String? = nil, values: [String]? = nil) -> JSON {
    var out: JSON = ["type": type]
    out["description"] = description
    out["enum"] = values
    return out
}
func object(_ properties: JSON, required: [String]? = nil) -> JSON {
    ["type": "object", "additionalProperties": false, "properties": properties, "required": required ?? Array(properties.keys)]
}
