# Gemini Bubble (iOS)

Ứng dụng chatbot AI **Gemini** cho iPhone/iPad viết bằng **SwiftUI**, tích hợp:
- **Bong bóng chat nổi kiểu Messenger** trong ứng dụng (kéo thả tự do, tự động hít vào 2 cạnh màn hình, chạm để bung khung chat nhanh).
- **Gọi nhanh Gemini nổi trên MỌI ứng dụng** (Zalo, Facebook, Safari...) thông qua **Apple Shortcuts (`Hỏi Gemini`)** kết hợp **Chạm 2 lần mặt lưng (Back Tap)** hoặc **Nút Action**.
- **Lưu Gemini API Key an toàn** trong iOS Keychain.
- **Tự động build ra file `.ipa` trên mây (không cần máy Mac)** bằng GitHub Actions.

---

## Bước 1: Lấy Gemini API Key miễn phí
1. Truy cập: https://aistudio.google.com/apikey
2. Đăng nhập bằng tài khoản Google → bấm **Create API key**.
3. Lưu lại chuỗi API Key để lát nữa dán vào mục **Cài đặt** trong app trên iPhone.

---

## Bước 2: Build file `.ipa` tự động trên GitHub (không cần macOS)
1. Tạo một tài khoản miễn phí tại https://github.com (nếu chưa có).
2. Tạo một Repository mới (ví dụ tên là `GeminiBubble`, chọn **Public** để dùng miễn phí không giới hạn phút GitHub Actions, hoặc **Private** nếu muốn).
3. Đẩy toàn bộ thư mục dự án này lên GitHub. Nếu máy Windows có sẵn Git, mở PowerShell trong thư mục `GeminiBubble` và chạy:
   ```powershell
   git init
   git add .
   git commit -m "Initial GeminiBubble iOS app"
   git branch -M main
   git remote add origin https://github.com/<TEN_GITHUB_CUA_BAN>/GeminiBubble.git
   git push -u origin main
   ```
   *(Nếu không quen dùng Git, bạn có thể dùng **GitHub Desktop** trên Windows để upload thư mục này lên repo.)*
4. Trên trình duyệt, vào repo của bạn → bấm tab **Actions** → chọn workflow **Build Unsigned iOS IPA**.
5. Đợi khoảng **3–5 phút** để máy chủ macOS của GitHub biên dịch xong (hiện dấu tích xanh ✅).
6. Kéo xuống mục **Artifacts** → bấm vào **GeminiBubble-IPA** để tải file ZIP về, giải nén ra sẽ thấy file **`GeminiBubble.ipa`**.

---

## Bước 3: Cài file `GeminiBubble.ipa` lên iPhone từ Windows
1. Tải và cài **Sideloadly** (miễn phí): https://sideloadly.io (cần cài thêm iTunes & iCloud bản web của Apple trên Windows nếu Sideloadly yêu cầu).
2. Cắm iPhone vào máy tính Windows bằng cáp USB → chọn **Tin cậy (Trust)** trên iPhone.
3. Mở Sideloadly:
   - Kéo thả file **`GeminiBubble.ipa`** vào ô IPA.
   - Nhập **Apple ID** của bạn → bấm **Start**.
4. Sau khi cài xong, trên iPhone vào:
   - **Cài đặt → Cài đặt chung → Quản lý VPN & Thiết bị** → chọn tài khoản Apple ID của bạn → bấm **Tin cậy (Trust)**.
   - *(iOS 16+)* Nếu máy yêu cầu bật **Chế độ nhà phát triển (Developer Mode)**: vào **Cài đặt → Quyền riêng tư & Bảo mật → Chế độ nhà phát triển → Bật** và khởi động lại máy.
5. Mở app **Gemini Bubble** → vào tab **Cài đặt** → dán **Gemini API Key** vào là dùng được ngay!

*(Lưu ý: Khi cài bằng Apple ID miễn phí, app có hạn 7 ngày và cần ký lại. Nếu muốn tự gia hạn trên iPhone qua Wi-Fi không cần cắm máy tính, bạn có thể dùng **SideStore**.)*

---

## Bước 4: Cài gọi nhanh Gemini nổi trên mọi ứng dụng (giống bong bóng Android)
1. Mở **Cài đặt** trên iPhone → **Trợ năng (Accessibility)** → **Cảm ứng (Touch)** → **Chạm vào mặt sau (Back Tap)**.
2. Chọn **Chạm hai lần (Double Tap)** (hoặc **Chạm ba lần**).
3. Kéo xuống phần **Phím tắt (Shortcuts)** → chọn **`Hỏi Gemini`**.
4. Từ giờ, dù bạn đang ở Zalo, Facebook hay Safari, chỉ cần **gõ 2 lần vào mặt lưng iPhone** → khung nhập câu hỏi Gemini sẽ bật nổi ngay trên màn hình hiện tại, trả lời xong và tự động sao chép kết quả vào bộ nhớ tạm để bạn dán ngay!
