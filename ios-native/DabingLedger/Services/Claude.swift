import Foundation
import Security

/// API Key 只存在钥匙串里。
enum Keychain {
    private static let query: [String: Any] = [
        kSecClass as String: kSecClassGenericPassword,
        kSecAttrService as String: "anthropic",
        kSecAttrAccount as String: "api-key",
    ]
    static var apiKey: String? {
        var q = query
        q[kSecReturnData as String] = true
        var out: AnyObject?
        guard SecItemCopyMatching(q as CFDictionary, &out) == errSecSuccess, let data = out as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }
    static func save(_ key: String) {
        SecItemDelete(query as CFDictionary)
        let trimmed = key.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        var q = query
        q[kSecValueData as String] = Data(trimmed.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        SecItemAdd(q as CFDictionary, nil)
    }
}

typealias JSON = [String: Any]

enum Claude {
    static let model = "claude-haiku-5-5"
    static var configured: Bool { Keychain.apiKey != nil }

    static func send(_ body: JSON, timeout: TimeInterval = 60) async throws -> JSON {
        guard let key = Keychain.apiKey else { throw AppError("还没配置 Claude API Key，请到设置里填写。") }
        var request = URLRequest(url: URL(string: "https://api.anthropic.com/v1/messages")!)
        request.httpMethod = "POST"
        request.timeoutInterval = timeout
        request.setValue(key, forHTTPHeaderField: "x-api-key")
        request.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        request.setValue("application/json", forHTTPHeaderField: "content-type")
        var payload = body
        payload["model"] = model
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let data: Data, response: URLResponse
        do { (data, response) = try await URLSession.shared.data(for: request) }
        catch { throw AppError("连不上 Claude，检查一下网络。") }
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        let json = (try? JSONSerialization.jsonObject(with: data)) as? JSON ?? [:]
        switch status {
        case 200: return json
        case 401: throw AppError("API Key 不对，请到设置里检查。")
        case 403: throw AppError("这个 API Key 没有权限使用这个模型。")
        case 429: throw AppError("请求太频繁了，稍等一下再试。")
        case 400: throw AppError("请求有问题：\((json["error"] as? JSON)?["message"] as? String ?? "")")
        default: throw AppError("Claude 出错了（\(status)），稍后再试。")
        }
    }

    /// 强制调用一个 strict 工具，返回它的参数。
    static func extract(tool: JSON, content: [JSON], maxTokens: Int) async throws -> JSON {
        let response = try await send([
            "max_tokens": maxTokens,
            "tools": [tool],
            "tool_choice": ["type": "tool", "name": tool["name"] as! String],
            "messages": [["role": "user", "content": content]],
        ], timeout: 180)
        let stop = response["stop_reason"] as? String
        if stop == "refusal" { throw AppError("这张图片识别不了，换一张试试。") }
        if stop == "max_tokens" { throw AppError("内容太长了，没读完。请分批导入。") }
        let blocks = response["content"] as? [JSON] ?? []
        guard let input = blocks.first(where: { $0["type"] as? String == "tool_use" })?["input"] as? JSON else {
            throw AppError("没有拿到识别结果，再试一次。")
        }
        return input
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
