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
    private let stateLock = NSLock()
    private var streamingDeniedKey: String?

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 90
        config.timeoutIntervalForResource = 180
        self.session = URLSession(configuration: config)
    }

    // MARK: - Non-streaming (Shortcuts / AppIntents)

    func generateReply(
        messages: [ChatMessage],
        apiKey: String,
        model: String,
        systemPrompt: String,
        enableGoogleSearch: Bool = true
    ) async throws -> String {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else {
            throw GeminiError.missingAPIKey
        }

        let modelName = normalizedModelName(model)
        let contents = buildContents(from: messages)
        let systemInstruction = buildSystemInstruction(from: systemPrompt)

        return try await executeNonStreamingWithFallbacks(
            modelName: modelName,
            apiKey: trimmedKey,
            systemInstruction: systemInstruction,
            contents: contents,
            enableGoogleSearch: enableGoogleSearch
        )
    }

    // MARK: - Streaming SSE (Chat & Floating Bubble)

    func streamReply(
        messages: [ChatMessage],
        apiKey: String,
        model: String,
        systemPrompt: String,
        enableGoogleSearch: Bool = true,
        useStreaming: Bool = false,
        onPartial: @escaping @MainActor (String) -> Void
    ) async throws -> String {
        let trimmedKey = apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedKey.isEmpty else {
            throw GeminiError.missingAPIKey
        }

        let modelName = normalizedModelName(model)
        let contents = buildContents(from: messages)
        let systemInstruction = buildSystemInstruction(from: systemPrompt)

        if !useStreaming || isStreamingDenied(for: trimmedKey) {
            let reply = try await executeNonStreamingWithFallbacks(
                modelName: modelName,
                apiKey: trimmedKey,
                systemInstruction: systemInstruction,
                contents: contents,
                enableGoogleSearch: enableGoogleSearch
            )
            await onPartial(reply)
            return reply
        }

        let url = try buildURL(modelName: modelName, streaming: true)

        do {
            return try await performStreamRequest(
                url: url,
                modelName: modelName,
                apiKey: trimmedKey,
                systemInstruction: systemInstruction,
                contents: contents,
                useGoogleSearch: enableGoogleSearch,
                onPartial: onPartial
            )
        } catch let GeminiError.apiError(streamError) {
            let lowerError = streamError.lowercased()
            let isPermissionIssue = lowerError.contains("permission") || lowerError.contains("denied") || lowerError.contains("403")

            if isPermissionIssue {
                markStreamingDenied(for: trimmedKey)
            }

            let reply = try await executeNonStreamingWithFallbacks(
                modelName: modelName,
                apiKey: trimmedKey,
                systemInstruction: systemInstruction,
                contents: contents,
                enableGoogleSearch: enableGoogleSearch
            )
            await onPartial(reply)
            return reply
        }
    }

    private func isStreamingDenied(for key: String) -> Bool {
        stateLock.lock()
        defer { stateLock.unlock() }
        return streamingDeniedKey == key
    }

    private func markStreamingDenied(for key: String) {
        stateLock.lock()
        defer { stateLock.unlock() }
        streamingDeniedKey = key
    }

    private func executeNonStreamingWithFallbacks(
        modelName: String,
        apiKey: String,
        systemInstruction: GeminiContent,
        contents: [GeminiContent],
        enableGoogleSearch: Bool
    ) async throws -> String {
        let headerURL = try buildURL(modelName: modelName, streaming: false)
        do {
            return try await performRequest(
                url: headerURL,
                modelName: modelName,
                apiKey: apiKey,
                sendKeyInHeader: true,
                systemInstruction: systemInstruction,
                contents: contents,
                useGoogleSearch: enableGoogleSearch
            )
        } catch GeminiError.apiError where enableGoogleSearch {
            // Retry without Google Search tool first
            do {
                return try await performRequest(
                    url: headerURL,
                    modelName: modelName,
                    apiKey: apiKey,
                    sendKeyInHeader: true,
                    systemInstruction: systemInstruction,
                    contents: contents,
                    useGoogleSearch: false
                )
            } catch let GeminiError.apiError(noSearchErr) where noSearchErr.lowercased().contains("permission") || noSearchErr.contains("403") {
                // Final fallback: pass API key as query parameter (?key=...)
                let queryURL = try buildURL(modelName: modelName, streaming: false, queryAPIKey: apiKey)
                return try await performRequest(
                    url: queryURL,
                    modelName: modelName,
                    apiKey: apiKey,
                    sendKeyInHeader: false,
                    systemInstruction: systemInstruction,
                    contents: contents,
                    useGoogleSearch: false
                )
            }
        } catch let GeminiError.apiError(errMsg) where errMsg.lowercased().contains("permission") || errMsg.contains("403") {
            let queryURL = try buildURL(modelName: modelName, streaming: false, queryAPIKey: apiKey)
            return try await performRequest(
                url: queryURL,
                modelName: modelName,
                apiKey: apiKey,
                sendKeyInHeader: false,
                systemInstruction: systemInstruction,
                contents: contents,
                useGoogleSearch: false
            )
        }
    }

    // MARK: - Helpers

    private func normalizedModelName(_ model: String) -> String {
        let trimmed = model.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "gemini-3.5-flash-lite" : trimmed
    }

    private func buildURL(modelName: String, streaming: Bool, queryAPIKey: String? = nil) throws -> URL {
        guard let encodedModel = modelName.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            throw GeminiError.invalidURL
        }
        let endpoint = streaming ? "streamGenerateContent?alt=sse" : "generateContent"
        var urlString = "https://generativelanguage.googleapis.com/v1beta/models/\(encodedModel):\(endpoint)"
        if let queryAPIKey,
           let encodedKey = queryAPIKey.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) {
            let separator = urlString.contains("?") ? "&" : "?"
            urlString += "\(separator)key=\(encodedKey)"
        }
        guard let url = URL(string: urlString) else {
            throw GeminiError.invalidURL
        }
        return url
    }

    private func buildSystemInstruction(from systemPrompt: String) -> GeminiContent {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "vi_VN")
        formatter.timeZone = TimeZone.current
        formatter.dateFormat = "EEEE, dd/MM/yyyy HH:mm (ZZZZ)"
        let currentDateText = "Thời gian hiện tại trên thiết bị của người dùng là: \(formatter.string(from: Date()))."

        let trimmedSystem = systemPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
        let fullSystemPrompt = trimmedSystem.isEmpty
            ? currentDateText
            : "\(trimmedSystem)\n\n\(currentDateText)"
        return GeminiContent(role: nil, parts: [GeminiPart(text: fullSystemPrompt)])
    }

    private func buildContents(from messages: [ChatMessage]) -> [GeminiContent] {
        let validMessages = messages.filter { !$0.isError }
        var result: [GeminiContent] = []

        for msg in validMessages {
            var parts: [GeminiPart] = []

            if let imageData = msg.imageData {
                parts.append(
                    GeminiPart(
                        mimeType: "image/jpeg",
                        base64Data: imageData.base64EncodedString()
                    )
                )
            }

            if let attachments = msg.attachments {
                for attachment in attachments {
                    if attachment.isPDF || attachment.isImage {
                        parts.append(
                            GeminiPart(
                                mimeType: attachment.mimeType,
                                base64Data: attachment.data.base64EncodedString()
                            )
                        )
                    } else if let textContent = String(data: attachment.data, encoding: .utf8) {
                        let limited = textContent.count > 120_000
                            ? String(textContent.prefix(120_000)) + "\n...(đã cắt bớt do tệp quá dài)"
                            : textContent
                        parts.append(
                            GeminiPart(text: "Tệp đính kèm `\(attachment.fileName)`:\n```\n\(limited)\n```")
                        )
                    } else {
                        parts.append(
                            GeminiPart(
                                mimeType: attachment.mimeType,
                                base64Data: attachment.data.base64EncodedString()
                            )
                        )
                    }
                }
            }

            let trimmedText = msg.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmedText.isEmpty {
                parts.append(GeminiPart(text: trimmedText))
            } else if !parts.isEmpty {
                parts.append(
                    GeminiPart(text: "Hãy phân tích, đọc hiểu và trả lời chi tiết nội dung hình ảnh/tệp đính kèm này bằng tiếng Việt.")
                )
            }

            guard !parts.isEmpty else { continue }

            // Coalesce consecutive turns with the same role (e.g. retries after failed requests)
            if let last = result.last, last.role == msg.role.rawValue {
                result[result.count - 1] = GeminiContent(role: msg.role.rawValue, parts: last.parts + parts)
            } else {
                result.append(GeminiContent(role: msg.role.rawValue, parts: parts))
            }
        }

        // Ensure conversation starts with a user turn
        while result.first?.role == ChatRole.model.rawValue {
            result.removeFirst()
        }

        return result
    }

    private func performRequest(
        url: URL,
        modelName: String,
        apiKey: String,
        sendKeyInHeader: Bool,
        systemInstruction: GeminiContent,
        contents: [GeminiContent],
        useGoogleSearch: Bool
    ) async throws -> String {
        let requestBody = GeminiGenerateRequest(
            systemInstruction: systemInstruction,
            contents: contents,
            tools: useGoogleSearch ? [GeminiTool(googleSearch: EmptyObject())] : nil
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        if sendKeyInHeader {
            request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        }
        request.httpBody = try JSONEncoder().encode(requestBody)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch is CancellationError {
            throw CancellationError()
        } catch let urlError as URLError where urlError.code == .cancelled {
            throw CancellationError()
        } catch {
            throw GeminiError.networkError(error)
        }

        if let httpResponse = response as? HTTPURLResponse,
           !(200...299).contains(httpResponse.statusCode) {
            if let errorEnvelope = try? JSONDecoder().decode(GeminiErrorEnvelope.self, from: data) {
                throw GeminiError.apiError("[\(httpResponse.statusCode) | \(modelName) | generateContent] \(errorEnvelope.error.message)")
            }
            let rawText = String(data: data, encoding: .utf8) ?? "HTTP \(httpResponse.statusCode)"
            throw GeminiError.apiError("[\(httpResponse.statusCode) | \(modelName) | generateContent] \(rawText)")
        }

        let decoded = try JSONDecoder().decode(GeminiGenerateResponse.self, from: data)
        let firstCandidate = decoded.candidates?.first
        let replyText = firstCandidate?
            .content?
            .parts?
            .compactMap { $0.text }
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard let replyText, !replyText.isEmpty else {
            throw GeminiError.emptyResponse
        }

        let sources = extractSources(from: [firstCandidate?.groundingMetadata])
        return appendSources(sources, to: replyText)
    }

    private func performStreamRequest(
        url: URL,
        modelName: String,
        apiKey: String,
        systemInstruction: GeminiContent,
        contents: [GeminiContent],
        useGoogleSearch: Bool,
        onPartial: @escaping @MainActor (String) -> Void
    ) async throws -> String {
        let requestBody = GeminiGenerateRequest(
            systemInstruction: systemInstruction,
            contents: contents,
            tools: useGoogleSearch ? [GeminiTool(googleSearch: EmptyObject())] : nil
        )

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
        request.httpBody = try JSONEncoder().encode(requestBody)

        let bytes: URLSession.AsyncBytes
        let response: URLResponse
        do {
            (bytes, response) = try await session.bytes(for: request)
        } catch is CancellationError {
            throw CancellationError()
        } catch let urlError as URLError where urlError.code == .cancelled {
            throw CancellationError()
        } catch {
            throw GeminiError.networkError(error)
        }

        if let httpResponse = response as? HTTPURLResponse,
           !(200...299).contains(httpResponse.statusCode) {
            var errorData = Data()
            for try await byte in bytes {
                errorData.append(byte)
                if errorData.count >= 16_384 { break }
            }
            if let errorEnvelope = try? JSONDecoder().decode(GeminiErrorEnvelope.self, from: errorData) {
                throw GeminiError.apiError("[\(httpResponse.statusCode) | \(modelName) | stream] \(errorEnvelope.error.message)")
            }
            let rawText = String(data: errorData, encoding: .utf8) ?? "HTTP \(httpResponse.statusCode)"
            throw GeminiError.apiError("[\(httpResponse.statusCode) | \(modelName) | stream] \(rawText)")
        }

        var accumulatedText = ""
        var metadataList: [GeminiGroundingMetadata?] = []

        do {
            for try await line in bytes.lines {
                try Task.checkCancellation()

                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                guard trimmed.hasPrefix("data:") else { continue }

                let jsonPayload = String(trimmed.dropFirst(5)).trimmingCharacters(in: .whitespaces)
                guard !jsonPayload.isEmpty, jsonPayload != "[DONE]",
                      let data = jsonPayload.data(using: .utf8),
                      let decoded = try? JSONDecoder().decode(GeminiGenerateResponse.self, from: data) else {
                    continue
                }

                if let candidate = decoded.candidates?.first {
                    if let metadata = candidate.groundingMetadata {
                        metadataList.append(metadata)
                    }
                    if let chunkText = candidate.content?.parts?.compactMap({ $0.text }).joined(),
                       !chunkText.isEmpty {
                        accumulatedText += chunkText
                        await onPartial(accumulatedText)
                    }
                }
            }
        } catch is CancellationError {
            throw CancellationError()
        } catch let urlError as URLError where urlError.code == .cancelled {
            throw CancellationError()
        } catch {
            if accumulatedText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                throw GeminiError.networkError(error)
            }
        }

        let trimmedReply = accumulatedText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedReply.isEmpty else {
            throw GeminiError.emptyResponse
        }

        let sources = extractSources(from: metadataList)
        let finalReply = appendSources(sources, to: trimmedReply)
        if finalReply != accumulatedText {
            await onPartial(finalReply)
        }
        return finalReply
    }

    private func extractSources(from metadataList: [GeminiGroundingMetadata?]) -> [(title: String, uri: String)] {
        var seen = Set<String>()
        var result: [(title: String, uri: String)] = []

        for metadata in metadataList {
            guard let chunks = metadata?.groundingChunks else { continue }
            for chunk in chunks {
                guard let uri = chunk.web?.uri, !uri.isEmpty, !seen.contains(uri) else { continue }
                seen.insert(uri)
                let rawTitle = chunk.web?.title?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                let title = rawTitle.isEmpty ? uri : rawTitle
                result.append((title: title, uri: uri))
                if result.count >= 4 { return result }
            }
        }
        return result
    }

    private func appendSources(_ sources: [(title: String, uri: String)], to text: String) -> String {
        guard !sources.isEmpty else { return text }
        let sourcesBlock = sources
            .map { "• [\($0.title)](\($0.uri))" }
            .joined(separator: "\n")
        return "\(text)\n\n**Nguồn tham khảo:**\n\(sourcesBlock)"
    }
}

// MARK: - API Payloads

private struct GeminiGenerateRequest: Encodable {
    let systemInstruction: GeminiContent?
    let contents: [GeminiContent]
    let tools: [GeminiTool]?

    enum CodingKeys: String, CodingKey {
        case systemInstruction = "system_instruction"
        case contents
        case tools
    }
}

private struct GeminiTool: Encodable {
    let googleSearch: EmptyObject?

    enum CodingKeys: String, CodingKey {
        case googleSearch = "google_search"
    }
}

private struct EmptyObject: Encodable {}

private struct GeminiContent: Codable {
    let role: String?
    let parts: [GeminiPart]
}

private struct GeminiPart: Codable {
    let text: String?
    let inlineData: GeminiInlineData?

    enum CodingKeys: String, CodingKey {
        case text
        case inlineData = "inline_data"
    }

    init(text: String) {
        self.text = text
        self.inlineData = nil
    }

    init(mimeType: String, base64Data: String) {
        self.text = nil
        self.inlineData = GeminiInlineData(mimeType: mimeType, data: base64Data)
    }
}

private struct GeminiInlineData: Codable {
    let mimeType: String
    let data: String

    enum CodingKeys: String, CodingKey {
        case mimeType = "mime_type"
        case data
    }
}

private struct GeminiGenerateResponse: Decodable {
    let candidates: [GeminiCandidate]?
}

private struct GeminiCandidate: Decodable {
    let content: GeminiResponseContent?
    let groundingMetadata: GeminiGroundingMetadata?
}

private struct GeminiGroundingMetadata: Decodable {
    let groundingChunks: [GeminiGroundingChunk]?
}

private struct GeminiGroundingChunk: Decodable {
    let web: GeminiWebSource?
}

private struct GeminiWebSource: Decodable {
    let uri: String?
    let title: String?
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
