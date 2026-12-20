import Foundation
import SwiftUI

enum AppSettingsKeys {
    static let selectedModel = "selected_gemini_model"
    static let systemPrompt = "gemini_system_prompt"
    static let showFloatingBubble = "show_floating_bubble"
    static let autoCopyShortcutReply = "auto_copy_shortcut_reply"
}

@MainActor
final class ChatStore: ObservableObject {
    @Published var sessions: [ChatSession] = []
    @Published var activeSessionID: UUID?
    @Published var isSending: Bool = false

    @Published var quickBubbleMessages: [ChatMessage] = []
    @Published var isQuickBubbleSending: Bool = false

    @Published var apiKey: String {
        didSet {
            KeychainStore.saveAPIKey(apiKey)
        }
    }

    @Published var selectedModel: String {
        didSet {
            UserDefaults.standard.set(selectedModel, forKey: AppSettingsKeys.selectedModel)
        }
    }

    @Published var systemPrompt: String {
        didSet {
            UserDefaults.standard.set(systemPrompt, forKey: AppSettingsKeys.systemPrompt)
        }
    }

    @Published var showFloatingBubble: Bool {
        didSet {
            UserDefaults.standard.set(showFloatingBubble, forKey: AppSettingsKeys.showFloatingBubble)
        }
    }

    @Published var autoCopyShortcutReply: Bool {
        didSet {
            UserDefaults.standard.set(autoCopyShortcutReply, forKey: AppSettingsKeys.autoCopyShortcutReply)
        }
    }

    private let sessionsURL: URL

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.sessionsURL = docs.appendingPathComponent("chat_sessions.json")

        self.apiKey = KeychainStore.loadAPIKey()
        self.selectedModel = UserDefaults.standard.string(forKey: AppSettingsKeys.selectedModel) ?? "gemini-3.5-flash-lite"
        self.systemPrompt = UserDefaults.standard.string(forKey: AppSettingsKeys.systemPrompt)
            ?? "Bạn là trợ lý AI Gemini thân thiện, trả lời ngắn gọn, rõ ràng bằng tiếng Việt."

        if UserDefaults.standard.object(forKey: AppSettingsKeys.showFloatingBubble) == nil {
            self.showFloatingBubble = true
        } else {
            self.showFloatingBubble = UserDefaults.standard.bool(forKey: AppSettingsKeys.showFloatingBubble)
        }

        if UserDefaults.standard.object(forKey: AppSettingsKeys.autoCopyShortcutReply) == nil {
            self.autoCopyShortcutReply = true
        } else {
            self.autoCopyShortcutReply = UserDefaults.standard.bool(forKey: AppSettingsKeys.autoCopyShortcutReply)
        }

        loadSessions()
        if sessions.isEmpty {
            createNewSession()
        } else {
            activeSessionID = sessions.first?.id
        }
    }

    var activeSession: ChatSession? {
        guard let id = activeSessionID else { return sessions.first }
        return sessions.first { $0.id == id }
    }

    var hasAPIKey: Bool {
        !apiKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    func createNewSession() {
        let newSession = ChatSession()
        sessions.insert(newSession, at: 0)
        activeSessionID = newSession.id
        saveSessions()
    }

    func deleteSession(at offsets: IndexSet) {
        let idsToRemove = offsets.map { sessions[$0].id }
        sessions.remove(atOffsets: offsets)
        if let activeID = activeSessionID, idsToRemove.contains(activeID) {
            activeSessionID = sessions.first?.id
        }
        if sessions.isEmpty {
            createNewSession()
        } else {
            saveSessions()
        }
    }

    func sendMessage(_ text: String) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isSending else { return }

        if activeSessionID == nil || !sessions.contains(where: { $0.id == activeSessionID }) {
            createNewSession()
        }

        guard let index = sessions.firstIndex(where: { $0.id == activeSessionID }) else { return }

        let userMsg = ChatMessage(role: .user, text: trimmed)
        sessions[index].messages.append(userMsg)
        sessions[index].updatedAt = Date()

        if sessions[index].messages.count == 1 {
            let preview = String(trimmed.prefix(36))
            sessions[index].title = preview + (trimmed.count > 36 ? "..." : "")
        }

        let historySnapshot = Array(sessions[index].messages.suffix(20))
        let targetSessionID = sessions[index].id
        saveSessions()

        isSending = true
        defer { isSending = false }

        do {
            let reply = try await GeminiService.shared.generateReply(
                messages: historySnapshot,
                apiKey: apiKey,
                model: selectedModel,
                systemPrompt: systemPrompt
            )
            appendReply(ChatMessage(role: .model, text: reply), to: targetSessionID)
        } catch {
            appendReply(
                ChatMessage(role: .model, text: error.localizedDescription, isError: true),
                to: targetSessionID
            )
        }
    }

    func sendQuickBubbleMessage(_ text: String) async {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, !isQuickBubbleSending else { return }

        quickBubbleMessages.append(ChatMessage(role: .user, text: trimmed))
        let historySnapshot = Array(quickBubbleMessages.suffix(12))

        isQuickBubbleSending = true
        defer { isQuickBubbleSending = false }

        do {
            let reply = try await GeminiService.shared.generateReply(
                messages: historySnapshot,
                apiKey: apiKey,
                model: selectedModel,
                systemPrompt: systemPrompt
            )
            quickBubbleMessages.append(ChatMessage(role: .model, text: reply))
        } catch {
            quickBubbleMessages.append(
                ChatMessage(role: .model, text: error.localizedDescription, isError: true)
            )
        }
    }

    func clearQuickBubble() {
        quickBubbleMessages.removeAll()
    }

    private func appendReply(_ message: ChatMessage, to sessionID: UUID) {
        guard let index = sessions.firstIndex(where: { $0.id == sessionID }) else { return }
        sessions[index].messages.append(message)
        sessions[index].updatedAt = Date()
        saveSessions()
    }

    private func loadSessions() {
        guard let data = try? Data(contentsOf: sessionsURL),
              let decoded = try? JSONDecoder().decode([ChatSession].self, from: data) else {
            return
        }
        self.sessions = decoded.sorted { $0.updatedAt > $1.updatedAt }
    }

    private func saveSessions() {
        guard let data = try? JSONEncoder().encode(sessions) else { return }
        try? data.write(to: sessionsURL, options: .atomic)
    }
}
