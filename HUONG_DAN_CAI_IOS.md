# Hướng Dẫn Build & Cài App Native iOS / iPadOS (`TramChiHuyDuAn.ipa`)

Vì máy chủ chính chạy **Windows** (không có macOS / Xcode), bộ mã nguồn **100% SwiftUI Native (iOS 16+, Universal iPhone & iPad)** trong thư mục `project-hub\ios-app\` được cấu hình để **tự biên dịch file `.ipa` trên máy Mac cloud miễn phí của GitHub Actions** (`macos-latest`).

---

## Bước 1 — Build file `TramChiHuyDuAn.ipa` (~2 phút, miễn phí)

1. Tạo một repository **trống** trên GitHub (ví dụ `tram-chi-huy-ios`, có thể để **Private** hay **Public** đều được — GitHub Actions miễn phí có sẵn máy Mac cho repo Public, còn Private được tặng phút build hàng tháng). **Không** tick thêm README hay `.gitignore`.
2. Mở PowerShell tại thư mục `project-hub\ios-app\` và chạy:
   ```powershell
   .\build_ipa_cloud.ps1 -RepoUrl "https://github.com/<ten-ban>/tram-chi-huy-ios.git"
   ```
   *(Script chỉ khởi tạo git **riêng bên trong `project-hub\ios-app\`**, tuyệt đối không đụng hay đẩy video/file mật khẩu/`hub_settings.json` từ workspace cha lên GitHub).*
3. Chờ ~2 phút cho workflow **Build iOS IPA** chạy xanh trên tab **Actions**.
4. Tải file `TramChiHuyDuAn.ipa` từ mục **Releases → `ios-latest`** (hoặc giải nén artifact `TramChiHuyDuAn-iOS-IPA` trong tab Actions).

---

## Bước 2 — Cài lên iPhone / iPad & Tự Động Gia Hạn 7 Ngày

Chọn 1 trong 2 cách (cả 2 đều miễn phí, **tự gia hạn ngầm**, không cần cắm cáp mỗi tuần):

### Cách A (Khuyên dùng) — **SideStore** (tự gia hạn không cần bật PC)
1. Cài **SideStore** lên iPhone/iPad lần đầu bằng PC Windows (theo trang chủ sidestore.io) và bật **Chế độ nhà phát triển (Developer Mode)** trong *Cài đặt → Quyền riêng tư & Bảo mật*.
2. Mở **SideStore** → chuyển qua tab **My Apps** → bấm dấu **`+`** → chọn file `TramChiHuyDuAn.ipa` vừa tải.
3. Về sau, chỉ cần bật VPN nội bộ của SideStore (`StosVPN` / `WireGuard`) — SideStore sẽ tự ký lại app ngay trên iPhone/iPad dù bạn đang ở ngoài hay tắt PC. Có thể thêm Automation trong *Phím tắt (Shortcuts)* để tự refresh mỗi ngày.

### Cách B — **AltStore + AltServer** (tự gia hạn qua Wi-Fi với chính PC này)
1. Cài **AltServer** trên PC Windows và cài **AltStore** lên iPhone/iPad lần đầu qua cáp USB (bật *Wi-Fi Sync* trong iTunes / Apple Devices).
2. Khi iPhone/iPad bắt chung Wi-Fi với PC đang mở AltServer, AltStore tự làm mới chứng chỉ ngầm mỗi tuần.

*(Lưu ý của Apple cho Apple ID miễn phí: tối đa 3 app cài ngoài cùng lúc — riêng SideStore/AltStore chiếm 1 suất nên bạn còn 2 suất).*

---

## Bước 3 — (Tùy chọn) Cho phép tải trực tiếp từ Trạm Chỉ Huy

Sau khi tải được `TramChiHuyDuAn.ipa`, chép vào đúng đường dẫn:
```text
c:\Users\ADMIN\Desktop\somethinglikethis\project-hub\ios-app\TramChiHuyDuAn.ipa
```
Khi đó bạn (hoặc bất kỳ thiết bị iOS nào qua Tailscale/LAN) có thể tải thẳng tại `https://company-pc.tail409fdf.ts.net/downloads/TramChiHuyDuAn.ipa` hoặc bấm **Mở bằng SideStore** ngay trong bảng *Từ xa / Cài App* của Trạm Chỉ Huy.

---

## Lưu ý khi mở app lần đầu trên iPhone / iPad
- App sẽ hỏi quyền **Mạng cục bộ (Local Network)** — bấm **Cho phép** để tự dò PC qua Wi-Fi / LAN song song với Tailscale HTTPS.
- Toàn bộ giao diện chính (`Điều hành Server`, `Sản xuất & Kênh`, `Bàn Agent Dự Án` 2 cột trên iPad, `Hạn mức & Hệ thống`, Markdown bảng/code block, âm báo native) là **100% SwiftUI Native**. Chỉ khi bạn bấm nút **`↗ Mở UI`** trên từng server con thì app mới mở màn hình `WKWebView` phụ đã gắn sẵn cookie đăng nhập.
