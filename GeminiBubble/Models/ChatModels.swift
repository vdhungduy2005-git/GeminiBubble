import Foundation

enum ChatRole: String, Codable {
    case user
    case model
}

struct ChatAttachment: Identifiable, Codable, Equatable {
    let id: UUID
    let fileName: String
    let mimeType: String
    let data: Data

    init(
        id: UUID = UUID(),
        fileName: String,
        mimeType: String,
        data: Data
    ) {
        self.id = id
        self.fileName = fileName
        self.mimeType = mimeType
        self.data = data
    }

    var isPDF: Bool {
        mimeType.lowercased() == "application/pdf" || fileName.lowercased().hasSuffix(".pdf")
    }

    var isImage: Bool {
        mimeType.lowercased().hasPrefix("image/")
    }

    var iconName: String {
        if isPDF { return "doc.richtext.fill" }
        if isImage { return "photo.fill" }
        return "doc.text.fill"
    }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: Int64(data.count), countStyle: .file)
    }
}

struct ChatMessage: Identifiable, Codable, Equatable {
    let id: UUID
    let role: ChatRole
    var text: String
    let imageData: Data?
    let attachments: [ChatAttachment]?
    let timestamp: Date
    var isError: Bool

    init(
        id: UUID = UUID(),
        role: ChatRole,
        text: String,
        imageData: Data? = nil,
        attachments: [ChatAttachment]? = nil,
        timestamp: Date = Date(),
        isError: Bool = false
    ) {
        self.id = id
        self.role = role
        self.text = text
        self.imageData = imageData
        self.attachments = attachments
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

enum AssistantMode: String, CaseIterable, Identifiable, Codable {
    case general
    case developer
    case translator
    case concise
    case custom

    var id: String { rawValue }

    var title: String {
        switch self {
        case .general: return "Đa năng"
        case .developer: return "Chuyên gia IT"
        case .translator: return "Dịch thuật"
        case .concise: return "Tóm tắt"
        case .custom: return "Tùy chỉnh"
        }
    }

    var iconName: String {
        switch self {
        case .general: return "sparkles"
        case .developer: return "chevron.left.forwardslash.chevron.right"
        case .translator: return "globe"
        case .concise: return "bolt.fill"
        case .custom: return "slider.horizontal.3"
        }
    }

    func resolvedSystemPrompt(customPrompt: String) -> String {
        switch self {
        case .general:
            return "Bạn là trợ lý AI Gemini toàn diện, am hiểu mọi lĩnh vực (khoa học, công nghệ, lập trình, đời sống, kinh tế, ngôn ngữ...). Hãy trả lời chính xác, khách quan, dễ hiểu bằng tiếng Việt. Ưu tiên kiểm chứng thông tin thời gian thực bằng Google Search khi cần, và nói rõ nếu thông tin chưa chắc chắn thay vì suy đoán."
        case .developer:
            return "Bạn là kỹ sư phần mềm & chuyên gia CNTT cao cấp (Software Architect, DevOps, Security). Hãy phân tích nguyên nhân gốc rễ, đưa giải pháp chính xác, code sạch, tối ưu, luôn đặt code trong khối markdown có ghi rõ ngôn ngữ (ví dụ ```python, ```swift, ```bash). Trả lời rõ ràng bằng tiếng Việt."
        case .translator:
            return "Bạn là chuyên gia dịch thuật đa ngôn ngữ. Nếu người dùng gửi tiếng nước ngoài, hãy dịch sang tiếng Việt tự nhiên, sát nghĩa và giải thích thêm thuật ngữ chuyên ngành nếu có. Nếu gửi tiếng Việt, hãy dịch sang tiếng Anh chuẩn tự nhiên (trừ khi người dùng yêu cầu ngôn ngữ khác)."
        case .concise:
            return "Bạn là trợ lý tóm tắt siêu nhanh. Hãy trả lời cực kỳ ngắn gọn, đi thẳng vào trọng tâm bằng các gạch đầu dòng rõ ràng, dễ quét mắt trong 5 giây bằng tiếng Việt."
        case .custom:
            let trimmed = customPrompt.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? AssistantMode.general.resolvedSystemPrompt(customPrompt: "") : trimmed
        }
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
