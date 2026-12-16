# LiteTube (iOS 12+ / Swift UIKit)

App xem YouTube siêu nhẹ, không quảng cáo, phát nền khi tắt màn hình, dùng **Invidious API** (có tự động chuyển server dự phòng) và **SponsorBlock**.

## Tính năng có sẵn
- **Trang chủ / Thịnh hành:** Chọn khu vực (`VN`, `US`, `JP`, `KR`, `GB`), kéo xuống để làm mới.
- **Tìm kiếm:** Lưu từ khóa gần đây, cuộn tự tải thêm trang tiếp theo.
- **Trình phát video (`AVPlayer`):**
  - Không quảng cáo (phát raw stream URL).
  - Đổi chất lượng trực tiếp: `Tự động (HLS)`, `720p`, `360p`, `Chỉ âm thanh (M4A)`.
  - Phát nền khi tắt màn hình + điều khiển ngoài màn hình khóa (`MPNowPlayingInfoCenter`).
  - Tự bỏ qua đoạn tài trợ (**SponsorBlock** — bật/tắt trong Cài đặt).
  - Hiển thị mô tả (chạm để mở rộng), danh sách video liên quan, nút xem kênh.
- **Thư viện:** Yêu thích, Lịch sử xem, Kênh đang theo dõi (vuốt trái để xóa).
- **Cài đặt:** Đổi server Invidious, nhập server riêng, chọn chất lượng mặc định, xóa lịch sử / cache ảnh.

## Cách build file `.ipa` từ Windows (không cần máy Mac)
1. Tạo một repository mới trên GitHub (public hoặc private).
2. Đẩy toàn bộ thư mục `LiteTube` này lên nhánh `main`:
   ```powershell
   cd C:\Users\Ninh\.gemini\antigravity\scratch\LiteTube
   git init
   git add .
   git commit -m "Initial LiteTube"
   git branch -M main
   git remote add origin https://github.com/<ten-cua-ban>/<ten-repo>.git
   git push -u origin main
   ```
3. Mở tab **Actions** trên GitHub → chờ workflow **Build Unsigned IPA** chạy xong (khoảng 2–4 phút).
4. Vào run vừa xong → tải artifact **`LiteTube-unsigned-ipa`** (giải nén sẽ ra `LiteTube-unsigned.ipa`).

## Cách cài lên iPhone / iPad (iOS 12+)
- **Sideloadly (Windows):** Mở Sideloadly → kéo file `LiteTube-unsigned.ipa` vào → nhập Apple ID → nhấn **Start**.
- **TrollStore (nếu iOS hỗ trợ):** Gửi file `.ipa` sang máy và mở bằng TrollStore (cài vĩnh viễn không hết hạn).
- **Jailbreak:** Cài `AppSync Unified` rồi cài bằng Filza.

## Lưu ý
- Nếu một server Invidious công khai bị chậm hoặc chặn tạm thời, app sẽ tự thử các server dự phòng trong danh sách. Bạn cũng có thể tự nhập instance riêng tại **Cài đặt → Nhập server riêng**.
- Project chưa được compile thử trong môi trường Windows này; workflow GitHub Actions sẽ compile trực tiếp bằng `macos-14` + `xcodegen` + `xcodebuild`.
