import Foundation

enum ChatRole: String, Codable {
    case user
    case model
}

struct ChatMessage: Identifiable, Codable, Equatable {
    let id: UUID
    let role: ChatRole
    let text: String
    let timestamp: Date
    let isError: Bool

    init(
        id: UUID = UUID(),
        role: ChatRole,
        text: String,
        timestamp: Date = Date(),
        isError: Bool = false
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.timestamp = timestamp
        self.isError = isError
    }
}

struct ChatSession: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var messages: [ChatMessage]
    var updatedAt: Date

    init(
        id: UUID = UUID(),
        title: String = "Cuộc trò chuyện mới",
        messages: [ChatMessage] = [],
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.title = title
        self.messages = messages
        self.updatedAt = updatedAt
    }
}

struct GeminiModelOption: Identifiable, Hashable {
    let id: String
    let displayName: String
    let subtitle: String

    static let presets: [GeminiModelOption] = [
        GeminiModelOption(
            id: "gemini-3.5-flash-lite",
            displayName: "Gemini 3.5 Flash Lite",
            subtitle: "Siêu nhanh, nhẹ, ít bị timeout (Khuyên dùng)"
        ),
        GeminiModelOption(
            id: "gemini-3.8-flash",
            displayName: "Gemini 3.8 Flash",
            subtitle: "Thông minh, cân bằng tốc độ & chất lượng"
        )
    ]
}
