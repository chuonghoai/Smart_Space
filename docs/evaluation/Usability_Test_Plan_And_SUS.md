# Kế hoạch Kiểm thử Khả năng Sử dụng (Usability Testing) & Khảo sát SUS – SmartSpace

Tài liệu này cung cấp bộ quy trình, kịch bản tác vụ và biểu mẫu khảo sát **System Usability Scale (SUS)** phục vụ đánh giá hai chỉ số `USAB-01` (Tỷ lệ hoàn thành tác vụ) và `USAB-02` (Điểm hài lòng sử dụng).

---

## 1. Đối tượng và Điều kiện thực hiện

- **Số lượng người tham gia tối thiểu:** `>= 6` người (tối thiểu `2` người cho mỗi vai trò: Cư dân/Client, Nhân viên/Staff, Quản trị viên/Admin).
- **Thiết bị & Môi trường:**
  - Client & Staff: Thiết bị Android cài bản `apk_release/SmartSpace.apk` và `apk_release/SmartSpace Staff.apk` (hoặc bản Flutter Web trên trình duyệt di động).
  - Admin: Trình duyệt Desktop (`1280×800`) truy cập Flutter Web hoặc `apk_release/SmartSpace Admin.apk`.
- **Nguyên tắc quan sát:** Người điều phối không hướng dẫn thao tác chi tiết trong lúc người thử nghiệm thực hiện tác vụ; chỉ ghi nhận kết quả hoàn thành/thất bại, thời gian và số lần thao tác nhầm.

---

## 2. Kịch bản tác vụ chuẩn hóa (`USAB-01`)

### Nhóm A — Vai trò Người dùng phản ánh (Client)
| Mã tác vụ | Nội dung tác vụ | Điều kiện hoàn thành | Giới hạn thời gian |
|---|---|---|---:|
| `T-C01` | Đăng nhập và tạo một phản ánh sự cố mới kèm ảnh và tọa độ trên bản đồ | Phản ánh hiển thị trong *Phản ánh của tôi* ở trạng thái `Đang chờ` | 180s |
| `T-C02` | Xem bản đồ sự cố, bật lớp mật độ H3 và mở chi tiết một phản ánh | Mở được popup/chi tiết phản ánh từ bản đồ | 90s |
| `T-C03` | Thêm 1 liên hệ khẩn cấp và kiểm tra màn hình kích hoạt đếm ngược SOS (hủy trong 5s) | Lưu được liên hệ và hủy đếm ngược SOS an toàn | 120s |
| `T-C04` | Gửi 1 tin nhắn trao đổi và đánh giá nghiệm thu 1 phản ánh đã xử lý | Tin nhắn hiển thị và trạng thái đánh giá được lưu | 120s |

### Nhóm B — Vai trò Nhân viên xử lý (Staff)
| Mã tác vụ | Nội dung tác vụ | Điều kiện hoàn thành | Giới hạn thời gian |
|---|---|---|---:|
| `T-S01` | Xem công việc được giao trên bảng điều khiển và mở vị trí sự cố trên bản đồ | Mở đúng chi tiết công việc và xem được điểm trên bản đồ | 90s |
| `T-S02` | Cập nhật hoàn tất xử lý phản ánh kèm ghi chú và ảnh minh chứng | Trạng thái phản ánh chuyển sang `Đã xử lý` | 150s |
| `T-S03` | Gửi yêu cầu nhờ đồng nghiệp hỗ trợ xử lý (`Delegation`) và trao đổi qua chat | Yêu cầu ủy quyền xuất hiện ở tab `Đã nhờ` | 120s |

### Nhóm C — Vai trò Quản trị viên (Admin)
| Mã tác vụ | Nội dung tác vụ | Điều kiện hoàn thành | Giới hạn thời gian |
|---|---|---|---:|
| `T-A01` | Xem bảng điều khiển tổng quan, kiểm tra cảnh báo thông minh và phân công 1 phản ánh chờ xử lý | Phản ánh chuyển sang `Đang xử lý` và gán đúng nhân viên | 120s |
| `T-A02` | Mở bản đồ không gian, kiểm tra lớp mật độ / điểm nóng và mô phỏng cấu hình Auto-Assign | Xem được danh sách ứng viên gợi ý khi mô phỏng | 120s |
| `T-A03` | Truy cập Trung tâm SOS và kiểm tra danh sách tín hiệu SOS | Xem được chi tiết và lộ trình một tín hiệu SOS | 90s |

---

## 3. Biểu mẫu Khảo sát SUS 10 câu (`USAB-02`)

Thang điểm Likert 5 mức: `1 = Hoàn toàn không đồng ý` → `5 = Hoàn toàn đồng ý`.

1. Tôi nghĩ rằng mình sẽ muốn sử dụng hệ thống SmartSpace thường xuyên.
2. Tôi thấy hệ thống phức tạp một cách không cần thiết.
3. Tôi thấy hệ thống dễ sử dụng.
4. Tôi nghĩ rằng mình cần sự hỗ trợ của nhân viên kỹ thuật mới có thể sử dụng được hệ thống này.
5. Tôi thấy các chức năng trong hệ thống được tích hợp rất tốt với nhau.
6. Tôi thấy hệ thống có quá nhiều điểm thiếu nhất quán.
7. Tôi nghĩ rằng hầu hết mọi người sẽ học cách sử dụng hệ thống này rất nhanh.
8. Tôi thấy hệ thống rất rườm rà/bất tiện khi sử dụng.
9. Tôi cảm thấy rất tự tin khi sử dụng hệ thống.
10. Tôi cần phải học rất nhiều thứ trước khi có thể bắt đầu sử dụng hệ thống này.

**Công thức tính điểm SUS (John Brooke, 1996):**
- Với các câu lẻ `(1, 3, 5, 7, 9)`: `điểm đóng góp = điểm chọn - 1`.
- Với các câu chẵn `(2, 4, 6, 8, 10)`: `điểm đóng góp = 5 - điểm chọn`.
- `SUS_Score = (Tổng điểm đóng góp của 10 câu) × 2.5` (thang `0–100`).

---

## 4. Bảng ghi nhận kết quả thực nghiệm *(Chưa đánh giá — Điền khi nghiệm thu)*

| Người tham gia | Vai trò | Số tác vụ hoàn thành / Tổng | Tỷ lệ hoàn thành (%) | Số thao tác nhầm | Điểm SUS (0–100) | Ghi chú phản hồi |
|---|---|---:|---:|---:|---:|---|
| P-01 | Client | _ / 4 | _ | _ | _ | |
| P-02 | Client | _ / 4 | _ | _ | _ | |
| P-03 | Staff | _ / 3 | _ | _ | _ | |
| P-04 | Staff | _ / 3 | _ | _ | _ | |
| P-05 | Admin | _ / 3 | _ | _ | _ | |
| P-06 | Admin | _ / 3 | _ | _ | _ | |
