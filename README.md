# Gemini Bubble (iOS)

Ứng dụng trợ lý AI **Gemini** dành cho iPhone/iPad (iOS 16+) viết bằng **SwiftUI** thuần — nhẹ, bảo mật, kết nối trực tiếp tới Google Gemini API bằng khóa cá nhân của bạn và hỗ trợ gọi nhanh nổi trên mọi ứng dụng qua **AssistiveTouch / Back Tap / Apple Shortcuts**.

> **Tải file `.ipa` mới nhất (không cần đăng nhập GitHub):**  
> 👉 [Tải GeminiBubble.ipa tại Releases](https://github.com/vodanghungduy28-hue/GeminiBubble/releases/latest)

---

## Tính năng nổi bật (v2.3)

- **Bong bóng chat nổi kiểu Messenger** ngay trong app: kéo thả tự do, tự hít 2 mép màn hình, chạm để bung khung chat nhanh.
- **5 Chế độ chuyên gia 1 chạm:** *Đa năng*, *Chuyên gia IT*, *Dịch thuật*, *Tóm tắt*, và *Tùy chỉnh (System Prompt riêng)*.
- **Gửi hình ảnh & tệp đa phương tiện:**
  - Chọn **1 hoặc nhiều ảnh (tối đa 4 ảnh)** từ **Thư viện / Album điện thoại**, **Chụp ảnh Camera**, hoặc **Dán ảnh từ bộ nhớ tạm**.
  - Đính kèm trực tiếp tệp **PDF** và các tệp **Code / Văn bản** (`.py`, `.swift`, `.js`, `.json`, `.txt`, `.log`, `.md`...).
- **Khung Code Block tối màu + nút `Copy Code` riêng từng đoạn** cho lập trình viên và ngành CNTT.
- **Giọng nói tiếng Việt (Micro & Loa):** Nói trực tiếp để nhập câu hỏi và bấm nút **Đọc** để nghe AI đọc lại câu trả lời.
- **Tìm kiếm Google thời gian thực & nhận biết ngày giờ hiện tại:** Hỗ trợ tra cứu thông tin mới kèm **Nguồn tham khảo** (có công tắc bật/tắt trong Cài đặt).
- **4 Phím tắt Apple Shortcuts tích hợp sẵn:**
  1. **`Hỏi Gemini`** — Gọi khung hỏi-đáp nổi trên bất kỳ ứng dụng nào.
  2. **`Hỏi Gemini bằng ảnh`** — Nhận 1 hoặc nhiều ảnh từ bước *Chọn ảnh* trong Album để phân tích.
  3. **`Hỏi Gemini ảnh mới nhất`** — Tự lấy ngay tấm ảnh vừa chụp / vừa chụp màn hình trong Album Ảnh chỉ với 1 chạm.
  4. **`Hỏi Gemini từ bộ nhớ tạm`** — Tự đọc đoạn chữ hoặc hình ảnh bạn vừa Copy để giải thích/dịch ngay.
- **Bảo mật tuyệt đối:** Gemini API Key được lưu trong **iOS Keychain** ngay trên máy bạn và gửi trực tiếp tới máy chủ Google, không qua bất kỳ server trung gian nào.

---

## Hướng dẫn tải và cài đặt lên iPhone

### Bước 1: Tải file `GeminiBubble.ipa`
Vào trang **[Releases (Latest)](https://github.com/vodanghungduy28-hue/GeminiBubble/releases/latest)** và tải file **`GeminiBubble.ipa`** về iPhone hoặc máy tính.

### Bước 2: Ký và cài lên iPhone
Bạn có thể dùng bất kỳ công cụ sideload iOS nào:
- **Trên iPhone trực tiếp (không cần máy tính):** Dùng **KSign**, **ESign**, **Feather** (với chứng chỉ cá nhân/doanh nghiệp) hoặc **SideStore** (Apple ID miễn phí, tự gia hạn qua Wi-Fi mỗi 7 ngày).
- **Từ máy tính Windows/Mac:** Dùng **[Sideloadly](https://sideloadly.io)** hoặc **AltStore**, cắm cáp USB vào iPhone → kéo thả `GeminiBubble.ipa` → nhập Apple ID → bấm **Start**.
- Sau khi cài xong, vào **Cài đặt iPhone → Cài đặt chung → Quản lý VPN & Thiết bị** → chọn chứng chỉ/Apple ID → bấm **Tin cậy (Trust)**. *(Nếu iOS yêu cầu, bật thêm **Chế độ nhà phát triển** tại Cài đặt → Quyền riêng tư & Bảo mật).*

### Bước 3: Lấy và nhập Gemini API Key (Miễn phí)
1. Truy cập **[Google AI Studio](https://aistudio.google.com/apikey)** và đăng nhập tài khoản Google cá nhân.
2. Bấm **Create API key** → sao chép khóa API.
3. Mở app **Gemini Bubble** → vào tab **Cài đặt** → dán API Key vào ô **Kết nối Gemini API**.
4. Chọn model phù hợp (`gemini-3.5-flash-lite` cho tốc độ nhanh hoặc `gemini-3.8-flash` cho suy luận sâu / CNTT).

---

## Cách gọi Gemini nổi trên MỌI ứng dụng (giống bong bóng Android)

### Cách 1: Biến nút Home ảo (AssistiveTouch) thành Bong bóng Gemini
1. Vào **Cài đặt iPhone → Trợ năng (Accessibility) → Cảm ứng (Touch) → AssistiveTouch** → gạt **Bật**.
2. Vào **Tác vụ tùy chỉnh** → chọn **Chạm một lần** (hoặc **Chạm hai lần**).
3. Kéo xuống phần **Phím tắt (Shortcuts)** → chọn một trong 4 phím tắt của Gemini Bubble (ví dụ: **`Hỏi Gemini`**, **`Hỏi Gemini ảnh mới nhất`**, hoặc **`Hỏi Gemini từ bộ nhớ tạm`**).

*(Ngoài ra bạn cũng có thể gắn vào **Chạm vào mặt sau / Back Tap** hoặc **Nút Action** trên iPhone 15 Pro trở lên).*

### Cách 2: Mẹo đọc câu trả lời dài có thanh cuộn (Quick Look) & Chọn ảnh từ Album
Nếu muốn chọn nhiều ảnh trực tiếp từ **Album Ảnh** hoặc đọc câu trả lời siêu dài có **thanh cuộn lên xuống**:
1. Mở app **Phím tắt (Shortcuts)** có sẵn trên iPhone → bấm **`+`** tạo phím tắt mới.
2. Ghép các bước tùy nhu cầu:
   - *Hỏi bằng chữ + cuộn đọc thoải mái:* **(1) Hỏi Gemini** → **(2) Xem nhanh (Quick Look)**
   - *Chọn ảnh từ Album + cuộn đọc thoải mái:* **(1) Chọn ảnh (Select Photos)** → **(2) Hỏi Gemini bằng ảnh** → **(3) Xem nhanh (Quick Look)**
3. Gán phím tắt vừa tạo vào **AssistiveTouch** hoặc **Chạm mặt lưng**.

---

## Dành cho lập trình viên (Tự chỉnh sửa & Build `.ipa` không cần Mac)

Dự án sử dụng **XcodeGen** (`project.yml`) và **GitHub Actions** (`macos-15`) để tự động biên dịch file `.ipa` unsigned:
1. Bấm **Fork** repository này về tài khoản GitHub của bạn.
2. Chỉnh sửa mã nguồn trong thư mục `GeminiBubble/`.
3. Push lên nhánh `main` (hoặc chạy thủ công tại tab **Actions → Build Unsigned iOS IPA → Run workflow**).
4. Tải file `GeminiBubble.ipa` mới trong mục **Releases** hoặc **Actions → Artifacts**.

### Yêu cầu hệ thống
- iOS 16.0 trở lên (iPhone / iPad)
- Không sử dụng thư viện bên thứ ba (100% SwiftUI, Foundation, Security, PhotosUI, Speech, AVFoundation, AppIntents).
