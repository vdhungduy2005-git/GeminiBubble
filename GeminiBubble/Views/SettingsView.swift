import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var store: ChatStore
    @State private var showKey = false
    @State private var savedBanner = false

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    HStack {
                        if showKey {
                            TextField("Dán Gemini API Key vào đây...", text: $store.apiKey)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        } else {
                            SecureField("Dán Gemini API Key vào đây...", text: $store.apiKey)
                                .textInputAutocapitalization(.never)
                                .autocorrectionDisabled()
                        }

                        Button {
                            showKey.toggle()
                        } label: {
                            Image(systemName: showKey ? "eye.slash" : "eye")
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }

                    Link(destination: URL(string: "https://aistudio.google.com/apikey")!) {
                        Label("Lấy Gemini API Key miễn phí (Google AI Studio)", systemImage: "safari")
                    }
                } header: {
                    Text("Kết nối Gemini API")
                } footer: {
                    Text("API Key được lưu an toàn trong iOS Keychain trên thiết bị của bạn và chỉ gửi trực tiếp tới máy chủ Google Gemini.")
                }

                Section("Mô hình AI (Model)") {
                    Picker("Chọn model", selection: $store.selectedModel) {
                        ForEach(GeminiModelOption.presets) { option in
                            Text(option.displayName).tag(option.id)
                        }
                    }

                    TextField("Hoặc nhập tên model tùy chỉnh", text: $store.selectedModel)
                        .textInputAutocapitalization(.never)
                        .autocorrectionDisabled()
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }

                Section {
                    Picker("Chế độ chuyên gia", selection: $store.assistantMode) {
                        ForEach(AssistantMode.allCases) { mode in
                            Label(mode.title, systemImage: mode.iconName).tag(mode)
                        }
                    }

                    TextEditor(text: $store.systemPrompt)
                        .frame(minHeight: 80)
                } header: {
                    Text("Chế độ trợ lý & System Prompt tùy chỉnh")
                } footer: {
                    Text("Ô văn bản trên sẽ được áp dụng khi bạn chọn chế độ \"Tùy chỉnh\".")
                }

                Section("Tính năng thông minh") {
                    Toggle("Tìm kiếm Google thời gian thực", isOn: $store.enableGoogleSearch)
                    Toggle("Chế độ chữ chạy (Streaming)", isOn: $store.enableStreaming)
                    Toggle("Hiện bong bóng chat nổi trong app", isOn: $store.showFloatingBubble)
                    Toggle("Phím tắt trả lời súc tích vừa khung", isOn: $store.conciseShortcutReply)
                    Toggle("Tự sao chép câu trả lời khi gọi từ Phím tắt", isOn: $store.autoCopyShortcutReply)
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("4 phím tắt có sẵn để gắn vào AssistiveTouch hoặc Chạm mặt lưng:")
                            .font(.subheadline.weight(.semibold))

                        Text("• \"Hỏi Gemini\": nhập câu hỏi (tùy chọn kèm ảnh) ngay trên mọi app.")
                        Text("• \"Hỏi Gemini bằng ảnh\": nhận 1 hoặc nhiều ảnh từ bước Chọn ảnh trong Album.")
                        Text("• \"Hỏi Gemini ảnh mới nhất\": tự động lấy ảnh vừa chụp / chụp màn hình trong Album để hỏi 1 chạm!")
                        Text("• \"Hỏi Gemini từ bộ nhớ tạm\": tự lấy chữ hoặc ảnh vừa Copy để hỏi 1 chạm!")

                        Text("Mẹo mở Album Ảnh trong Phím tắt: Mở app Phím tắt (Shortcuts) → dấu + → Thêm 2 bước: (1) Chọn ảnh → (2) Hỏi Gemini bằng ảnh.")
                            .padding(.top, 2)
                    }
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .padding(.vertical, 4)
                } header: {
                    Text("Gọi Gemini nổi ngoài màn hình")
                }
                Section {
                    HStack {
                        Text("Phiên bản")
                        Spacer()
                        Text("v2.3 (Snippet gọn đẹp & Quick Look)")
                            .foregroundColor(.secondary)
                    }
                    .font(.footnote)
                }
            }
            .navigationTitle("Cài đặt")
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    if savedBanner {
                        Text("Đã lưu")
                            .font(.caption.weight(.semibold))
                            .foregroundColor(.green)
                    }
                }
            }
            .onChange(of: store.apiKey) { _ in
                flashSaved()
            }
        }
    }

    private func flashSaved() {
        savedBanner = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.2) {
            savedBanner = false
        }
    }
}
