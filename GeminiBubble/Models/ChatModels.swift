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
            id: "gemini-2.5-flash",
            displayName: "Gemini 2.5 Flash",
            subtitle: "Nhanh, thông minh, phù hợp dùng hàng ngày (Khuyên dùng)"
        ),
        GeminiModelOption(
            id: "gemini-2.5-pro",
            displayName: "Gemini 2.5 Pro",
            subtitle: "Suy luận sâu cho câu hỏi phức tạp & lập trình"
        ),
        GeminiModelOption(
            id: "gemini-2.0-flash",
            displayName: "Gemini 2.0 Flash",
            subtitle: "Phản hồi siêu nhanh, ổn định"
        )
    ]
}
