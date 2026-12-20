import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct ChatView: View {
    @EnvironmentObject private var store: ChatStore
    @EnvironmentObject private var voice: VoiceManager
    @Binding var selectedTab: Int

    @State private var inputText: String = ""
    @State private var selectedImages: [Data] = []
    @State private var selectedAttachments: [ChatAttachment] = []
    @State private var showPhotoLibrarySheet = false
    @State private var showAlbumSheet = false
    @State private var showCameraSheet = false
    @State private var showFileImporter = false
    @State private var fileErrorMessage: String?
    @State private var showHistorySheet = false
    @FocusState private var isInputFocused: Bool

    private let maxAttachmentBytes = 15 * 1024 * 1024

    private let suggestedPrompts = [
        "Giải thích ngắn gọn Docker và Kubernetes khác nhau thế nào?",
        "Viết script Python đọc file JSON và lọc dữ liệu trùng",
        "Hôm nay có tin công nghệ gì nổi bật?",
        "Dịch đoạn tiếng Anh chuyên ngành sang tiếng Việt tự nhiên"
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !store.hasAPIKey {
                    missingKeyBanner
                }

                modeSelectorBar
                Divider()

                if let voiceErr = voice.errorMessage {
                    statusWarningBanner(text: voiceErr) {
                        voice.errorMessage = nil
                    }
                }

                if let fileErr = fileErrorMessage {
                    statusWarningBanner(text: fileErr) {
                        fileErrorMessage = nil
                    }
                }

                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 12) {
                            if let messages = store.activeSession?.messages, !messages.isEmpty {
                                ForEach(messages) { message in
                                    MessageBubbleView(message: message)
                                        .id(message.id)
                                }
                            } else {
                                emptyStateView
                            }

                            if store.isWaitingFirstToken {
                                TypingIndicatorView()
                                    .id("typing_indicator")
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 12)
                    }
                    .onTapGesture {
                        isInputFocused = false
                    }
                    .onChange(of: store.activeSession?.messages.count ?? 0) { _ in
                        scrollToBottom(proxy: proxy)
                    }
                    .onChange(of: store.activeSession?.messages.last?.text.count ?? 0) { _ in
                        scrollToBottom(proxy: proxy)
                    }
                    .onChange(of: store.isWaitingFirstToken) { _ in
                        scrollToBottom(proxy: proxy)
                    }
                }

                Divider()
                inputBar
            }
            .navigationTitle("Gemini Bubble")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button {
                        showHistorySheet = true
                    } label: {
                        Image(systemName: "line.3.horizontal")
                    }
                }

                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        voice.stopSpeaking()
                        voice.stopListening()
                        store.createNewSession()
                    } label: {
                        Image(systemName: "square.and.pencil")
                    }
                }
            }
            .sheet(isPresented: $showHistorySheet) {
                historySheet
            }
            .sheet(isPresented: $showPhotoLibrarySheet) {
                PhotoLibraryPickerView(selectionLimit: 4) { images in
                    appendPickedImages(images)
                }
            }
            .sheet(isPresented: $showAlbumSheet) {
                AlbumPickerView { data in
                    appendPickedImages([data])
                }
            }
            .sheet(isPresented: $showCameraSheet) {
                CameraPickerView { data in
                    appendPickedImages([data])
                }
            }
            .fileImporter(
                isPresented: $showFileImporter,
                allowedContentTypes: [
                    .pdf,
                    .plainText,
                    .sourceCode,
                    .json,
                    .commaSeparatedText,
                    .xml,
                    .html,
                    .data
                ],
                allowsMultipleSelection: false
            ) { result in
                handleFileImport(result)
            }
        }
    }

    private var modeSelectorBar: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(AssistantMode.allCases) { mode in
                    let isSelected = store.assistantMode == mode
                    Button {
                        withAnimation(.easeInOut(duration: 0.18)) {
                            store.assistantMode = mode
                        }
                    } label: {
                        Label(mode.title, systemImage: mode.iconName)
                            .font(.caption.weight(.semibold))
                            .padding(.horizontal, 11)
                            .padding(.vertical, 6)
                            .foregroundColor(isSelected ? .white : .primary)
                            .background(
                                isSelected
                                ? AnyShapeStyle(
                                    LinearGradient(
                                        colors: [.blue, .indigo],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                )
                                : AnyShapeStyle(Color(.secondarySystemBackground))
                            )
                            .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
        }
        .background(Color(.systemBackground))
    }

    private var missingKeyBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "key.fill")
                .foregroundColor(.orange)
            Text("Chưa nhập Gemini API Key.")
                .font(.subheadline)
            Spacer()
            Button("Nhập ngay") {
                selectedTab = 1
            }
            .font(.subheadline.weight(.semibold))
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .background(Color.orange.opacity(0.14))
    }

    private func statusWarningBanner(text: String, onDismiss: @escaping () -> Void) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "exclamationmark.circle.fill")
                .foregroundColor(.red)
            Text(text)
                .font(.caption)
                .foregroundColor(.primary)
            Spacer()
            Button {
                onDismiss()
            } label: {
                Image(systemName: "xmark")
                    .font(.caption.weight(.bold))
                    .foregroundColor(.secondary)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color.red.opacity(0.1))
    }

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Spacer().frame(height: 24)

            Image(systemName: "sparkles")
                .font(.system(size: 46))
                .foregroundStyle(
                    LinearGradient(
                        colors: [.blue, .purple],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                )

            Text("Xin chào! Mình là Gemini")
                .font(.title2.weight(.bold))

            Text("Hỗ trợ hỏi bằng chữ, giọng nói, hình ảnh, file PDF/Code và tra cứu Google thời gian thực.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 16)

            VStack(spacing: 8) {
                ForEach(suggestedPrompts, id: \.self) { prompt in
                    Button {
                        send(prompt)
                    } label: {
                        HStack {
                            Text(prompt)
                                .font(.subheadline)
                                .foregroundColor(.primary)
                                .multilineTextAlignment(.leading)
                            Spacer()
                            Image(systemName: "arrow.up.right")
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 11)
                        .background(Color(.secondarySystemBackground))
                        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.top, 4)
        }
    }

    private var inputBar: some View {
        VStack(spacing: 8) {
            if !selectedImages.isEmpty || !selectedAttachments.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(Array(selectedImages.enumerated()), id: \.offset) { index, imageData in
                            if let uiImage = UIImage(data: imageData) {
                                ZStack(alignment: .topTrailing) {
                                    Image(uiImage: uiImage)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 64, height: 64)
                                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))

                                    Button {
                                        selectedImages.remove(at: index)
                                    } label: {
                                        Image(systemName: "xmark.circle.fill")
                                            .font(.system(size: 18))
                                            .foregroundColor(.white)
                                            .background(Circle().fill(Color.black.opacity(0.65)))
                                    }
                                    .offset(x: 5, y: -5)
                                }
                                .padding(.top, 5)
                                .padding(.trailing, 5)
                            }
                        }

                        ForEach(selectedAttachments) { file in
                            HStack(spacing: 6) {
                                Image(systemName: file.iconName)
                                    .foregroundColor(.blue)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(file.fileName)
                                        .font(.caption.weight(.semibold))
                                        .lineLimit(1)
                                    Text(file.formattedSize)
                                        .font(.caption2)
                                        .foregroundColor(.secondary)
                                }
                                Button {
                                    selectedAttachments.removeAll { $0.id == file.id }
                                } label: {
                                    Image(systemName: "xmark.circle.fill")
                                        .foregroundColor(.secondary)
                                }
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .background(Color(.secondarySystemBackground))
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        }
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 6)
                }
            }

            HStack(alignment: .bottom, spacing: 6) {
                Button {
                    showPhotoLibrarySheet = true
                } label: {
                    Image(systemName: "photo.on.rectangle")
                        .font(.system(size: 21))
                        .foregroundColor(.blue)
                        .frame(width: 32, height: 34)
                }

                Menu {
                    Button {
                        showAlbumSheet = true
                    } label: {
                        Label("Chọn ảnh từ Album điện thoại", systemImage: "rectangle.stack")
                    }

                    Button {
                        showPhotoLibrarySheet = true
                    } label: {
                        Label("Chọn nhiều ảnh (Thư viện)", systemImage: "photo.on.rectangle.angled")
                    }

                    if UIImagePickerController.isSourceTypeAvailable(.camera) {
                        Button {
                            showCameraSheet = true
                        } label: {
                            Label("Chụp ảnh", systemImage: "camera")
                        }
                    }

                    Button {
                        showFileImporter = true
                    } label: {
                        Label("Đính kèm file PDF / Code", systemImage: "doc.badge.plus")
                    }

                    Button {
                        if let pastedImage = UIPasteboard.general.image,
                           let compressed = ImageUtils.compressForGemini(pastedImage) {
                            appendPickedImages([compressed])
                        } else {
                            fileErrorMessage = "Bộ nhớ tạm hiện không có hình ảnh nào."
                        }
                    } label: {
                        Label("Dán ảnh từ bộ nhớ tạm", systemImage: "doc.on.clipboard")
                    }
                } label: {
                    Image(systemName: "plus.circle")
                        .font(.system(size: 21))
                        .foregroundColor(.blue)
                        .frame(width: 30, height: 34)
                }

                TextField(
                    voice.isListening ? "Đang nghe tiếng Việt..." : "Nhập tin nhắn...",
                    text: $inputText,
                    axis: .vertical
                )
                .lineLimit(1...5)
                .focused($isInputFocused)
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

                Button {
                    voice.toggleListening { spoken in
                        inputText = spoken
                    }
                } label: {
                    Image(systemName: voice.isListening ? "waveform.circle.fill" : "mic.circle.fill")
                        .font(.system(size: 30))
                        .foregroundColor(voice.isListening ? .red : .secondary)
                }

                if store.isSending {
                    Button {
                        store.stopGenerating()
                    } label: {
                        Image(systemName: "stop.circle.fill")
                            .font(.system(size: 32))
                            .foregroundColor(.red)
                    }
                } else {
                    Button {
                        send(inputText, images: selectedImages, attachments: selectedAttachments)
                    } label: {
                        Image(systemName: "arrow.up.circle.fill")
                            .font(.system(size: 32))
                            .foregroundColor(canSend ? .blue : .gray.opacity(0.5))
                    }
                    .disabled(!canSend)
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
        }
        .background(Color(.systemBackground))
    }

    private var historySheet: some View {
        NavigationStack {
            List {
                ForEach(store.sessions) { session in
                    Button {
                        store.stopGenerating()
                        store.activeSessionID = session.id
                        showHistorySheet = false
                    } label: {
                        HStack {
                            VStack(alignment: .leading, spacing: 4) {
                                Text(session.title)
                                    .font(.body.weight(session.id == store.activeSessionID ? .semibold : .regular))
                                    .foregroundColor(.primary)
                                    .lineLimit(1)

                                Text(session.updatedAt, style: .relative)
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                            }
                            Spacer()
                            if session.id == store.activeSessionID {
                                Image(systemName: "checkmark")
                                    .foregroundColor(.blue)
                            }
                        }
                    }
                }
                .onDelete(perform: store.deleteSession)
            }
            .navigationTitle("Lịch sử trò chuyện")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button("Đóng") {
                        showHistorySheet = false
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button {
                        store.createNewSession()
                        showHistorySheet = false
                    } label: {
                        Image(systemName: "plus")
                    }
                }
            }
        }
    }

    private var canSend: Bool {
        (!inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            || !selectedImages.isEmpty
            || !selectedAttachments.isEmpty)
        && !store.isSending
    }

    private func appendPickedImages(_ newImages: [Data]) {
        for img in newImages where selectedImages.count < 4 {
            selectedImages.append(img)
        }
    }

    private func send(_ text: String, images: [Data] = [], attachments: [ChatAttachment] = []) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty || !images.isEmpty || !attachments.isEmpty else { return }
        if voice.isListening {
            voice.stopListening()
        }

        let primaryImage = images.first
        var allAttachments = attachments
        if images.count > 1 {
            for (idx, extraData) in images.dropFirst().enumerated() {
                allAttachments.append(
                    ChatAttachment(
                        fileName: "image_\(idx + 2).jpg",
                        mimeType: "image/jpeg",
                        data: extraData
                    )
                )
            }
        }

        inputText = ""
        selectedImages = []
        selectedAttachments = []
        store.sendMessage(trimmed, imageData: primaryImage, attachments: allAttachments)
    }

    private func handleFileImport(_ result: Result<[URL], Error>) {
        switch result {
        case .success(let urls):
            guard let url = urls.first else { return }
            let accessed = url.startAccessingSecurityScopedResource()
            defer {
                if accessed {
                    url.stopAccessingSecurityScopedResource()
                }
            }

            do {
                let data = try Data(contentsOf: url)
                guard data.count <= maxAttachmentBytes else {
                    fileErrorMessage = "Tệp quá lớn (tối đa 15 MB)."
                    return
                }

                let ext = url.pathExtension.lowercased()
                let mimeType: String
                if ext == "pdf" {
                    mimeType = "application/pdf"
                } else if let utType = UTType(filenameExtension: ext),
                          let preferred = utType.preferredMIMEType {
                    mimeType = preferred
                } else {
                    mimeType = "text/plain"
                }

                let attachment = ChatAttachment(
                    fileName: url.lastPathComponent,
                    mimeType: mimeType,
                    data: data
                )
                selectedAttachments.append(attachment)
                fileErrorMessage = nil
            } catch {
                fileErrorMessage = "Không đọc được tệp: \(error.localizedDescription)"
            }

        case .failure(let error):
            fileErrorMessage = "Không thể mở tệp: \(error.localizedDescription)"
        }
    }

    private func scrollToBottom(proxy: ScrollViewProxy) {
        if store.isWaitingFirstToken {
            withAnimation {
                proxy.scrollTo("typing_indicator", anchor: .bottom)
            }
        } else if let lastID = store.activeSession?.messages.last?.id {
            proxy.scrollTo(lastID, anchor: .bottom)
        }
    }
}
