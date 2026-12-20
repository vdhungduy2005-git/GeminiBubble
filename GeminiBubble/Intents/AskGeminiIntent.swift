import AppIntents
import Foundation
import Photos
import UIKit

private enum GeminiIntentRunner {
    static func run(question: String, images: [Data]) async -> String {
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

        let compressedImages = images.prefix(4).map { ImageUtils.compressDataForGemini($0) }
        let primaryImage = compressedImages.first
        let extraAttachments: [ChatAttachment]? = compressedImages.count > 1
            ? compressedImages.dropFirst().enumerated().map { idx, data in
                ChatAttachment(fileName: "shortcut_image_\(idx + 2).jpg", mimeType: "image/jpeg", data: data)
            }
            : nil

        do {
            let reply = try await GeminiService.shared.generateReply(
                messages: [
                    ChatMessage(
                        role: .user,
                        text: question,
                        imageData: primaryImage,
                        attachments: extraAttachments
                    )
                ],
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

    static func fetchLatestPhotoFromAlbum() async -> (data: Data?, errorMessage: String?) {
        let status = await requestPhotoPermission()
        guard status == .authorized || status == .limited else {
            return (nil, "Chưa cấp quyền Ảnh cho Gemini Bubble. Hãy vào Cài đặt iPhone → Gemini Bubble → Ảnh → chọn Tất cả ảnh.")
        }

        let fetchOptions = PHFetchOptions()
        fetchOptions.sortDescriptors = [NSSortDescriptor(key: "creationDate", ascending: false)]
        fetchOptions.fetchLimit = 1

        let assets = PHAsset.fetchAssets(with: .image, options: fetchOptions)
        guard let latestAsset = assets.firstObject else {
            return (nil, "Không tìm thấy hình ảnh nào trong Album Ảnh của máy.")
        }

        let imageData: Data? = await withCheckedContinuation { continuation in
            let options = PHImageRequestOptions()
            options.deliveryMode = .highQualityFormat
            options.resizeMode = .fast
            options.isNetworkAccessAllowed = true
            options.isSynchronous = false

            let lock = NSLock()
            var hasResumed = false

            PHImageManager.default().requestImage(
                for: latestAsset,
                targetSize: CGSize(width: 1280, height: 1280),
                contentMode: .aspectFit,
                options: options
            ) { image, _ in
                lock.lock()
                guard !hasResumed else {
                    lock.unlock()
                    return
                }
                hasResumed = true
                lock.unlock()

                let compressed = image.flatMap { ImageUtils.compressForGemini($0) }
                continuation.resume(returning: compressed)
            }
        }

        if let imageData {
            return (imageData, nil)
        }
        return (nil, "Không thể tải ảnh mới nhất từ Album (ảnh iCloud có thể cần kết nối mạng).")
    }

    private static func requestPhotoPermission() async -> PHAuthorizationStatus {
        let current = PHPhotoLibrary.authorizationStatus(for: .readWrite)
        if current != .notDetermined {
            return current
        }
        return await withCheckedContinuation { continuation in
            PHPhotoLibrary.requestAuthorization(for: .readWrite) { newStatus in
                continuation.resume(returning: newStatus)
            }
        }
    }
}

struct AskGeminiIntent: AppIntent {
    static var title: LocalizedStringResource = "Hỏi Gemini"
    static var description = IntentDescription(
        "Gọi nhanh trợ lý AI Gemini bằng chữ (và tùy chọn kèm hình ảnh từ Album hoặc bước trước)."
    )
    static var openAppWhenRun: Bool = false

    @Parameter(
        title: "Câu hỏi",
        requestValueDialog: IntentDialog("Bạn muốn hỏi Gemini điều gì?")
    )
    var question: String

    @Parameter(
        title: "Hình ảnh (tùy chọn)",
        description: "Ảnh đính kèm từ bước Chọn ảnh hoặc Chụp ảnh màn hình",
        supportedTypeIdentifiers: ["public.image"],
        inputConnectionBehavior: .connectToPreviousIntentResult
    )
    var image: IntentFile?

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let images = image.map { [$0.data] } ?? []
        let reply = await GeminiIntentRunner.run(question: question, images: images)
        return .result(value: reply, dialog: IntentDialog(stringLiteral: reply))
    }
}

struct AskGeminiWithImageIntent: AppIntent {
    static var title: LocalizedStringResource = "Hỏi Gemini bằng ảnh"
    static var description = IntentDescription(
        "Gửi 1 hoặc nhiều hình ảnh (nối từ bước Chọn ảnh trong Album hoặc Chụp ảnh màn hình) cho Gemini phân tích."
    )
    static var openAppWhenRun: Bool = false

    @Parameter(
        title: "Hình ảnh",
        description: "Nhận 1 hoặc nhiều ảnh từ bước Chọn ảnh trong Album",
        supportedTypeIdentifiers: ["public.image"],
        inputConnectionBehavior: .connectToPreviousIntentResult
    )
    var images: [IntentFile]

    @Parameter(
        title: "Câu hỏi",
        default: "Hãy phân tích và trả lời chi tiết nội dung trong hình ảnh này bằng tiếng Việt."
    )
    var question: String

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let rawImages = images.map { $0.data }
        let reply = await GeminiIntentRunner.run(question: question, images: rawImages)
        return .result(value: reply, dialog: IntentDialog(stringLiteral: reply))
    }
}

struct AskGeminiLatestPhotoIntent: AppIntent {
    static var title: LocalizedStringResource = "Hỏi Gemini ảnh mới nhất"
    static var description = IntentDescription(
        "Tự động lấy ảnh mới nhất trong Album Ảnh điện thoại (vừa chụp hoặc vừa chụp màn hình) để hỏi Gemini ngay."
    )
    static var openAppWhenRun: Bool = false

    @Parameter(
        title: "Câu hỏi",
        default: "Hãy phân tích, giải thích và trả lời chi tiết nội dung trong hình ảnh này bằng tiếng Việt."
    )
    var question: String

    func perform() async throws -> some IntentResult & ReturnsValue<String> & ProvidesDialog {
        let fetched = await GeminiIntentRunner.fetchLatestPhotoFromAlbum()
        if let err = fetched.errorMessage {
            return .result(value: err, dialog: IntentDialog(stringLiteral: err))
        }
        guard let photoData = fetched.data else {
            let msg = "Không đọc được dữ liệu ảnh mới nhất trong Album."
            return .result(value: msg, dialog: IntentDialog(stringLiteral: msg))
        }
        let reply = await GeminiIntentRunner.run(question: question, images: [photoData])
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
            let reply = await GeminiIntentRunner.run(question: instruction, images: [imgData])
            return .result(value: reply, dialog: IntentDialog(stringLiteral: reply))
        }

        if let copiedText = clipboardPayload.text, !copiedText.isEmpty {
            let combinedQuestion = "\(instruction)\n\nNội dung đã sao chép:\n\(copiedText)"
            let reply = await GeminiIntentRunner.run(question: combinedQuestion, images: [])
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
            intent: AskGeminiLatestPhotoIntent(),
            phrases: [
                "Hỏi \(.applicationName) ảnh mới nhất",
                "Phân tích ảnh mới nhất bằng \(.applicationName)"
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
