# Hướng dẫn Phân tích & Tối ưu Sequence Diagram cho Báo cáo A4 (`smp-newSequenceDiagram`)

Tài liệu tham chiếu quy chuẩn truy vết kiến trúc **SmartSpace**, chiến lược gộp Lifeline, cú pháp PlantUML và kiểm chứng chất lượng sơ đồ trước khi đưa vào báo cáo Microsoft Word khổ A4.

---

## 1. Bản đồ truy vết kiến trúc thực tế trong SmartSpace

### 1.1. Tầng Frontend Flutter (`smartspace_client`, `smartspace_admin`, `smartspace_staff`, `mobile_shared`)
Luồng chuẩn theo `app_architecture/architecture/data_flow.md`:
1. **UI (`*_screen.dart`, widgets):** Nhận tương tác người dùng, hiển thị trạng thái loading/error/data, điều hướng `GoRouter` (`context.go` / `context.push`).
2. **UI Controller (`*_controller.dart` — `ChangeNotifier` / `StateNotifier`):** Validate dữ liệu đầu vào mức giao diện, quản lý `_isLoading` / `_error`, gọi Provider hoặc Service.
3. **Feature Provider (`*_provider.dart`):** Quản lý state domain bằng Riverpod (nếu luồng sử dụng Provider).
4. **Feature Service (`*_service.dart`):** Điều phối nghiệp vụ phía client, cập nhật `TokenStorage` / `UserStorageService` / `ConnectionManager` (WebSocket/FCM).
5. **Repository & API Client (`*_repo_api.dart`, `ApiClient` Dio, `WebSocketService` STOMP):** Gửi HTTP REST request hoặc STOMP frame tới Backend và parse `ApiResponse<T>`.

### 1.2. Tầng Backend Spring Boot (`SmartSpace_Backend`)
Luồng chuẩn theo `backend_architecture/README.md` và `api_rules.md`:
1. **Controller (`controller/**/*Controller.java`):** Tiếp nhận HTTP (`@RestController`) hoặc STOMP (`@MessageMapping`), kiểm tra `@Valid` DTO, trích xuất `userId`/`scope` từ `@AuthenticationPrincipal Jwt`, gọi Service.
2. **Service (`service/**/*ServiceImpl.java`):** Thực thi logic nghiệp vụ, `@Transactional`, kiểm tra quyền/trạng thái, ném `BadRequestException` / `UnauthorizedException` / `ResourceNotFoundException`, phát `ApplicationEvent` hoặc gọi dịch vụ phụ trợ.
3. **Repository (`repository/**/*Repository.java`):** Truy vấn Spring Data JPA (`MySQL / TiDB`) hoặc `StringRedisTemplate` / Redis Repository.
4. **Hạ tầng & Dịch vụ ngoài (chỉ đưa vào khi code thực sự gọi):**
   - **MySQL / TiDB:** Lưu dữ liệu bền vững.
   - **Redis:** Session (`RefreshTokenSession`), JWT blacklist, cache mật độ H3, chat presence, rate limit/cooldown OTP.
   - **WebSocket STOMP:** `/topic/...`, `/user/queue/...` (chat, thông báo, SOS, WebRTC signaling, thu hồi phiên tức thời).
   - **Firebase Cloud Messaging (`FCMService`):** Push notification khi ứng dụng chạy nền/ngoại tuyến.
   - **Cloudinary / MailService (SMTP) / GoogleIdTokenVerifier / WebRTC STUN-TURN:** Chỉ vẽ khi luồng chức năng thực sự sử dụng.

> **Nguyên tắc chọn hệ thống phụ trợ:** Không mặc định mọi sơ đồ đều phải có cả `MySQL` và `Redis` hay `WebSocket`/`FCM`. Nếu luồng chỉ truy vấn MySQL thì tuyệt đối không đưa Redis vào sơ đồ.

---

## 2. Chiến lược thu gọn & gộp Lifeline chuẩn A4 (Khuyến nghị 5–7 Lifeline)

Một trang Word A4 dọc (`16 cm` vùng in khả dụng) sẽ bị thu nhỏ khó đọc nếu sơ đồ có từ 8–9 Lifeline trở lên hoặc tên cột quá dài.

### 2.1. Bảng chiến lược gộp Lifeline hợp lệ

| Thành phần thực tế trong code | Cách gộp khuyến nghị trên sơ đồ A4 | Khi nào NÊN tách riêng |
|---|---|---|
| `Screen` + `Controller` + `Provider` + `Service` + `RepoApi` + `ApiClient` | Gộp thành **`Flutter App`** (hoặc tách `UI / Controller` + `App Service` nếu cần nhấn mạnh State Management) | Khi cần phân tích sâu tương tác giữa UI và `WebSocketService` / `ErrorInterceptor` nội bộ |
| `ServiceImpl` + `Repository` (khi Repository chỉ gọi 1–2 hàm JPA đơn giản) | Có thể gộp hoặc vẫn tách `Service` và `MySQL` (bỏ qua Lifeline `Repository` trung gian nếu làm loãng sơ đồ) | Khi `Repository` có truy vấn phức tạp/khóa bi quan (`FOR UPDATE`) cần làm nổi bật |
| Nhiều Helper/Service phụ trợ backend | Gộp dưới Lifeline **`Service`** chính và ghi rõ thao tác gọi hàm | Khi một Service phát sinh luồng bất đồng bộ độc lập sang `WebSocket`/`FCM` |
| `JwtService` + `PasswordEncoder` | Xử lý nội bộ bên trong `AuthenticationService` (dùng self-call hoặc gộp vào bước xử lý) | Không cần tách thành Lifeline riêng |

### 2.2. Ranh giới cấm gộp
- **KHÔNG** gộp 2 thành phần có trách nhiệm hoàn toàn khác biệt về kiến trúc hoặc ranh giới mạng (ví dụ không gộp `Flutter App` với `Backend Controller`, không gộp `MySQL` với `Redis`).
- **KHÔNG** gộp nếu làm che khuất thứ tự đồng bộ (`->`) vs bất đồng bộ (`->>`) hoặc làm sai lệch bên nào chủ động gọi bên nào.

---

## 3. Quy chuẩn cú pháp PlantUML & Tối ưu hiển thị A4

### 3.1. Bộ `skinparam` khuyến nghị cho Word A4
```plantuml
skinparam ParticipantPadding 15
skinparam BoxPadding 5
skinparam sequenceMessageAlign center
skinparam responseMessageBelowArrow true
skinparam maxMessageSize 45
skinparam defaultFontName Arial
skinparam defaultFontSize 12
```

### 3.2. Ký hiệu mũi tên & cấu trúc điều khiển
| Tình huống thực tế trong code | Ký hiệu PlantUML | Ghi chú |
|---|---|---|
| Gọi hàm / HTTP Request đồng bộ | `A -> B: Thông điệp ngắn` | Dùng nhãn rõ nghĩa, <= 45 ký tự |
| Trả kết quả / HTTP Response | `B --> A: Kết quả / HTTP 200` | Mũi tên nét đứt |
| Sự kiện bất đồng bộ (`@Async`, WebSocket push, FCM, gọi không chờ) | `A ->> B: Phát sự kiện (Async)` | Tuyệt đối không vẽ thành mũi tên đồng bộ nếu code là async |
| Xử lý nội bộ trong cùng Lifeline | `A -> A: Kiểm tra hợp lệ / Hash` | Ngắn gọn, súc tích |
| Rẽ nhánh điều kiện có trong code | `alt [điều kiện 1]` ... `else [điều kiện 2]` ... `end` | Tối đa 1–2 tầng lồng nhau |
| Bước tùy chọn có trong code | `opt [điều kiện]` ... `end` | Chỉ dùng khi code có nhánh `if` tùy chọn rõ ràng |
| Vòng lặp có trong code | `loop [điều kiện lặp]` ... `end` | Chỉ dùng khi code thực sự lặp gửi/xử lý |

### 3.3. Checklist 6 tiêu chí độ gọn Word A4 (Kiểm tra trước khi chốt)
1. **Số lượng Lifeline:** Nằm trong khoảng **5–7 Lifeline** (trừ trường hợp nghiệp vụ liên ứng dụng bắt buộc nhiều bên, cần giải thích rõ).
2. **Độ dài tên Lifeline:** Tên hiển thị ngắn gọn, có alias ngắn (`User`, `App`, `Ctrl`, `Svc`, `DB`, `Redis`).
3. **Độ dài Message:** Mỗi nhãn message <= 45 ký tự hoặc tự ngắt dòng gọn nhờ `maxMessageSize 45`.
4. **Mật độ khối điều kiện:** Không lồng quá 2 cấp `alt`/`opt`; loại bỏ các nhánh kỹ thuật vụn vặt (log debug, null-check tầm thường).
5. **Tính xác thực:** 100% thành phần, endpoint, luồng gọi đều có file path và tên hàm thật đã đọc trong codebase.
6. **Khả năng đọc khi chèn Word:** Không ép thu nhỏ font chữ xuống quá bé; ưu tiên cắt gọn tên/số Lifeline thay vì co chữ.

---

## 4. Quy tắc kiểm chứng & báo cáo trung thực

- **Khi môi trường có `plantuml` CLI / JAR:**
  - Chạy render sang PNG/SVG để kiểm tra lỗi cú pháp, kiểm tra tỷ lệ rộng/cao hình ảnh và gửi đường dẫn ảnh cho Developer.
- **Khi môi trường KHÔNG có `plantuml` CLI / JAR:**
  - Thực hiện kiểm tra cú pháp tĩnh (đủ `@startuml`/`@enduml`, cân bằng `alt`/`opt`/`loop`/`end`, mọi participant trong mũi tên đều đã khai báo, không ký tự lỗi).
  - **BẮT BUỘC** ghi rõ trong báo cáo: mới chỉ kiểm tra cú pháp ở mức source `.puml`, **chưa render thành hình ảnh SVG/PNG** do môi trường thiếu công cụ PlantUML.
