---
name: smp-newSequenceDiagram
description: >-
  Truy vết mã nguồn thực tế từ Flutter Frontend đến Spring Boot Backend, Database, Redis, WebSocket và dịch vụ ngoài trong dự án SmartSpace để thiết kế Sequence Diagram bằng PlantUML (.puml) chính xác, gọn gàng và tối ưu khi chèn vào báo cáo Word khổ A4.
---

# smp-newSequenceDiagram

**Mục đích:** Phân tích một luồng chức năng cụ thể trong dự án **SmartSpace** dựa trên mã nguồn thực tế (`smartspace_client`, `smartspace_admin`, `smartspace_staff`, `mobile_shared`, `SmartSpace_Backend`) và xuất ra Sequence Diagram bằng **PlantUML** (`.puml`) có bố cục gọn đẹp, chuẩn xác, sẵn sàng chèn vào tài liệu báo cáo Tiểu luận chuyên ngành khổ A4.

> [!CAUTION]
> **NGUYÊN TẮC BẮT BUỘC VỀ TÍNH CHÍNH XÁC & TRUNG THỰC:**
> - **Phải đọc source code thực tế:** Tuyệt đối không vẽ sơ đồ dựa trên suy đoán, tên file hoặc kiến trúc tưởng tượng. Mọi Lifeline, endpoint, lời gọi hàm và nhánh điều kiện phải có bằng chứng từ mã nguồn đã đọc.
> - **Không vẽ thành phần thừa:** Chỉ đưa vào sơ đồ những thành phần thực sự tham gia luồng đang phân tích (ví dụ: không mặc định vẽ `Redis`, `WebSocket` hay `FCM` nếu luồng đó chỉ gọi `MySQL`).
> - **Ưu tiên gọn để đưa vào trang A4:** Không nhồi nhét toàn bộ kiến trúc vào một sơ đồ. Giới hạn khuyến nghị **5–7 Lifeline**.
> - **Không dùng dữ liệu giả & không sửa source code:** Không bịa payload/response giả để làm đẹp sơ đồ; không chỉnh sửa source code Flutter/Spring Boot.
> - **Báo cáo trung thực khả năng render:** Nếu môi trường không có `plantuml` CLI/JAR để render, **tuyệt đối không tuyên bố đã render thành công**; chỉ báo cáo đã kiểm tra cú pháp tĩnh ở mức source `.puml`.

---

## Dependencies (Quy tắc & Tài nguyên tham chiếu)

- [Shared Workflow](../../rules/shared-workflow.md)
- [Shared Architecture Rules](../../rules/shared-architecture-rules.md)
- [Shared Reporting Rules](../../rules/shared-reporting-rules.md)
- [Flutter Data Flow](../../../app_architecture/architecture/data_flow.md)
- [Backend Architecture](../../../backend_architecture/README.md) & [API Rules](../../../backend_architecture/api_rules.md)
- [Sequence Diagram Guidelines & A4 Layout](./references/sequence-diagram-guidelines.md)
- [PlantUML A4 Template](./references/plantuml-template.puml)

---

## Cách gọi và tiếp nhận Arguments

- `/smp-newSequenceDiagram <Tên luồng chức năng cụ thể cần vẽ>`
- Ví dụ:
  - `/smp-newSequenceDiagram Luồng đăng nhập bằng Email và mật khẩu trên smartspace_client`
  - `/smp-newSequenceDiagram Luồng nhân viên hoàn tất xử lý phản ánh (POST /reports/{id}/complete)`
  - `/smp-newSequenceDiagram Luồng gửi tin nhắn chat thời gian thực qua WebSocket STOMP`

**Quy tắc tiếp nhận:**
- Nếu Developer chỉ nêu tên một module lớn (ví dụ *"vẽ Sequence Diagram cho chức năng Quản lý phản ánh"* hoặc *"chức năng SOS"*) mà chưa chỉ rõ luồng cụ thể nào -> **DỪNG LẠI và hỏi lại** luồng con cụ thể cần vẽ, không tự ý nhồi toàn bộ module vào một sơ đồ duy nhất.

---

## Quy trình thực hiện (Workflow 7 bước)

### Bước 1 — Xác định luồng nghiệp vụ

1. Tiếp nhận tên chức năng hoặc mô tả luồng từ Developer.
2. Xác định rõ tác nhân khởi phát, ứng dụng liên quan (`client` / `admin` / `staff`) và phạm vi đầu–cuối của luồng.
3. Nếu phạm vi còn mơ hồ hoặc quá rộng (gồm nhiều luồng độc lập) -> hỏi Developer chốt 1 luồng cụ thể trước khi truy vết.

---

### Bước 2 — Truy vết source code thực tế

Tìm kiếm và đọc trực tiếp các file liên quan từ Frontend đến Backend theo 10 điểm kiểm chứng:

1. Điểm bắt đầu của luồng trên UI (`*_screen.dart` / widget).
2. Thành phần Flutter xử lý và gửi request (`*_controller.dart`, `*_provider.dart`, `*_service.dart`, `*_repo_api.dart`).
3. API Endpoint / STOMP destination được gọi.
4. Controller tiếp nhận (`*Controller.java` hoặc `*WebSocketController.java`).
5. DTO validation / kiểm tra quyền (`@Valid`, `@PreAuthorize`, `@AuthenticationPrincipal Jwt`).
6. Service thực thi nghiệp vụ (`*ServiceImpl.java`).
7. Các truy vấn Repository (`*Repository.java`).
8. Tương tác với `MySQL/TiDB`, `Redis`, `WebSocket`, `FCM` hoặc dịch vụ ngoài (`Cloudinary`, `SMTP`, `Google`, `WebRTC`) — **chỉ ghi nhận những gì code thực sự gọi**.
9. Dữ liệu kết quả trả về Backend -> Frontend.
10. Cách Frontend xử lý kết quả (lưu storage, kết nối WebSocket/FCM, cập nhật state, điều hướng hoặc hiển thị lỗi).

> Không được bỏ qua một bước nghiệp vụ quan trọng chỉ để rút ngắn sơ đồ.

---

### Bước 3 — Xây dựng luồng xử lý logic

Trước khi viết PlantUML, sắp xếp trình tự gọi theo đúng thứ tự thực thi trong code và phân biệt chính xác:
- **Synchronous call (`->`):** Gọi hàm / REST API chờ phản hồi.
- **Return message (`-->`):** Giá trị trả về / HTTP response.
- **Asynchronous operation (`->>`):** Phát sự kiện bất đồng bộ (`@Async`, `ApplicationEvent`, đẩy WebSocket, gửi FCM) — không biến hành vi async thành sync.
- **Cấu trúc điều khiển (`alt`, `opt`, `loop`):** Chỉ dùng khi code thực sự có nhánh `if/else`, điều kiện tùy chọn hoặc vòng lặp có ý nghĩa nghiệp vụ.

---

### Bước 4 — Tối ưu bố cục sơ đồ cho trang Word A4

Thực hiện kiểm tra bắt buộc theo [Sequence Diagram Guidelines](./references/sequence-diagram-guidelines.md):

1. **Tổng số Lifeline:** Ưu tiên **5–7 Lifeline**. Áp dụng chiến lược gộp hợp lệ (ví dụ gộp Screen + Controller + Service + RepoApi thành `Flutter App`) mà không làm sai lệch trách nhiệm hay trình tự xử lý.
2. **Chiều rộng & Tên:** Đặt alias ngắn, tên hiển thị súc tích, không dùng tên package/class quá dài gây phình chiều ngang.
3. **Nội dung Message:** Ngắn gọn, rõ nghĩa nghiệp vụ (`<= 45` ký tự hoặc dùng `skinparam maxMessageSize 45`).
4. **Mật độ nhánh:** Hạn chế `alt`/`opt`/`loop` lồng nhau quá 2 tầng; bỏ qua các thao tác nội bộ vụn vặt không giúp giải thích luồng.
5. **Khả năng đọc trên A4:** Tuyệt đối không thu nhỏ kích thước chữ quá mức chỉ để ép vừa trang A4; luôn tối giản Lifeline và nội dung trước.

---

### Bước 5 — Tạo file PlantUML (`.puml`)

1. Dựa trên [plantuml-template.puml](./references/plantuml-template.puml), viết file `.puml` hoàn chỉnh:
   - Có đầy đủ `@startuml` và `@enduml`.
   - Mọi participant/actor/database đều có trong source code đã đọc.
   - Không hardcode dữ liệu giả; sử dụng tên DTO/trạng thái/endpoint thật của dự án.
2. Quy ước đặt tên file: `SD_Ten_Chuc_Nang.puml` (ví dụ `SD_Dang_Nhap_He_Thong.puml`). Mặc định đặt tại `weekly_reports/SequenceDiagrams/` nếu làm cho báo cáo dự án và Developer chưa chỉ định vị trí khác.

---

### Bước 6 — Kiểm tra và xác thực

1. Kiểm tra xem môi trường hiện tại có `plantuml` CLI / JAR hay không.
2. **Nếu có PlantUML renderer:**
   - Render thử sang `.png` / `.svg`.
   - Kiểm tra không có lỗi cú pháp, kiểm tra kích thước ảnh (tỷ lệ ngang/dọc) để đánh giá mức độ phù hợp khi chèn vào Word A4, điều chỉnh lại bố cục nếu quá rộng.
3. **Nếu KHÔNG có PlantUML renderer:**
   - Kiểm tra cú pháp tĩnh toàn bộ file `.puml` (cặp `@startuml`/`@enduml`, đóng mở đầy đủ `alt`/`opt`/`loop`/`end`, không có participant chưa khai báo, encoding UTF-8 sạch).
   - Ghi nhận rõ trong báo cáo rằng file mới chỉ được kiểm tra ở mức cú pháp tĩnh và chưa render thành ảnh.

---

### Bước 7 — Báo cáo kết quả

Trình bày đầy đủ 7 mục sau cho Developer:
1. **Tên luồng chức năng** và phạm vi đã phân tích.
2. **Danh sách các Lifeline (thành phần)** có trong sơ đồ kèm ánh xạ tới file/class thực tế trong codebase.
3. **Giải thích ngắn gọn trách nhiệm** từng thành phần trong luồng.
4. **Đường dẫn file `.puml`** đã tạo.
5. **Đường dẫn file `.svg`/`.png`** (nếu đã render thành công; nếu chưa có công cụ render thì nêu rõ).
6. **Những điểm đã tối giản** để sơ đồ gọn, vừa trang Word khổ A4 mà vẫn giữ nguyên bản chất kỹ thuật.
7. **Những phần chưa thể xác thực** (ví dụ chưa render kiểm tra hình ảnh trực quan, hoặc phần cấu hình hạ tầng ngoài chưa có trong repo).

---

## Tiêu chí hoàn thành (Completion Checklist)

- [ ] Sơ đồ phản ánh đúng 100% luồng xử lý và thứ tự gọi trong source code thực tế.
- [ ] Mọi Lifeline đều có căn cứ từ source code đã đọc (kèm file path trong báo cáo).
- [ ] Không xuất hiện thành phần phụ trợ không tham gia luồng (không mặc định thêm Redis/WebSocket/FCM khi code không gọi).
- [ ] Bố cục gọn gàng, dễ đọc khi chèn vào trang Word A4, ưu tiên 5–7 Lifeline.
- [ ] Không làm mất các bước xử lý hoặc nhánh nghiệp vụ quan trọng.
- [ ] File `.puml` độc lập, cú pháp PlantUML hợp lệ (`@startuml` ... `@enduml`).
- [ ] Trạng thái render ảnh (đã render hay chỉ kiểm tra cú pháp tĩnh) được báo cáo trung thực.
- [ ] Source code và trạng thái Git của dự án hoàn toàn nguyên vẹn.
