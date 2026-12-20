import Foundation
import SwiftUI

enum AppSettingsKeys {
    static let selectedModel = "selected_gemini_model"
    static let systemPrompt = "gemini_system_prompt"
    static let assistantMode = "gemini_assistant_mode"
    static let showFloatingBubble = "show_floating_bubble"
    static let autoCopyShortcutReply = "auto_copy_shortcut_reply"
    static let conciseShortcutReply = "concise_shortcut_reply"
    static let enableGoogleSearch = "enable_google_search"
    static let enableStreaming = "enable_streaming"
}

@MainActor
final class ChatStore: ObservableObject {
    @Published var sessions: [ChatSession] = []
    @Published var activeSessionID: UUID?
    @Published var isSending: Bool = false
    @Published var isWaitingFirstToken: Bool = false

    @Published var quickBubbleMessages: [ChatMessage] = []
    @Published var isQuickBubbleSending: Bool = false
    @Published var isQuickBubbleWaitingFirstToken: Bool = false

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

    @Published var assistantMode: AssistantMode {
        didSet {
            UserDefaults.standard.set(assistantMode.rawValue, forKey: AppSettingsKeys.assistantMode)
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

    @Published var conciseShortcutReply: Bool {
        didSet {
            UserDefaults.standard.set(conciseShortcutReply, forKey: AppSettingsKeys.conciseShortcutReply)
        }
    }

    @Published var enableGoogleSearch: Bool {
        didSet {
            UserDefaults.standard.set(enableGoogleSearch, forKey: AppSettingsKeys.enableGoogleSearch)
        }
    }

    @Published var enableStreaming: Bool {
        didSet {
            UserDefaults.standard.set(enableStreaming, forKey: AppSettingsKeys.enableStreaming)
        }
    }

    private let sessionsURL: URL
    private var mainStreamTask: Task<Void, Never>?
    private var quickStreamTask: Task<Void, Never>?

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        self.sessionsURL = docs.appendingPathComponent("chat_sessions.json")

        self.apiKey = KeychainStore.loadAPIKey()
        self.selectedModel = UserDefaults.standard.string(forKey: AppSettingsKeys.selectedModel) ?? "gemini-3.5-flash-lite"

        let savedModeRaw = UserDefaults.standard.string(forKey: AppSettingsKeys.assistantMode) ?? AssistantMode.general.rawValue
        self.assistantMode = AssistantMode(rawValue: savedModeRaw) ?? .general

        self.systemPrompt = UserDefaults.standard.string(forKey: AppSettingsKeys.systemPrompt)
            ?? AssistantMode.general.resolvedSystemPrompt(customPrompt: "")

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

        if UserDefaults.standard.object(forKey: AppSettingsKeys.conciseShortcutReply) == nil {
            self.conciseShortcutReply = true
        } else {
            self.conciseShortcutReply = UserDefaults.standard.bool(forKey: AppSettingsKeys.conciseShortcutReply)
        }

        if UserDefaults.standard.object(forKey: AppSettingsKeys.enableGoogleSearch) == nil {
            self.enableGoogleSearch = true
        } else {
            self.enableGoogleSearch = UserDefaults.standard.bool(forKey: AppSettingsKeys.enableGoogleSearch)
        }

        if UserDefaults.standard.object(forKey: AppSettingsKeys.enableStreaming) == nil {
            self.enableStreaming = false
        } else {
            self.enableStreaming = UserDefaults.standard.bool(forKey: AppSettingsKeys.enableStreaming)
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

    var effectiveSystemPrompt: String {
        assistantMode.resolvedSystemPrompt(customPrompt: systemPrompt)
    }

    func createNewSession() {
        stopGenerating()
        let newSession = ChatSession()
        sessions.insert(newSession, at: 0)
        activeSessionID = newSession.id
        saveSessions()
    }

    func deleteSession(at offsets: IndexSet) {
        let idsToRemove = offsets.map { sessions[$0].id }
        if let activeID = activeSessionID, idsToRemove.contains(activeID) {
            stopGenerating()
        }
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

    // MARK: - Main Chat Streaming

    func sendMessage(_ text: String, imageData: Data? = nil, attachments: [ChatAttachment] = []) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (!trimmed.isEmpty || imageData != nil || !attachments.isEmpty), !isSending else { return }

        if activeSessionID == nil || !sessions.contains(where: { $0.id == activeSessionID }) {
            createNewSession()
        }

        guard let index = sessions.firstIndex(where: { $0.id == activeSessionID }) else { return }

        let compressedImage = imageData.map { ImageUtils.compressDataForGemini($0) }
        let userMsg = ChatMessage(
            role: .user,
            text: trimmed,
            imageData: compressedImage,
            attachments: attachments.isEmpty ? nil : attachments
        )
        sessions[index].messages.append(userMsg)
        sessions[index].updatedAt = Date()

        if sessions[index].messages.count == 1 {
            if !trimmed.isEmpty {
                let preview = String(trimmed.prefix(36))
                sessions[index].title = preview + (trimmed.count > 36 ? "..." : "")
            } else if let firstFile = attachments.first {
                sessions[index].title = firstFile.fileName
            } else {
                sessions[index].title = "Phân tích hình ảnh"
            }
        }

        let historySnapshot = Array(sessions[index].messages.suffix(20))
        let targetSessionID = sessions[index].id
        let currentKey = apiKey
        let currentModel = selectedModel
        let currentPrompt = effectiveSystemPrompt
        let currentSearch = enableGoogleSearch
        let currentStreaming = enableStreaming

        saveSessions()

        isSending = true
        isWaitingFirstToken = true

        let replyID = UUID()

        mainStreamTask = Task { [weak self] in
            guard let self else { return }
            defer {
                self.isSending = false
                self.isWaitingFirstToken = false
                self.mainStreamTask = nil
                self.saveSessions()
            }

            do {
                let finalReply = try await GeminiService.shared.streamReply(
                    messages: historySnapshot,
                    apiKey: currentKey,
                    model: currentModel,
                    systemPrompt: currentPrompt,
                    enableGoogleSearch: currentSearch,
                    useStreaming: currentStreaming
                ) { [weak self] partialText in
                    guard let self else { return }
                    self.isWaitingFirstToken = false
                    self.upsertMessage(
                        id: replyID,
                        text: partialText,
                        isError: false,
                        in: targetSessionID
                    )
                }

                self.isWaitingFirstToken = false
                self.upsertMessage(
                    id: replyID,
                    text: finalReply,
                    isError: false,
                    in: targetSessionID
                )
            } catch is CancellationError {
                // User pressed Stop; keep any partial streamed text already shown
            } catch {
                self.isWaitingFirstToken = false
                self.upsertMessage(
                    id: replyID,
                    text: error.localizedDescription,
                    isError: true,
                    in: targetSessionID
                )
            }
        }
    }

    func stopGenerating() {
        mainStreamTask?.cancel()
        mainStreamTask = nil
        isSending = false
        isWaitingFirstToken = false
        saveSessions()
    }

    // MARK: - Quick Floating Bubble Streaming

    func sendQuickBubbleMessage(_ text: String, imageData: Data? = nil) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard (!trimmed.isEmpty || imageData != nil), !isQuickBubbleSending else { return }

        let compressedImage = imageData.map { ImageUtils.compressDataForGemini($0) }
        quickBubbleMessages.append(ChatMessage(role: .user, text: trimmed, imageData: compressedImage))
        let historySnapshot = Array(quickBubbleMessages.suffix(12))

        let currentKey = apiKey
        let currentModel = selectedModel
        let currentPrompt = effectiveSystemPrompt
        let currentSearch = enableGoogleSearch
        let currentStreaming = enableStreaming

        isQuickBubbleSending = true
        isQuickBubbleWaitingFirstToken = true

        let replyID = UUID()

        quickStreamTask = Task { [weak self] in
            guard let self else { return }
            defer {
                self.isQuickBubbleSending = false
                self.isQuickBubbleWaitingFirstToken = false
                self.quickStreamTask = nil
            }

            do {
                let finalReply = try await GeminiService.shared.streamReply(
                    messages: historySnapshot,
                    apiKey: currentKey,
                    model: currentModel,
                    systemPrompt: currentPrompt,
                    enableGoogleSearch: currentSearch,
                    useStreaming: currentStreaming
                ) { [weak self] partialText in
                    guard let self else { return }
                    self.isQuickBubbleWaitingFirstToken = false
                    self.upsertQuickBubbleMessage(id: replyID, text: partialText, isError: false)
                }

                self.isQuickBubbleWaitingFirstToken = false
                self.upsertQuickBubbleMessage(id: replyID, text: finalReply, isError: false)
            } catch is CancellationError {
                // User stopped quick stream
            } catch {
                self.isQuickBubbleWaitingFirstToken = false
                self.upsertQuickBubbleMessage(id: replyID, text: error.localizedDescription, isError: true)
            }
        }
    }

    func stopQuickBubbleGenerating() {
        quickStreamTask?.cancel()
        quickStreamTask = nil
        isQuickBubbleSending = false
        isQuickBubbleWaitingFirstToken = false
    }

    func clearQuickBubble() {
        stopQuickBubbleGenerating()
        quickBubbleMessages.removeAll()
    }

    // MARK: - Persistence Helpers

    private func upsertMessage(id: UUID, text: String, isError: Bool, in sessionID: UUID) {
        guard let sIndex = sessions.firstIndex(where: { $0.id == sessionID }) else { return }
        if let mIndex = sessions[sIndex].messages.firstIndex(where: { $0.id == id }) {
            sessions[sIndex].messages[mIndex].text = text
            sessions[sIndex].messages[mIndex].isError = isError
        } else {
            sessions[sIndex].messages.append(
                ChatMessage(id: id, role: .model, text: text, isError: isError)
            )
        }
        sessions[sIndex].updatedAt = Date()
    }

    private func upsertQuickBubbleMessage(id: UUID, text: String, isError: Bool) {
        if let index = quickBubbleMessages.firstIndex(where: { $0.id == id }) {
            quickBubbleMessages[index].text = text
            quickBubbleMessages[index].isError = isError
        } else {
            quickBubbleMessages.append(
                ChatMessage(id: id, role: .model, text: text, isError: isError)
            )
        }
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
