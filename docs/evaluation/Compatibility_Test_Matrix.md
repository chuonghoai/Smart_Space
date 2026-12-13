# Ma trận Kiểm thử Tương thích Đa nền tảng & Đa môi trường – SmartSpace

Tài liệu này quy định các tổ hợp kiểm thử phục vụ đánh giá chỉ số `COMP-01` trên Web và Android APK thực tế.

---

## 1. Phạm vi môi trường hỗ trợ

| Nhóm | Môi trường | Phiên bản / Kích thước tham chiếu | Ứng dụng áp dụng |
|---|---|---|---|
| **Web Desktop** | Chrome / Edge | `1280×800` trở lên | `smartspace_admin` (chính), `smartspace_client`, `smartspace_staff` |
| **Web Mobile** | Chrome Mobile / Viewport | `390×844`, `412×915` | `smartspace_client`, `smartspace_staff`, `smartspace_admin` |
| **Android APK** | Thiết bị thật / Emulator | Android 8.0+ (API `>= 26`) | `SmartSpace.apk`, `SmartSpace Staff.apk`, `SmartSpace Admin.apk` |
| **Giao diện & Ngôn ngữ** | Theme & Locale | Light / Dark × Tiếng Việt (`vi`) / Tiếng Anh (`en`) | Toàn bộ 3 ứng dụng |

---

## 2. Checklist Ma trận Kiểm thử (`COMP-01`)

| Mã kiểm tra | Hạng mục kiểm thử | Môi trường | Điều kiện đạt | Trạng thái / Bằng chứng |
|---|---|---|---|---|
| `COMP-M01` | Khởi chạy, đăng nhập & responsive màn hình Auth/Home | Web Desktop (`1280×800`) & Mobile (`390×844`) | Không lỗi runtime (`pageerror`), không tràn/cắt nút chính | Tự động qua `SMP-346`, `SMP-347`, `SMP-351`, `SMP-356`, `SMP-371`–`373` |
| `COMP-M02` | Hiển thị đúng Light Mode và Dark Mode không mất tương phản | Widget Test + Thiết bị thật | Chữ/icon/badge đọc rõ trên cả 2 mode | Tự động phần widget (`SMP-006`, `007`, `058`, `083`, `084`, `087`); cần tick kiểm tra thiết bị thật khi nghiệm thu |
| `COMP-M03` | Chuyển đổi song ngữ Tiếng Việt ↔ Tiếng Anh đồng bộ API | Client, Staff, Admin | Giao diện đổi ngay + thông điệp/lỗi từ Backend đổi theo `Accept-Language`/user language | *Chưa ghi nhận biên bản nghiệm thu cuối kỳ* |
| `COMP-M04` | Bản đồ Mapbox Native SDK (Android) vs Mapbox GL JS (Web) & lớp H3 | Android APK + Chrome Desktop | Hiển thị marker cluster, mở sheet cụm điểm và lớp mật độ H3 không crash | *Chưa ghi nhận biên bản nghiệm thu thiết bị thật* |
| `COMP-M05` | GPS định kỳ & Foreground Service khi gửi SOS ở chế độ nền | Android APK (thiết bị thật) | Tọa độ tiếp tục cập nhật mỗi 15s khi tắt màn hình/chuyển app | *Chưa ghi nhận biên bản nghiệm thu thiết bị thật* |
| `COMP-M06` | Thông báo đẩy FCM khi ứng dụng chạy nền hoặc đã đóng hoàn toàn | Android APK (thiết bị thật) | Nhận thông báo trên thanh trạng thái và điều hướng đúng màn hình khi chạm | *Chưa ghi nhận biên bản nghiệm thu thiết bị thật* |
| `COMP-M07` | Cuộc gọi thoại WebRTC Audio (loa trong/ngoài, tắt/mở mic) | Android APK ↔ Web / Android | Kết nối âm thanh hai chiều ổn định trong cùng mạng Wi-Fi (và qua Coturn nếu bật 4G) | *Chưa ghi nhận biên bản nghiệm thu thiết bị thật* |

---

## 3. Biên bản ghi nhận nghiệm thu thiết bị *(Điền khi thực hiện)*

| Ngày kiểm thử | Thiết bị / Trình duyệt | Hệ điều hành | Kết quả đạt / Tổng hạng mục | Minh chứng (Ảnh/Video/Log) | Người kiểm thử |
|---|---|---|---:|---|---|
| _/_/_ | | | _ / 7 | | |
