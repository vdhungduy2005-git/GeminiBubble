import AppIntents
import Foundation
import UIKit

private enum GeminiIntentRunner {
    static func run(question: String, imageData: Data?) async -> String {
        let apiKey = KeychainStore.loadAPIKey()
        guard !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return "Chưa có Gemini API Key. Hãy mở app Gemini Bubble → Cài đặt để nhập API Key trước."
        }

        let model = UserDefaults.standard.string(forKey: AppSettingsKeys.selectedModel) ?? "gemini-3.5-flash-lite"
        let modeRaw = UserDefaults.standard.string(forKey: AppSettingsKeys.assistantMode) ?? AssistantMode.general.rawValue
        let mode = AssistantMode(rawValue: modeRaw) ?? .general
        let customPrompt = UserDefaults.standard.string(forKey: AppSettingsKeys.systemPrompt) ?? ""
        let systemPrompt = mode.resolvedSystemPrompt(customPrompt: customPrompt)

        let shouldAutoCopy: Bool
        if UserDefaults.standard.object(forKey: AppSettingsKeys.autoCopyShortcutReply) == nil {
            shouldAutoCopy = true
        } else {
            shouldAutoCopy = UserDefaults.standard.bool(forKey: AppSettingsKeys.autoCopyShortcutReply)
        }

        let enableGoogleSearch: Bool
        if UserDefaults.standard.object(forKey: AppSettingsKeys.enableGoogleSearch) == nil {
            enableGoogleSearch = true
        } else {
            enableGoogleSearch = UserDefaults.standard.bool(forKey: AppSettingsKeys.enableGoogleSearch)
        }

        let compressedImageData: Data? = imageData.map { ImageUtils.compressDataForGemini($0) }

        do {
            let reply = try await GeminiService.shared.generateReply(
                messages: [ChatMessage(role: .user, text: question, imageData: compressedImageData)],
                apiKey: apiKey,
                model: model,
                systemPrompt: systemPrompt,
                enableGoogleSearch: enableGoogleSearch
            )

            if shouldAutoCopy {
                await MainActor.run {
                    UIPasteboard.general.string = reply
                }
            }

            return reply
        } catch {
            return error.localizedDescription
        }
    }
}

struct AskGeminiIntent: AppIntent {
    static var title: LocalizedStringResource = "Hỏi Gemini"
    static var description = IntentDescription(
        "Gọi nhanh trợ lý AI Gemini bằng chữ (và tùy chọn kèm hình ảnh) từ bất kỳ ứng dụng nào."
    )
    static var openAppWhenRun: Bool = false

    @Parameter(
        title: "Câu hỏi",
        requestValueDialog: IntentDialog("Bạn muốn hỏi Gemini điều gì?")
    )
    var question: String

    @Parameter(
        title: "Hình ảnh (tùy chọn)",
        description: "Ảnh đính kèm từ bước trước hoặc thư viện ảnh",
        supportedTypeIdentifiers: ["public.image"],
        inputConnectionBehavior: .connectToPreviousIntentResult
    )
    var image: IntentFile?

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let reply = await GeminiIntentRunner.run(question: question, imageData: image?.data)
        return .result(value: reply, dialog: IntentDialog(stringLiteral: reply))
    }
}

struct AskGeminiWithImageIntent: AppIntent {
    static var title: LocalizedStringResource = "Hỏi Gemini bằng ảnh"
    static var description = IntentDescription(
        "Gửi hình ảnh (hoặc ảnh chụp màn hình) cho Gemini phân tích và trả lời nhanh."
    )
    static var openAppWhenRun: Bool = false

    @Parameter(
        title: "Hình ảnh",
        description: "Chọn ảnh hoặc nhận ảnh từ bước trước trong Phím tắt",
        supportedTypeIdentifiers: ["public.image"],
        inputConnectionBehavior: .connectToPreviousIntentResult
    )
    var image: IntentFile

    @Parameter(
        title: "Câu hỏi",
        default: "Hãy phân tích và trả lời chi tiết nội dung trong hình ảnh này bằng tiếng Việt."
    )
    var question: String

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let reply = await GeminiIntentRunner.run(question: question, imageData: image.data)
        return .result(value: reply, dialog: IntentDialog(stringLiteral: reply))
    }
}

struct AskGeminiClipboardIntent: AppIntent {
    static var title: LocalizedStringResource = "Hỏi Gemini từ bộ nhớ tạm"
    static var description = IntentDescription(
        "Tự động lấy văn bản hoặc hình ảnh bạn vừa sao chép (Copy) để hỏi Gemini ngay chỉ bằng 1 chạm."
    )
    static var openAppWhenRun: Bool = false

    @Parameter(
        title: "Yêu cầu",
        default: "Hãy giải thích, phân tích hoặc trả lời chính xác nội dung này bằng tiếng Việt."
    )
    var instruction: String

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let clipboardPayload: (text: String?, imageData: Data?) = await MainActor.run {
            if let image = UIPasteboard.general.image {
                return (nil, ImageUtils.compressForGemini(image))
            }
            let copiedText = UIPasteboard.general.string?.trimmingCharacters(in: .whitespacesAndNewlines)
            return (copiedText, nil)
        }

        if let imgData = clipboardPayload.imageData {
            let reply = await GeminiIntentRunner.run(question: instruction, imageData: imgData)
            return .result(value: reply, dialog: IntentDialog(stringLiteral: reply))
        }

        if let copiedText = clipboardPayload.text, !copiedText.isEmpty {
            let combinedQuestion = "\(instruction)\n\nNội dung đã sao chép:\n\(copiedText)"
            let reply = await GeminiIntentRunner.run(question: combinedQuestion, imageData: nil)
            return .result(value: reply, dialog: IntentDialog(stringLiteral: reply))
        }

        let emptyMsg = "Bộ nhớ tạm (Clipboard) hiện đang trống. Hãy sao chép một đoạn chữ hoặc hình ảnh trước rồi gọi lại phím tắt."
        return .result(value: emptyMsg, dialog: IntentDialog(stringLiteral: emptyMsg))
    }
}

struct GeminiAppShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(
            intent: AskGeminiIntent(),
            phrases: [
                "Hỏi \(.applicationName)",
                "Hỏi nhanh \(.applicationName)",
                "Ask \(.applicationName)"
            ]
        )

        AppShortcut(
            intent: AskGeminiWithImageIntent(),
            phrases: [
                "Hỏi \(.applicationName) bằng ảnh",
                "Phân tích ảnh bằng \(.applicationName)"
            ]
        )

        AppShortcut(
            intent: AskGeminiClipboardIntent(),
            phrases: [
                "Hỏi \(.applicationName) từ bộ nhớ tạm",
                "Hỏi \(.applicationName) nội dung đã sao chép"
            ]
        )
    }
}
