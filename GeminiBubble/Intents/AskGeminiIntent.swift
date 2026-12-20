import AppIntents
import Foundation
import UIKit

struct AskGeminiIntent: AppIntent {
    static var title: LocalizedStringResource = "Hỏi Gemini"
    static var description = IntentDescription(
        "Gọi nhanh trợ lý AI Gemini từ bất kỳ ứng dụng nào qua Chạm mặt lưng, Nút Action hoặc Phím tắt."
    )
    static var openAppWhenRun: Bool = false

    @Parameter(
        title: "Câu hỏi",
        requestValueDialog: IntentDialog("Bạn muốn hỏi Gemini điều gì?")
    )
    var question: String

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let apiKey = KeychainStore.loadAPIKey()
        guard !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            let msg = "Chưa có Gemini API Key. Hãy mở app Gemini Bubble → Cài đặt để nhập API Key trước."
            return .result(value: msg, dialog: IntentDialog(stringLiteral: msg))
        }

        let model = UserDefaults.standard.string(forKey: AppSettingsKeys.selectedModel) ?? "gemini-3.5-flash-lite"
        let systemPrompt = UserDefaults.standard.string(forKey: AppSettingsKeys.systemPrompt)
            ?? "Bạn là trợ lý AI Gemini thân thiện, trả lời ngắn gọn, rõ ràng bằng tiếng Việt."

        let shouldAutoCopy: Bool
        if UserDefaults.standard.object(forKey: AppSettingsKeys.autoCopyShortcutReply) == nil {
            shouldAutoCopy = true
        } else {
            shouldAutoCopy = UserDefaults.standard.bool(forKey: AppSettingsKeys.autoCopyShortcutReply)
        }

        do {
            let reply = try await GeminiService.shared.generateReply(
                messages: [ChatMessage(role: .user, text: question)],
                apiKey: apiKey,
                model: model,
                systemPrompt: systemPrompt
            )

            if shouldAutoCopy {
                await MainActor.run {
                    UIPasteboard.general.string = reply
                }
            }

            return .result(value: reply, dialog: IntentDialog(stringLiteral: reply))
        } catch {
            let errText = error.localizedDescription
            return .result(value: errText, dialog: IntentDialog(stringLiteral: errText))
        }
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
    }
}
