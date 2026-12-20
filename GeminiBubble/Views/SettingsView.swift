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

                Section("Tính cách trợ lý (System Prompt)") {
                    TextEditor(text: $store.systemPrompt)
                        .frame(minHeight: 80)
                }

                Section("Bong bóng chat & Phím tắt mọi ứng dụng") {
                    Toggle("Hiện bong bóng chat nổi trong app", isOn: $store.showFloatingBubble)
                    Toggle("Tự sao chép câu trả lời khi gọi từ Phím tắt", isOn: $store.autoCopyShortcutReply)
                }

                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        Text("Cách gọi Gemini nổi trên MỌI ứng dụng (Zalo, Facebook, Safari...):")
                            .font(.subheadline.weight(.semibold))

                        Text("1. Vào Cài đặt iPhone → Trợ năng → Cảm ứng → Chạm vào mặt sau (Back Tap).")
                        Text("2. Chọn Chạm hai lần (hoặc Chạm ba lần).")
                        Text("3. Kéo xuống mục Phím tắt (Shortcuts) → chọn \"Hỏi Gemini\".")
                        Text("4. Từ nay đang dùng bất kỳ app nào, chỉ cần gõ 2 lần mặt lưng iPhone là khung hỏi Gemini bật nổi ngay trên màn hình!")
                    }
                    .font(.footnote)
                    .foregroundColor(.secondary)
                    .padding(.vertical, 4)
                } header: {
                    Text("Mẹo gọi nhanh giống bong bóng Android")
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
