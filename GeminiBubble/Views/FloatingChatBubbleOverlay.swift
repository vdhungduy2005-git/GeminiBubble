import SwiftUI

struct FloatingChatBubbleOverlay: View {
    @EnvironmentObject private var store: ChatStore

    @State private var isExpanded = false
    @State private var bubblePosition: CGPoint = .zero
    @State private var hasInitializedPosition = false
    @State private var dragOffset: CGSize = .zero
    @State private var quickInput: String = ""

    private let bubbleSize: CGFloat = 58
    private let edgePadding: CGFloat = 14

    var body: some View {
        GeometryReader { geo in
            ZStack {
                if isExpanded {
                    Color.black.opacity(0.32)
                        .ignoresSafeArea()
                        .onTapGesture {
                            withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                                isExpanded = false
                            }
                        }
                        .transition(.opacity)

                    floatingChatWindow(in: geo.size)
                        .transition(.scale(scale: 0.88).combined(with: .opacity))
                }

                bubbleButton(in: geo.size)
            }
            .onAppear {
                if !hasInitializedPosition {
                    bubblePosition = CGPoint(
                        x: geo.size.width - bubbleSize / 2 - edgePadding,
                        y: geo.size.height * 0.68
                    )
                    hasInitializedPosition = true
                }
            }
        }
    }

    private func bubbleButton(in containerSize: CGSize) -> some View {
        let currentX = bubblePosition.x + dragOffset.width
        let currentY = bubblePosition.y + dragOffset.height

        return Button {
            withAnimation(.spring(response: 0.32, dampingFraction: 0.78)) {
                isExpanded.toggle()
            }
        } label: {
            ZStack {
                Circle()
                    .fill(
                        LinearGradient(
                            colors: [Color.blue, Color.purple],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: bubbleSize, height: bubbleSize)
                    .shadow(color: Color.blue.opacity(0.38), radius: 10, x: 0, y: 5)

                Image(systemName: isExpanded ? "xmark" : "sparkles")
                    .font(.system(size: 23, weight: .bold))
                    .foregroundColor(.white)
            }
        }
        .buttonStyle(.plain)
        .position(x: currentX, y: currentY)
        .gesture(
            DragGesture()
                .onChanged { value in
                    dragOffset = value.translation
                }
                .onEnded { value in
                    let rawX = bubblePosition.x + value.translation.width
                    let rawY = bubblePosition.y + value.translation.height

                    let minX = bubbleSize / 2 + edgePadding
                    let maxX = max(minX, containerSize.width - bubbleSize / 2 - edgePadding)
                    let minY = bubbleSize / 2 + 64
                    let maxY = max(minY, containerSize.height - bubbleSize / 2 - 96)

                    let snappedX = rawX < containerSize.width / 2 ? minX : maxX
                    let clampedY = min(max(rawY, minY), maxY)

                    dragOffset = .zero
                    withAnimation(.spring(response: 0.36, dampingFraction: 0.72)) {
                        bubblePosition = CGPoint(x: snappedX, y: clampedY)
                    }
                }
        )
    }

    private func floatingChatWindow(in containerSize: CGSize) -> some View {
        let cardWidth = min(containerSize.width - 28, 380)
        let cardHeight = min(containerSize.height * 0.56, 460)

        return VStack(spacing: 0) {
            HStack {
                Label("Bong bóng Gemini", systemImage: "sparkles")
                    .font(.headline)
                    .foregroundColor(.primary)

                Spacer()

                if !store.quickBubbleMessages.isEmpty {
                    Button {
                        store.clearQuickBubble()
                    } label: {
                        Image(systemName: "trash")
                            .font(.subheadline)
                            .foregroundColor(.secondary)
                    }
                    .padding(.trailing, 6)
                }

                Button {
                    withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                        isExpanded = false
                    }
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.title3)
                        .foregroundColor(.secondary)
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color(.secondarySystemBackground))

            Divider()

            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 10) {
                        if store.quickBubbleMessages.isEmpty {
                            VStack(spacing: 8) {
                                Image(systemName: "sparkles")
                                    .font(.system(size: 32))
                                    .foregroundStyle(
                                        LinearGradient(
                                            colors: [.blue, .purple],
                                            startPoint: .topLeading,
                                            endPoint: .bottomTrailing
                                        )
                                    )
                                Text("Hỏi nhanh Gemini ngay tại đây")
                                    .font(.subheadline.weight(.medium))
                                Text("Kéo thả bong bóng quanh màn hình như Messenger.")
                                    .font(.caption)
                                    .foregroundColor(.secondary)
                                    .multilineTextAlignment(.center)
                            }
                            .padding(.top, 42)
                            .padding(.horizontal, 20)
                        } else {
                            ForEach(store.quickBubbleMessages) { msg in
                                MessageBubbleView(message: msg)
                                    .id(msg.id)
                            }
                        }

                        if store.isQuickBubbleSending {
                            TypingIndicatorView()
                                .id("quick_typing")
                        }
                    }
                    .padding(12)
                }
                .onChange(of: store.quickBubbleMessages.count) { _ in
                    if let lastID = store.quickBubbleMessages.last?.id {
                        withAnimation {
                            proxy.scrollTo(lastID, anchor: .bottom)
                        }
                    }
                }
            }

            Divider()

            HStack(spacing: 8) {
                TextField("Hỏi nhanh Gemini...", text: $quickInput, axis: .vertical)
                    .lineLimit(1...3)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(.tertiarySystemBackground))
                    .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                Button {
                    let text = quickInput
                    quickInput = ""
                    Task {
                        await store.sendQuickBubbleMessage(text)
                    }
                } label: {
                    Image(systemName: "arrow.up.circle.fill")
                        .font(.system(size: 30))
                        .foregroundColor(
                            quickInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || store.isQuickBubbleSending
                            ? .gray
                            : .blue
                        )
                }
                .disabled(
                    quickInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || store.isQuickBubbleSending
                )
            }
            .padding(10)
            .background(Color(.secondarySystemBackground))
        }
        .frame(width: cardWidth, height: cardHeight)
        .background(Color(.systemBackground))
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: .black.opacity(0.22), radius: 22, x: 0, y: 10)
        .padding(.bottom, 24)
    }
}
