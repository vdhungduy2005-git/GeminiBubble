import Foundation

enum GeminiError: LocalizedError {
    case missingAPIKey
    case invalidURL
    case emptyResponse
    case apiError(String)
    case networkError(Error)

    var errorDescription: String? {
        switch self {
        case .missingAPIKey:
            return "Chưa có Gemini API Key. Hãy vào Cài đặt để nhập API Key từ Google AI Studio."
        case .invalidURL:
            return "Tên model không hợp lệ."
        case .emptyResponse:
            return "Gemini không trả về nội dung nào."
        case .apiError(let message):
            return "Lỗi từ Gemini API: \(message)"
        case .networkError(let error):
            return "Lỗi kết nối mạng: \(error.localizedDescription)"
        }
    }
}

final class GeminiService {
    static let shared = GeminiService()

    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 90
        config.timeoutIntervalForResource = 120
        self.session = URLSession(configuration: config)
    }

    func generateReply(
        messages: [ChatMessage],
        apiKey: String,
        model: String,
        systemPrompt: String
    ) async throws -> String {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else {
            throw GeminiError.missingAPIKey
        }

        let trimmedModel = model.trimmingCharacters(in: .whitespacesAndNewlines)
        let modelName = trimmedModel.isEmpty ? "gemini-3.5-flash-lite" : trimmedModel

        guard let encodedModel = modelName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/\(encodedModel):generateContent") else {
            throw GeminiError.invalidURL
        }

        let validMessages = messages.filter { !$0.isError }
        let contents = validMessages.map { msg in
            GeminiContent(
                role: msg.role.rawValue,
                parts: [GeminiPart(text: msg.text)]
            )
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "vi_VN")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "EEEE, dd/MM/yyyy HH:mm (ZZZZ)"
        let currentDateText = "Thời gian hiện tại trên thiết bị của người dùng là: \(formatter.string(from: Date()))."

        let trimmedSystem = systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let fullSystemPrompt = trimmedSystem.isEmpty
            ? currentDateText
            : "\(trimmedSystem)\n\n\(currentDateText)"
        let systemInstruction = GeminiContent(role: nil, parts: [GeminiPart(text: fullSystemPrompt)])

        let requestBody = GeminiGenerateRequest(
            systemInstruction: systemInstruction,
            contents: contents
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(trimmedKey, forHTTPHeaderField: "x-goog-api-key")
        request.httpBody = try JSONEncoder().encode(requestBody)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw GeminiError.networkError(error)
        }

        if let httpResponse = response as? HTTPURLResponse,
           !(200...299).contains(httpResponse.statusCode) {
            if let errorEnvelope = try? JSONDecoder().decode(GeminiErrorEnvelope.self, from: data) {
                throw GeminiError.apiError(errorEnvelope.error.message)
            }
            let rawText = String(data: data, encoding: .utf8) ?? "HTTP \(httpResponse.statusCode)"
            throw GeminiError.apiError(rawText)
        }

        let decoded = try JSONDecoder().decode(GeminiGenerateResponse.self, from: data)
        let replyText = decoded.candidates?
            .first?
            .content?
            .parts?
            .compactMap { $0.text }
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let replyText, !replyText.isEmpty else {
            throw GeminiError.emptyResponse
        }

        return replyText
    }
}

// MARK: - API Payloads

private struct GeminiGenerateRequest: Encodable {
    let systemInstruction: GeminiContent?
    let contents: [GeminiContent]

    enum CodingKeys: String, CodingKey {
        case systemInstruction = "system_instruction"
        case contents
    }
}

private struct GeminiContent: Codable {
    let role: String?
    let parts: [GeminiPart]
}

private struct GeminiPart: Codable {
    let text: String?
}

private struct GeminiGenerateResponse: Decodable {
    let candidates: [GeminiCandidate]?
}

private struct GeminiCandidate: Decodable {
    let content: GeminiResponseContent?
}

private struct GeminiResponseContent: Decodable {
    let parts: [GeminiPart]?
}

private struct GeminiErrorEnvelope: Decodable {
    let error: GeminiAPIErrorDetail
}

private struct GeminiAPIErrorDetail: Decodable {
    let message: String
}
