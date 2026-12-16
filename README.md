# LiteTube

[Tiếng Việt](#tiếng-việt) | [English](#english)

---

## Tiếng Việt

**LiteTube** là ứng dụng xem YouTube siêu nhẹ viết bằng **Swift (UIKit)** dành cho **iOS 12.2+** (tối ưu từ iPhone SE 2016 đến các máy đời mới). App không quảng cáo, hỗ trợ phát nền khi tắt màn hình, thu nhỏ kiểu mini-player và chạy trực tiếp từ iPhone không cần server trung gian.

### Ảnh demo thực tế *(đã test trực tiếp trên máy iPhone SE 2016)*

| Khám phá | Shorts | Tìm kiếm | Thư viện | Cài đặt |
| :---: | :---: | :---: | :---: | :---: |
| ![Khám phá](screenshots/01-home.jpg) | ![Shorts](screenshots/02-shorts.jpg) | ![Tìm kiếm](screenshots/03-search.png) | ![Thư viện](screenshots/04-library.png) | ![Cài đặt](screenshots/05-settings.jpg) |

### Tính năng chính
- **Tự chủ trên iPhone (Direct InnerTube) + Invidious dự phòng:** Gọi thẳng YouTube InnerTube (`/search`, `/next`, `/browse`) ngay trên thiết bị, không lo server công khai chết hay giới hạn IP; tự động chuyển sang Invidious (và tự dò instance sống qua `api.invidious.io`) nếu cần.
- **Không quảng cáo & SponsorBlock:** Phát video sạch quảng cáo, tích hợp **SponsorBlock** tự động bỏ qua đoạn tài trợ/intro/outro.
- **Phát nền & Mini-Player:** Giữ tiếng khi vuốt thoát app hoặc khóa màn hình (kèm điều khiển Lock Screen); vuốt thanh trên xuống để thu nhỏ video nằm gọn trên thanh Tab Bar.
- **Shorts toàn màn hình:** Vuốt dọc mượt với 1 `WKWebView` dùng chung, nạp sẵn thumbnail, cá nhân hóa theo sở thích và nút mở sang trình phát đầy đủ.
- **Cá nhân hóa & Tiện ích:**
  - Chọn **12 chủ đề sở thích** kết hợp thống kê kênh hay xem & lịch sử tìm kiếm.
  - **Cache 0ms (`FeedCache`)** hiển thị ngay danh sách đã lưu rồi cập nhật ngầm.
  - **Tốc độ phát** (`0.75x` – `2x`) và **Hẹn giờ tắt** (`15p` / `30p` / `45p` / `60p`).
  - **Import kênh (`subscriptions.csv`)** từ Google Takeout ngay trong Thư viện hoặc Cài đặt.
- **Siêu nhẹ (~200 KB):** Compile trực tiếp bằng `swiftc` trên macOS Big Sur+ (Xcode 12.5 / 13.2.1+), xuất song song cả `.ipa` và `.tipa` (TrollStore).

### Build `.ipa` & `.tipa` trên macOS (Big Sur+)
```bash
git clone weans@100.124.14.118:git/LiteTube
cd LiteTube
bash scripts/build-on-mac.sh
```
File xuất ra:
- `build/LiteTube-unsigned.ipa` — cài qua Sideloadly / AltStore / AppSync
- `build/LiteTube.tipa` — cài trực tiếp qua TrollStore

*(Nếu cần build cho iOS 12.0–12.1 có kèm Swift runtime: `MIN_IOS=12.0 bash scripts/build-on-mac.sh`.)*

### Liên hệ
- **Tác giả:** WeansHHN — [Website](https://hhnios.io.vn)
- **Kênh Telegram:** [t.me/hhn_ios](https://t.me/hhn_ios)
- **Liên hệ trực tiếp:** [t.me/vaicaunoicokhiennguoithay_doi](https://t.me/vaicaunoicokhiennguoithay_doi)

---

## English

**LiteTube** is a lightweight, ad-free **Swift (UIKit)** YouTube client for **iOS 12.2+** (tuned for both compact devices like iPhone SE 2016 and modern iPhones). It supports background audio playback, a YouTube-style persistent mini-player, vertical Shorts, and runs directly from the user's device without requiring an external backend.

### Screenshots *(tested on iPhone SE 2016)*

| Explore | Shorts | Search | Library | Settings |
| :---: | :---: | :---: | :---: | :---: |
| ![Explore](screenshots/01-home.jpg) | ![Shorts](screenshots/02-shorts.jpg) | ![Search](screenshots/03-search.png) | ![Library](screenshots/04-library.png) | ![Settings](screenshots/05-settings.jpg) |

### Key Features
- **On-Device InnerTube Engine + Invidious Fallback:** Queries YouTube InnerTube endpoints (`/search`, `/next`, `/browse`) directly from the iPhone, with automatic failover to Invidious (plus live instance discovery via `api.invidious.io`).
- **Ad-Free & SponsorBlock:** Strips ad overlays and automatically skips sponsored/intro/outro segments using SponsorBlock.
- **Background Playback & Persistent Mini-Player:** Keeps audio playing when backgrounded or screen-locked (`MPRemoteCommandCenter`), and minimizes into a docked bar above the tab bar on swipe-down.
- **Full-Screen Shorts:** Vertical paging feed powered by a single warm `WKWebView`, thumbnail prefetching, topic personalization, and one-tap switch to the full player.
- **Personalization & Playback Tools:**
  - **12 selectable interest topics** blended with watch history and top creators.
  - **0ms Stale-While-Revalidate Cache (`FeedCache`)** for instant feed rendering.
  - **Playback Speed** (`0.75x` – `2x`) and **Sleep Timer** (`15m` / `30m` / `45m` / `60m`).
  - **Google Takeout `subscriptions.csv` Importer** via native document picker.
- **Ultra-Light (~200 KB):** Compiles directly with `swiftc` (no Homebrew/XcodeGen required on macOS Big Sur+ / Xcode 13.2.1+), producing both `.ipa` and `.tipa` (TrollStore).

### Build `.ipa` & `.tipa` on macOS (Big Sur+)
```bash
git clone weans@100.124.14.118:git/LiteTube
cd LiteTube
bash scripts/build-on-mac.sh
```
Outputs:
- `build/LiteTube-unsigned.ipa` — install via Sideloadly / AltStore / AppSync
- `build/LiteTube.tipa` — install directly via TrollStore

*(For iOS 12.0–12.1 devices needing bundled Swift 5 runtime libraries: `MIN_IOS=12.0 bash scripts/build-on-mac.sh`.)*

### Contact
- **Developer:** WeansHHN — [Website](https://hhnios.io.vn)
- **Telegram Channel:** [t.me/hhn_ios](https://t.me/hhn_ios)
- **Direct Contact:** [t.me/vaicaunoicokhiennguoithay_doi](https://t.me/vaicaunoicokhiennguoithay_doi)
