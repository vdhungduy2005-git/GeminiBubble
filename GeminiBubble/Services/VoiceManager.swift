import AVFoundation
import Foundation
import Speech

@MainActor
final class VoiceManager: NSObject, ObservableObject {
    @Published var isListening = false
    @Published var speakingMessageID: UUID?
    @Published var errorMessage: String?

    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "vi-VN")) ?? SFSpeechRecognizer()
    private let audioEngine = AVAudioEngine()
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?

    private let synthesizer = AVSpeechSynthesizer()

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    // MARK: - Speech to Text (Vietnamese Microphone Input)

    func toggleListening(onTextUpdate: @escaping (String) -> Void) {
        if isListening {
            stopListening()
        } else {
            startListening(onTextUpdate: onTextUpdate)
        }
    }

    func stopListening() {
        if audioEngine.isRunning {
            audioEngine.stop()
            audioEngine.inputNode.removeTap(onBus: 0)
        }
        recognitionRequest?.endAudio()
        recognitionRequest = nil
        recognitionTask?.cancel()
        recognitionTask = nil
        isListening = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    private func startListening(onTextUpdate: @escaping (String) -> Void) {
        stopSpeaking()
        errorMessage = nil

        SFSpeechRecognizer.requestAuthorization { [weak self] authStatus in
            Task { @MainActor in
                guard let self else { return }
                guard authStatus == .authorized else {
                    self.errorMessage = "Hãy cấp quyền Nhận dạng giọng nói trong Cài đặt iPhone."
                    return
                }

                AVAudioSession.sharedInstance().requestRecordPermission { granted in
                    Task { @MainActor in
                        guard granted else {
                            self.errorMessage = "Hãy cấp quyền Micro trong Cài đặt iPhone."
                            return
                        }
                        self.beginRecordingSession(onTextUpdate: onTextUpdate)
                    }
                }
            }
        }
    }

    private func beginRecordingSession(onTextUpdate: @escaping (String) -> Void) {
        stopListening()

        guard let recognizer = speechRecognizer, recognizer.isAvailable else {
            errorMessage = "Nhận dạng giọng nói hiện không khả dụng trên thiết bị."
            return
        }

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.record, mode: .measurement, options: .duckOthers)
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            self.recognitionRequest = request

            let inputNode = audioEngine.inputNode
            let recordingFormat = inputNode.outputFormat(forBus: 0)
            inputNode.removeTap(onBus: 0)
            inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { buffer, _ in
                request.append(buffer)
            }

            audioEngine.prepare()
            try audioEngine.start()
            isListening = true

            recognitionTask = recognizer.recognitionTask(with: request) { [weak self] result, error in
                Task { @MainActor in
                    guard let self else { return }
                    if let result {
                        onTextUpdate(result.bestTranscription.formattedString)
                        if result.isFinal {
                            self.stopListening()
                        }
                    } else if error != nil {
                        self.stopListening()
                    }
                }
            }
        } catch {
            errorMessage = "Không thể mở Micro: \(error.localizedDescription)"
            stopListening()
        }
    }

    // MARK: - Text to Speech (Read AI Replies Aloud)

    func toggleSpeaking(messageID: UUID, text: String) {
        if speakingMessageID == messageID {
            stopSpeaking()
            return
        }

        stopListening()
        stopSpeaking()

        let cleaned = stripMarkdown(text)
        guard !cleaned.isEmpty else { return }

        do {
            let audioSession = AVAudioSession.sharedInstance()
            try audioSession.setCategory(.playback, mode: .spokenAudio, options: .duckOthers)
            try audioSession.setActive(true)
        } catch {
            // Continue even if session tuning fails
        }

        let utterance = AVSpeechUtterance(string: cleaned)
        utterance.voice = AVSpeechSynthesisVoice(language: "vi-VN") ?? AVSpeechSynthesisVoice(language: "en-US")
        utterance.rate = AVSpeechUtteranceDefaultSpeechRate
        utterance.pitchMultiplier = 1.0

        speakingMessageID = messageID
        synthesizer.speak(utterance)
    }

    func stopSpeaking() {
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
        }
        speakingMessageID = nil
    }

    private func stripMarkdown(_ raw: String) -> String {
        var result = raw
        // Remove fenced code blocks for smoother speech
        if let codeRegex = try? NSRegularExpression(pattern: "```[\\s\\S]*?```", options: []) {
            let range = NSRange(result.startIndex..., in: result)
            result = codeRegex.stringByReplacingMatches(in: result, options: [], range: range, withTemplate: " (đoạn mã code) ")
        }
        // Convert markdown links [title](url) -> title
        if let linkRegex = try? NSRegularExpression(pattern: "\\[([^\\]]+)\\]\\([^\\)]+\\)", options: []) {
            let range = NSRange(result.startIndex..., in: result)
            result = linkRegex.stringByReplacingMatches(in: result, options: [], range: range, withTemplate: "$1")
        }
        for token in ["**", "__", "##", "###", "#", "`", "•"] {
            result = result.replacingOccurrences(of: token, with: "")
        }
        return result.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}

extension VoiceManager: AVSpeechSynthesizerDelegate {
    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.speakingMessageID = nil
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        Task { @MainActor in
            self.speakingMessageID = nil
        }
    }
}
