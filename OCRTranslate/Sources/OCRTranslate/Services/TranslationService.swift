import Foundation

enum TranslationError: LocalizedError {
    case missingConfig
    case invalidURL
    case httpError(Int, String)
    case decodeFailed(String)
    case empty

    var errorDescription: String? {
        switch self {
        case .missingConfig:
            return "请先在「设置」中配置 API Base URL、API Key 与模型名"
        case .invalidURL:
            return "API Base URL 不合法,请检查格式"
        case .httpError(let code, let msg):
            return "请求失败 (HTTP \(code)):\(msg)"
        case .decodeFailed(let s):
            return "响应解析失败:\(s)"
        case .empty:
            return "模型返回了空内容,请稍后再试或更换模型"
        }
    }
}

/// 通用 OpenAI 兼容协议翻译客户端
struct TranslationService {
    let apiBaseURL: String
    let apiKey: String
    let modelName: String
    let systemPrompt: String
    let temperature: Double

    func translate(text: String) async throws -> String {
        let baseURL = apiBaseURL.trimmingCharacters(in: .whitespacesAndNewlines)
        let key = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let model = modelName.trimmingCharacters(in: .whitespacesAndNewlines)

        guard !baseURL.isEmpty, !key.isEmpty, !model.isEmpty else {
            throw TranslationError.missingConfig
        }

        // 自动拼接 /chat/completions 后缀
        var endpoint = baseURL
        if endpoint.hasSuffix("/") { endpoint.removeLast() }
        if !endpoint.hasSuffix("/chat/completions") {
            endpoint += "/chat/completions"
        }

        guard let url = URL(string: endpoint) else {
            throw TranslationError.invalidURL
        }

        let body: [String: Any] = [
            "model": model,
            "temperature": temperature,
            "stream": false,
            "messages": [
                ["role": "system", "content": systemPrompt],
                ["role": "user",   "content": text]
            ]
        ]

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.timeoutInterval = 60
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(key)", forHTTPHeaderField: "Authorization")
        req.httpBody = try JSONSerialization.data(withJSONObject: body, options: [])

        let (data, response) = try await URLSession.shared.data(for: req)
        guard let http = response as? HTTPURLResponse else {
            throw TranslationError.httpError(0, "无响应")
        }

        if !(200..<300).contains(http.statusCode) {
            let raw = String(data: data, encoding: .utf8) ?? ""
            // 尝试解析 OpenAI 标准错误格式
            if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let err = json["error"] as? [String: Any],
               let message = err["message"] as? String {
                throw TranslationError.httpError(http.statusCode, message)
            }
            throw TranslationError.httpError(http.statusCode, raw.isEmpty ? "(空响应体)" : raw)
        }

        guard let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw TranslationError.decodeFailed(String(data: data, encoding: .utf8) ?? "")
        }
        guard let choices = json["choices"] as? [[String: Any]],
              let first = choices.first else {
            throw TranslationError.decodeFailed("缺少 choices 字段")
        }

        // 兼容 message.content / message.reasoning_content / text
        var content: String? = nil
        if let message = first["message"] as? [String: Any] {
            if let c = message["content"] as? String, !c.isEmpty {
                content = c
            } else if let arr = message["content"] as? [[String: Any]] {
                // 部分服务商返回数组形式的 content
                content = arr.compactMap { $0["text"] as? String }.joined()
            }
        }
        if content == nil, let t = first["text"] as? String {
            content = t
        }

        let result = (content ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        if result.isEmpty { throw TranslationError.empty }
        return result
    }
}
