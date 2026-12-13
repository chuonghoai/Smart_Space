# Layer Trace & Completion Report Reference (`/smp-optimize`)

Tài liệu tham chiếu nhanh giúp truy vết đầy đủ thành phần liên quan theo đúng kiến trúc **SmartSpace Monorepo** trong **Phase 2 – Phase 5**, kèm mẫu báo cáo chuẩn cho **Phase 6**.

---

## 1. Ma trận truy vết đa layer (Cross-Layer Trace Matrix)

### A. Flutter Apps (`smartspace_client`, `smartspace_admin`, `smartspace_staff`) & `mobile_shared`

Luồng dữ liệu chuẩn:
`GoRouter (route_name/router_path/app_router) -> UI Screen/Widget (lib/ui/) -> UI Controller (*Controller, StateNotifier) -> Feature Provider (StateNotifier) -> Feature Service -> Feature Repository (*Repo / *RepoApi / *RepoMock) -> mobile_shared Core (ApiClient / DioClient / WebSocket / Firebase / Theme / L10n)`

| Layer / Vị trí | Cần kiểm tra gì khi nghiệp vụ thay đổi? |
| :--- | :--- |
| **Routes & Navigation** (`lib/routes/route_name.dart`, `router_path.dart`, `app_router.dart`) | `AppRouteInfo`, getter trong `RouterPath`, `GoRoute` mapping, query/extra params, phân biệt đúng `go` / `push` / `pop` / `pushReplacement`. |
| **UI Screens & Widgets** (`lib/ui/{mobile,web,responsive,shared}/`, `mobile_shared/lib/core/widgets/`) | Hiển thị trạng thái mới (`isLoading`/error/empty/success), Dark & Light mode (`DESIGN.md`, `AppTheme`, `AppSemanticColors`), text qua `AppLocalizations.of(context)!`, `FocusNode` chain cho form, `AppNetworkImage` cho ảnh network. |
| **UI Controller** (`*Controller` dạng `StateNotifier<T>`) | Local UI state, điều phối thao tác người dùng, `ref.listen` Feature Provider, không chứa business logic phức tạp và không gọi `ApiClient` trực tiếp. |
| **Feature Provider** (`lib/features/*/providers/`, `StateNotifier<T>`) | Domain state bất biến (`copyWith`), business logic & tính toán phía app, gọi `Service`, không giữ `BuildContext` hoặc tự navigate. |
| **Feature Service & Model** (`lib/features/*/services/`, `models/`) | Phối hợp repo/format dữ liệu, trả `ApiResponse<T>`, mapping JSON/DTO từ Backend khớp đầy đủ field nullable/optional. |
| **Feature Repository** (`lib/features/*/repositories/*Repo{,Api,Mock}.dart`) | HTTP method, endpoint (`ApiConstant`), query/body params, decoder JSON; giữ parity giữa `*RepoApi` và `*RepoMock` nếu contract thay đổi. |
| **Realtime & Notification** (`mobile_shared/lib/core/websocket/`, `firebase_service.dart`, `NotificationWsService`, `NotificationRouter`) | `NotificationAction` (`type`, `payload`), routing tập trung qua `NotificationRouter.handleAction(action)`, không hardcode logic điều hướng ở Infrastructure. |
| **Localization (`.arb`)** (`lib/l10n/app_en.arb`, `app_vi.arb`) | Tái sử dụng key có sẵn trước khi thêm mới; cập nhật đủ cả EN và VI và chạy `flutter gen-l10n`. |
| **Shared Core (`mobile_shared/lib/core/`)** | Rà soát mọi app (`client`, `admin`, `staff`) đang dùng chung component/interceptor/provider trước khi sửa để tránh regression chéo. |

### B. Spring Boot Backend (`SmartSpace_Backend/src/main/java/com/vn/smart_space/` — khi thuộc phạm vi)

Luồng xử lý chuẩn:
`SecurityFilterChain / Interceptors -> REST Controller -> DTO (@Valid) -> Business Service (@Transactional) -> Repository (JpaRepository / StringRedisTemplate) -> MySQL / Redis / WebSocket / FCM`

| Layer / Vị trí | Cần kiểm tra gì khi nghiệp vụ thay đổi? |
| :--- | :--- |
| **Security & Interceptors** (`configuration/auth/`, `configuration/i18n/`) | Quyền truy cập (`CLIENT`, `STAFF`, `ADMIN`), `SecurityConfig`, kiểm tra ownership tài nguyên, `UserLocaleInterceptor`. |
| **DTO & Validation** (`dto/`, `validation/`) | Annotation Jakarta validation (`@NotNull`, `@NotBlank`, custom validators), message key L10n rõ ràng. |
| **Controller** (`controller/`) | Route path, HTTP verb, `@Valid`, `@AuthenticationPrincipal Jwt`, bọc trả về `ResponseEntity<ApiResponse>`, không chứa business logic hoặc gọi Repository trực tiếp. |
| **Service & Business Logic** (`service/`) | Quy tắc xử lý mới, `@Transactional` cho write operations, tái sử dụng/inject Service hiện có (chống trùng lặp), standard `import` ở đầu file Java, không dùng `HttpServletRequest`/`HttpServletResponse` trong Service. |
| **Entity, Repository & DB** (`model/`, `repository/`, `mapper/`, `consts/`) | Ràng buộc cột (`nullable`, `unique`, `enum`), quan hệ bảng, custom `@Query`, tác động lên dữ liệu cũ đang tồn tại trong MySQL. |
| **Redis, WebSocket & FCM** (`configuration/{redis,websocket,firebase}/`, notification services) | Cache invalidation key, rate limit/cooldown quota, đọc `User.getLanguage()` + `MessageSource` (`messages_en.properties` / `messages_vi.properties`), chuẩn `actionData` (`{"type": "...", "payload": {...}}`) và `fcmData` (`type`, `payload`). |

---

## 2. Điểm kiểm tra rủi ro đồng bộ & Regression (High-Risk Checkpoints)

- **Multi-App & `mobile_shared` Blast Radius:** Khi sửa code trong `mobile_shared/` hoặc API dùng chung ở Backend, phải rà soát call sites trên cả `smartspace_client`, `smartspace_admin` và `smartspace_staff`.
- **Contract Parity:** DTO / `ApiResponse` ở `SmartSpace_Backend` phải khớp 100% với model/decoder ở Flutter (`*RepoApi`, `*RepoMock`, `models/`).
- **Realtime & Push Notification Parity:** Thay đổi sự kiện WebSocket hoặc FCM phải đồng bộ `Action Data` (`type`, `payload`) giữa Backend và `NotificationRouter` / `NotificationAction` ở client theo [Push Notification Rules](../../../../app_architecture/architecture/push_notification_rules.md).
- **L10n & Theme Parity:** Mọi text mới ở Flutter phải có đủ ở `app_en.arb` + `app_vi.arb` (đã chạy `flutter gen-l10n`); mọi text thông báo Backend phải qua `User.getLanguage()` + `MessageSource`; mọi chỉnh sửa UI phải kiểm tra tương phản cả **Dark Mode** và **Light Mode** theo [DESIGN.md](../../../../DESIGN.md).
- **Authorization Parity:** Điều kiện ẩn/hiện hoặc chặn thao tác trên Flutter (`client`/`admin`/`staff`) phải tương ứng với quyền và ownership check trên `SmartSpace_Backend`.
- **Cache & State Staleness:** Khi mutation thay đổi dữ liệu, kiểm tra cả invalidate/refresh Redis cache ở Backend lẫn cập nhật state trong Riverpod `StateNotifier` ở Flutter.

---

## 3. Mẫu Completion Report chuẩn (Phase 6)

Các vấn đề/rủi ro còn lại (nếu có) gắn nhãn Severity (`BLOCKER`, `HIGH`, `MEDIUM`, `LOW`, `INFO`) theo [Shared Reporting Rules](../../../rules/shared-reporting-rules.md).

```markdown
## Completion Report (`/smp-optimize`)

### 1. Requirement Summary
- **Yêu cầu thay đổi:** ...
- **Nghiệp vụ trước khi thay đổi:** ...
- **Nghiệp vụ sau khi thay đổi:** ...

### 2. Implementation Summary
- **Thành phần đã chỉnh sửa:**
  - `SmartSpace_Backend`: ... (hoặc Không thuộc phạm vi)
  - `mobile_shared`: ... (hoặc Không thuộc phạm vi)
  - `smartspace_client`: ... (hoặc Không thuộc phạm vi)
  - `smartspace_admin`: ... (hoặc Không thuộc phạm vi)
  - `smartspace_staff`: ... (hoặc Không thuộc phạm vi)
- **File tạo mới / xóa bỏ:** ... (hoặc Không có)
- **Thay đổi quan trọng theo từng layer:**
  - UI / Dark-Light Mode / L10n / GoRouter: ...
  - Controller / Provider / Service / Repository: ...
  - Backend Controller / Service / Repository / Notification: ...

### 3. Business Logic Changes
- **Cơ chế hoạt động mới:** ...
- **Quy tắc nghiệp vụ được thay đổi:** ...
- **Trường hợp đặc biệt / edge cases đã xử lý:** ...

### 4. Testing Results
- **Các kiểm tra đã chạy:**
  - `...`: [PASS / FAIL / NOT RUN - lý do]
- **Kết quả kiểm chứng luồng nghiệp vụ & regression:** ...
- **Lỗi còn tồn tại (nếu có):** ...

### 5. Remaining Issues
- **Nội dung chưa triển khai:** ...
- **Vấn đề cần Developer xác nhận:** ...
- **Rủi ro hoặc giới hạn môi trường còn tồn tại:** ...
```
