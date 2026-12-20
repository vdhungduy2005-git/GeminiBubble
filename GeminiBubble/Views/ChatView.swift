import SwiftUI

struct ChatView: View {
    @EnvironmentObject private var store: ChatStore
    @Binding var selectedTab: Int

    @State private var inputText: String = ""
    @State private var showHistorySheet = false
    @FocusState private var isInputFocused: Bool

    private let suggestedPrompts = [
        "Giải thích ngắn gọn AI tạo sinh là gì?",
        "Viết giúp mình email xin nghỉ phép lịch sự",
        "Gợi ý thực đơn cơm tối nhanh trong 20 phút",
        "Dịch câu này sang tiếng Anh tự nhiên"
    ]

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if !store.hasAPIKey {
                    missingKeyBanner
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

                            if store.isSending {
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
                    .onChange(of: store.isSending) { _ in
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
                        store.createNewSession()
                    } label: {
                        Image(systemName: "square.and.pencil")
                    }
                }
            }
            .sheet(isPresented: $showHistorySheet) {
                historySheet
            }
        }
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

    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Spacer().frame(height: 36)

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

            Text("Bạn có thể chat trực tiếp tại đây, dùng bong bóng nổi ở góc màn hình, hoặc cài Chạm 2 lần mặt lưng để gọi mình ở bất kỳ app nào.")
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
            .padding(.top, 8)
        }
    }

    private var inputBar: some View {
        HStack(alignment: .bottom, spacing: 10) {
            TextField("Nhập tin nhắn cho Gemini...", text: $inputText, axis: .vertical)
                .lineLimit(1...5)
                .focused($isInputFocused)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(Color(.secondarySystemBackground))
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))

            Button {
                send(inputText)
            } label: {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.system(size: 34))
                    .foregroundColor(canSend ? .blue : .gray.opacity(0.5))
            }
            .disabled(!canSend)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Color(.systemBackground))
    }

    private var historySheet: some View {
        NavigationStack {
            List {
                ForEach(store.sessions) { session in
                    Button {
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
        !inputText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !store.isSending
    }

    private func send(_ text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        inputText = ""
        Task {
            await store.sendMessage(trimmed)
        }
    }

    private func scrollToBottom(proxy: ScrollViewProxy) {
        if store.isSending {
            withAnimation {
                proxy.scrollTo("typing_indicator", anchor: .bottom)
            }
        } else if let lastID = store.activeSession?.messages.last?.id {
            withAnimation {
                proxy.scrollTo(lastID, anchor: .bottom)
            }
        }
    }
}
