import SwiftUI
import UIKit

struct MessageBubbleView: View {
    let message: ChatMessage
    @EnvironmentObject private var voice: VoiceManager
    @State private var copied = false

    private var isUser: Bool {
        message.role == .user
    }

    private var isSpeakingThis: Bool {
        voice.speakingMessageID == message.id
    }

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            if isUser {
                Spacer(minLength: 36)
            } else {
                Image(systemName: message.isError ? "exclamationmark.triangle.fill" : "sparkles")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.white)
                    .frame(width: 28, height: 28)
                    .background(
                        Circle().fill(
                            message.isError
                            ? AnyShapeStyle(Color.red)
                            : AnyShapeStyle(
                                LinearGradient(
                                    colors: [Color.blue, Color.purple],
                                    startPoint: .topLeading,
                                    endPoint: .bottomTrailing
                                )
                            )
                        )
                    )
            }

            VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
                VStack(alignment: .leading, spacing: 8) {
                    if let imageData = message.imageData,
                       let uiImage = UIImage(data: imageData) {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFit()
                            .frame(maxWidth: 230, maxHeight: 240)
                            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                    }

                    if let attachments = message.attachments, !attachments.isEmpty {
                        ForEach(attachments) { file in
                            if file.isImage, let uiImage = UIImage(data: file.data) {
                                Image(uiImage: uiImage)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(maxWidth: 230, maxHeight: 240)
                                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                            } else {
                                HStack(spacing: 8) {
                                    Image(systemName: file.iconName)
                                        .font(.subheadline)
                                        .foregroundColor(isUser ? .white : .blue)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text(file.fileName)
                                            .font(.caption.weight(.semibold))
                                            .foregroundColor(isUser ? .white : .primary)
                                            .lineLimit(1)
                                        Text(file.formattedSize)
                                            .font(.caption2)
                                            .foregroundColor(isUser ? .white.opacity(0.8) : .secondary)
                                    }
                                }
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(isUser ? Color.white.opacity(0.18) : Color(.tertiarySystemBackground))
                                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
                            }
                        }
                    }

                    if !message.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        MessageRichContentView(
                            text: message.text,
                            isUser: isUser,
                            isError: message.isError
                        )
                    }
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(bubbleBackground)
                .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
                .contextMenu {
                    if !message.text.isEmpty {
                        Button {
                            copyMessage()
                        } label: {
                            Label("Sao chép toàn bộ", systemImage: "doc.on.doc")
                        }
                    }
                    if !isUser && !message.isError && !message.text.isEmpty {
                        Button {
                            voice.toggleSpeaking(messageID: message.id, text: message.text)
                        } label: {
                            Label(
                                isSpeakingThis ? "Dừng đọc" : "Đọc câu trả lời",
                                systemImage: isSpeakingThis ? "speaker.slash" : "speaker.wave.2"
                            )
                        }
                    }
                }

                HStack(spacing: 12) {
                    Text(message.timestamp, style: .time)
                        .font(.caption2)
                        .foregroundColor(.secondary)

                    if !isUser && !message.isError && !message.text.isEmpty {
                        Button {
                            copyMessage()
                        } label: {
                            Label(
                                copied ? "Đã chép" : "Chép",
                                systemImage: copied ? "checkmark" : "doc.on.doc"
                            )
                            .font(.caption2)
                            .foregroundColor(copied ? .green : .secondary)
                        }
                        .buttonStyle(.plain)

                        Button {
                            voice.toggleSpeaking(messageID: message.id, text: message.text)
                        } label: {
                            Label(
                                isSpeakingThis ? "Dừng" : "Đọc",
                                systemImage: isSpeakingThis ? "stop.circle.fill" : "speaker.wave.2"
                            )
                            .font(.caption2)
                            .foregroundColor(isSpeakingThis ? .blue : .secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 4)
            }

            if !isUser {
                Spacer(minLength: 20)
            }
        }
    }

    @ViewBuilder
    private var bubbleBackground: some View {
        if isUser {
            LinearGradient(
                colors: [Color.blue, Color.indigo],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        } else if message.isError {
            Color.red.opacity(0.12)
        } else {
            Color(.secondarySystemBackground)
        }
    }

    private func copyMessage() {
        UIPasteboard.general.string = message.text
        copied = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
            copied = false
        }
    }
}

// MARK: - Rich Markdown + Code Block Renderer

private enum MessageSegment: Identifiable {
    case text(id: Int, content: String)
    case code(id: Int, language: String, content: String)

    var id: Int {
        switch self {
        case .text(let id, _): return id
        case .code(let id, _, _): return id
        }
    }
}

private struct MessageRichContentView: View {
    let text: String
    let isUser: Bool
    let isError: Bool

    var body: some View {
        let segments = parseSegments(from: text)
        VStack(alignment: .leading, spacing: 8) {
            ForEach(segments) { segment in
                switch segment {
                case .text(_, let content):
                    renderMarkdown(content)
                case .code(_, let language, let code):
                    CodeBlockCardView(language: language, code: code)
                }
            }
        }
    }

    @ViewBuilder
    private func renderMarkdown(_ content: String) -> some View {
        if let attributed = try? AttributedString(
            markdown: content,
            options: AttributedString.MarkdownParsingOptions(
                interpretedSyntax: .inlineOnlyPreservingWhitespace
            )
        ) {
            Text(attributed)
                .font(.body)
                .foregroundColor(isUser ? .white : (isError ? .red : .primary))
                .textSelection(.enabled)
        } else {
            Text(content)
                .font(.body)
                .foregroundColor(isUser ? .white : (isError ? .red : .primary))
                .textSelection(.enabled)
        }
    }

    private func parseSegments(from raw: String) -> [MessageSegment] {
        guard raw.contains("```") else {
            return [.text(id: 0, content: raw)]
        }

        let lines = raw.components(separatedBy: "\n")
        var segments: [MessageSegment] = []
        var buffer: [String] = []
        var inCodeBlock = false
        var codeLang = ""
        var nextID = 0

        for line in lines {
            let trimmed = line.trimmingCharacters(in: .whitespaces)
            if trimmed.hasPrefix("```") {
                if inCodeBlock {
                    let codeContent = buffer.joined(separator: "\n")
                    segments.append(.code(id: nextID, language: codeLang, content: codeContent))
                    nextID += 1
                    buffer.removeAll()
                    codeLang = ""
                    inCodeBlock = false
                } else {
                    let textContent = buffer.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                    if !textContent.isEmpty {
                        segments.append(.text(id: nextID, content: textContent))
                        nextID += 1
                    }
                    buffer.removeAll()
                    codeLang = String(trimmed.dropFirst(3)).trimmingCharacters(in: .whitespaces)
                    inCodeBlock = true
                }
            } else {
                buffer.append(line)
            }
        }

        if !buffer.isEmpty {
            let remainder = buffer.joined(separator: "\n")
            if inCodeBlock {
                segments.append(.code(id: nextID, language: codeLang, content: remainder))
            } else {
                let cleaned = remainder.trimmingCharacters(in: .whitespacesAndNewlines)
                if !cleaned.isEmpty {
                    segments.append(.text(id: nextID, content: cleaned))
                }
            }
        }

        return segments.isEmpty ? [.text(id: 0, content: raw)] : segments
    }
}

private struct CodeBlockCardView: View {
    let language: String
    let code: String
    @State private var copied = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(language.isEmpty ? "code" : language.lowercased())
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundColor(.white.opacity(0.78))

                Spacer()

                Button {
                    UIPasteboard.general.string = code
                    copied = true
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) {
                        copied = false
                    }
                } label: {
                    Label(
                        copied ? "Đã chép" : "Copy Code",
                        systemImage: copied ? "checkmark" : "doc.on.doc"
                    )
                    .font(.caption2.weight(.semibold))
                    .foregroundColor(copied ? .green : .white.opacity(0.9))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Color.white.opacity(0.12))
                    .clipShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 7)
            .background(Color(red: 0.16, green: 0.18, blue: 0.23))

            ScrollView(.horizontal, showsIndicators: true) {
                Text(code)
                    .font(.system(.footnote, design: .monospaced))
                    .foregroundColor(Color(red: 0.92, green: 0.95, blue: 1.0))
                    .textSelection(.enabled)
                    .padding(10)
            }
        }
        .background(Color(red: 0.10, green: 0.11, blue: 0.15))
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.white.opacity(0.12), lineWidth: 1)
        )
    }
}

struct TypingIndicatorView: View {
    @State private var animate = false

    var body: some View {
        HStack(alignment: .bottom, spacing: 8) {
            Image(systemName: "sparkles")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.white)
                .frame(width: 28, height: 28)
                .background(
                    Circle().fill(
                        LinearGradient(
                            colors: [Color.blue, Color.purple],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                )

            HStack(spacing: 5) {
                ForEach(0..<3, id: \.self) { index in
                    Circle()
                        .fill(Color.secondary.opacity(0.7))
                        .frame(width: 7, height: 7)
                        .scaleEffect(animate ? 1.0 : 0.5)
                        .animation(
                            .easeInOut(duration: 0.55)
                                .repeatForever(autoreverses: true)
                                .delay(Double(index) * 0.16),
                            value: animate
                        )
                }
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(Color(.secondarySystemBackground))
            .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))

            Spacer()
        }
        .onAppear {
            animate = true
        }
    }
}
