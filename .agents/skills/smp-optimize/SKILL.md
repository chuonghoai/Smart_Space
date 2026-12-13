---
name: smp-optimize
description: >-
  Thay đổi cơ chế, nghiệp vụ, quy tắc xử lý hoặc luồng hoạt động của các chức năng hiện có trong dự án SmartSpace theo yêu cầu Developer, triển khai đồng bộ trên toàn bộ các layer liên quan (Flutter UI, Controller, Provider, Service, Repository, mobile_shared và Spring Boot Backend). Dùng khi cần điều chỉnh cách hoạt động của tính năng hiện có; phân biệt với sửa bug (/smp-fixbug), tạo tính năng mới (/smp-newFeature) và refactor thuần không đổi hành vi.
---

# smp-optimize

**Mục đích:** Tiếp nhận yêu cầu từ Developer về việc thay đổi cơ chế, nghiệp vụ, quy tắc xử lý, luồng hoạt động hoặc cơ chế tương tác của các chức năng hiện có trong dự án **SmartSpace Monorepo** (`SmartSpace_Backend`, `smartspace_client`, `smartspace_admin`, `smartspace_staff`, `mobile_shared`), phân tích nghiệp vụ hiện tại, truy vết đầy đủ thành phần bị ảnh hưởng và triển khai điều chỉnh đồng bộ trên toàn bộ các layer và ứng dụng liên quan.

> [!NOTE]
> `/smp-optimize` **không** đơn thuần là skill refactor cấu trúc code hay tối ưu hiệu năng. Phạm vi của skill bao gồm cả việc thay đổi cách thức hoạt động, quy tắc xử lý, luồng nghiệp vụ và cơ chế tương tác của một chức năng đang tồn tại theo yêu cầu của Developer.

---

## Dependencies (Quy tắc phải tuân thủ)

- [Shared Workflow](../../rules/shared-workflow.md)
- [Shared Architecture Rules](../../rules/shared-architecture-rules.md)
- [Shared UI & Localization Rules](../../rules/shared-ui-l10n-rules.md)
- [Shared Reporting Rules](../../rules/shared-reporting-rules.md)
- [App Architecture (Flutter Client/Admin/Staff)](../../../app_architecture/README.md)
- [Backend Architecture (SmartSpace_Backend)](../../../backend_architecture/README.md)
- [Design System Tokens](../../../DESIGN.md)
- [Design Taste Skill](../design-taste-frontend/SKILL.md) *(áp dụng trong phạm vi thay đổi nếu có điều chỉnh UI đáng kể; tuyệt đối không redesign toàn màn hình ngoài phạm vi yêu cầu)*
- [Push Notification Rules](../../../app_architecture/architecture/push_notification_rules.md) *(bắt buộc khi thay đổi liên quan đến WebSocket / FCM Notification)*
- [Layer Trace & Report Reference](./references/layer-trace-checklist.md) *(checklist truy vết chi tiết theo từng layer SmartSpace và mẫu báo cáo hoàn thành)*

---

## Phân biệt với các Skill hiện có

| Skill / Loại tác vụ | Trách nhiệm chính | Điểm phân biệt ranh giới |
| :--- | :--- | :--- |
| **`/smp-optimize`** | Thay đổi hoặc điều chỉnh cơ chế, nghiệp vụ, quy tắc xử lý, luồng tương tác của chức năng **hiện có** theo yêu cầu Developer. | Chủ đích thay đổi hành vi/nghiệp vụ đang có và đồng bộ đa layer/đa app theo yêu cầu mới. |
| [`/smp-fixbug`](../smp-fixbug/SKILL.md) | Truy vết root cause và lập kế hoạch sửa lỗi khi chức năng hoạt động **sai so với thiết kế hoặc nghiệp vụ hiện tại**. | Không thay đổi định nghĩa nghiệp vụ; chỉ khắc phục sai lệch/lỗi so với hành vi đúng vốn có. |
| [`/smp-newFeature`](../smp-newFeature/SKILL.md) | Thiết kế và lập kế hoạch xây dựng chức năng **hoàn toàn mới** chưa tồn tại trong hệ thống. | Tạo năng lực mới từ đầu; không phải điều chỉnh lại cơ chế của tính năng đang vận hành. |
| [`/smp-analyzeTask`](../smp-analyzeTask/SKILL.md) | Chỉ phân tích requirement, scope, rủi ro và tác động kiến trúc trước khi làm. | Chỉ đọc và xuất báo cáo phân tích; **không** triển khai chỉnh sửa code. |
| **Refactor thuần túy** *(chưa có skill riêng)* | Cải thiện cấu trúc mã nguồn nội bộ (tách hàm, dọn dẹp, tối ưu tổ chức code). | **Giữ nguyên 100%** hành vi nghiệp vụ và kết quả đầu ra bên ngoài. |

**Nguyên tắc phối hợp & bàn giao (Cross-References):**
- Nếu trong quá trình phân tích xác định yêu cầu thực chất là sửa lỗi sai thiết kế hiện tại -> tham chiếu hoặc đề xuất chuyển sang [`/smp-fixbug`](../smp-fixbug/SKILL.md).
- Nếu yêu cầu là xây dựng module/chức năng mới hoàn toàn chưa có trong codebase -> tham chiếu hoặc đề xuất chuyển sang [`/smp-newFeature`](../smp-newFeature/SKILL.md).
- Khi cần viết hoặc chuẩn hóa test case (`SMP-XXX`, Playwright E2E/API, Flutter Native, Backend Integration) -> tham chiếu [`/smp-createTestCase`](../smp-createTestCase/SKILL.md), [`/smp-newTestCase`](../smp-newTestCase/SKILL.md) và [`/smp-newTesting`](../smp-newTesting/SKILL.md) thay vì sao chép lại quy trình của các skill đó.
- Khi cần review toàn bộ branch so với `dev` -> sử dụng [`/smp-review-code`](../smp-review-code/SKILL.md).
- Sau khi hoàn thành và kiểm chứng thay đổi, giữ nguyên working tree (uncommitted) để Developer review; chỉ commit/push qua [`/smp-commit`](../smp-commit/SKILL.md) khi Developer yêu cầu rõ ràng.

---

## Nguyên tắc hoạt động cốt lõi

1. Ưu tiên hiểu đúng yêu cầu và nghiệp vụ trước khi chỉnh sửa code.
2. Không tự ý thay đổi nghiệp vụ ngoài phạm vi Developer yêu cầu.
3. Không mặc định rằng yêu cầu chỉ ảnh hưởng đến UI hoặc một ứng dụng/layer cụ thể (cần kiểm tra cả `smartspace_client`, `smartspace_admin`, `smartspace_staff`, `mobile_shared` và `SmartSpace_Backend`).
4. Chủ động truy vết các thành phần liên quan để xác định phạm vi thay đổi thực tế.
5. Đảm bảo tính đồng bộ giữa Flutter UI, UI Controller, Feature Provider, Service, Repository, `mobile_shared` và Spring Boot Backend.
6. Tái sử dụng kiến trúc, convention và các thành phần sẵn có (`mobile_shared/lib/core/`, `lib/ui/shared/`, `AppNetworkImage`, Spring Boot `service/` / `utils/`).
7. Không tạo mock data giả, hardcode dữ liệu nghiệp vụ hoặc sửa `*RepoMock` để lấp liếm thay vì đồng bộ luồng API thật *(chỉ cập nhật `*RepoMock` để duy trì parity nếu contract thay đổi)*.
8. Không tự ý thay đổi API contract hoặc database schema nếu chưa có cơ sở từ yêu cầu và phân tích kỹ thuật.
9. Không xóa bỏ hoặc làm hỏng các chức năng hiện có không thuộc phạm vi thay đổi.
10. Tuân thủ nghiêm ngặt kiến trúc SmartSpace, `DESIGN.md`, hỗ trợ **Dark/Light mode** và **đa ngôn ngữ L10n (EN/VI)** cho mọi user-facing text ở cả Flutter (`app_en.arb`/`app_vi.arb` + `flutter gen-l10n`) và Backend (`User.getLanguage()` + `MessageSource` với `messages_en.properties`/`messages_vi.properties`).

---

## Quy tắc tương tác với Developer

1. Nếu yêu cầu rõ ràng, có thể tiến hành phân tích và khảo sát theo quy trình ngay.
2. Nếu thiếu thông tin ảnh hưởng trực tiếp đến tính đúng đắn của nghiệp vụ, **bắt buộc phải hỏi lại** Developer trước khi triển khai.
3. Không hỏi những thông tin có thể xác định chính xác bằng cách khảo sát codebase.
4. Không tự ý lựa chọn một phương án nghiệp vụ khi có nhiều phương án hợp lý nhưng tạo ra kết quả khác nhau.
5. Không mở rộng task sang những chức năng hoặc app không được yêu cầu.
6. Khi phát hiện vấn đề ngoài phạm vi nhưng có ảnh hưởng trực tiếp đến kết quả, hoặc khi kế hoạch thay đổi lớn / đụng API contract / database schema / `mobile_shared` dùng chung nhiều app, **trình bày Implementation Plan (Phase 3) và xin xác nhận của Developer** trước khi sửa code (Phase 4).

---

## Quy trình triển khai (6-Phase Workflow)

### Phase 1: Requirement Analysis

Tiếp nhận yêu cầu từ Developer và phân tích đầy đủ 6 điểm sau:

1. **Chức năng hoặc nghiệp vụ cần thay đổi.**
2. **Cơ chế hoạt động hiện tại.**
3. **Cơ chế hoạt động mong muốn.**
4. **Những điểm khác biệt giữa logic hiện tại và logic mới.**
5. **Các điều kiện, quy tắc và trường hợp đặc biệt.**
6. **Những ứng dụng (`client`, `admin`, `staff`, `mobile_shared`, `backend`) và chức năng khác có khả năng bị ảnh hưởng.**

> [!IMPORTANT]
> Nếu yêu cầu chưa rõ ràng hoặc có nhiều cách hiểu khác nhau, phải trao đổi với Developer trước khi triển khai. Tuyệt đối không tự suy diễn các quy tắc nghiệp vụ chưa được xác nhận.

---

### Phase 2: Existing Implementation Investigation

Khảo sát code hiện tại để xác định toàn bộ thành phần liên quan (xem thêm checklist chi tiết tại [Layer Trace & Report Reference](./references/layer-trace-checklist.md)).

**Đối với Flutter Apps (`smartspace_client`, `smartspace_admin`, `smartspace_staff`) & `mobile_shared`:**
- UI / Screens & Shared Widgets (`lib/ui/{mobile,web,responsive,shared}/**`, `mobile_shared/lib/core/widgets/`, `AppNetworkImage`).
- UI Controller (`*Controller` — Riverpod `StateNotifier<T>`, quản lý local UI state, lắng nghe Feature Provider qua `ref.listen`).
- Feature Provider (`lib/features/*/providers/` — Riverpod `StateNotifier<T>`, quản lý domain/feature state bất biến với `copyWith`).
- Feature Service & Repository (`lib/features/*/services/`, `lib/features/*/repositories/` gồm `*Repo`, `*RepoApi`, `*RepoMock`).
- Models & DTOs (`lib/features/*/models/`, `mobile_shared/lib/core/api/api_response.dart`, `pagination.dart`).
- Shared Core (`mobile_shared/lib/core/`): `api/` (`ApiClient`, `DioClient`), `auth/`, `interceptors/`, `theme/` (`AppTheme`, `AppSemanticColors`), `localization/` (`LocaleProvider`), `websocket/`, `notification/firebase_service.dart`, `storage/`, `utils/`.
- Routing & Navigation (`lib/routes/route_name.dart`, `lib/routes/router_path.dart`, `lib/routes/app_router.dart`).
- Notification routing (`NotificationAction`, `NotificationWsService`, `NotificationRouter`).
- Localization (`lib/l10n/app_en.arb`, `lib/l10n/app_vi.arb`).

**Đối với Spring Boot Backend (`SmartSpace_Backend/src/main/java/com/vn/smart_space/`, nếu yêu cầu có liên quan):**
- Controller (`controller/*.java` — `@Valid`, `ResponseEntity<ApiResponse>`, `@AuthenticationPrincipal Jwt`).
- Service (`service/*.java` — business logic, `@Transactional`, tái sử dụng service hiện có).
- Repository (`repository/*.java` — `JpaRepository`, `@Query`, `StringRedisTemplate`).
- Model / DTO / Mapper / Validation (`model/`, `dto/`, `mapper/`, `validation/`, `consts/`, `exception/`).
- Database schema & quan hệ bảng (MySQL / JPA entities).
- Security / Auth / Interceptors / Config (`configuration/auth/`, `configuration/i18n/`, `configuration/redis/`, `configuration/websocket/`, `configuration/firebase/`).
- Notification & Đa ngôn ngữ Backend (`User.getLanguage()`, `MessageSource`, `src/main/resources/i18n/messages_{en,vi}.properties`, format `actionData` WebSocket & `fcmData` FCM).

**Giới hạn khảo sát:** Chỉ khảo sát và thay đổi những thành phần thực sự liên quan đến yêu cầu.

---

### Phase 3: Impact Analysis & Implementation Planning

Trước khi chỉnh sửa code, xác định rõ 7 hạng mục:

1. **Những file cần chỉnh sửa** (liệt kê rõ theo từng module: `SmartSpace_Backend`, `mobile_shared`, `smartspace_client`, `smartspace_admin`, `smartspace_staff`).
2. **Những file cần tạo mới** *(chỉ khi thực sự cần thiết)*.
3. **Những logic cần loại bỏ hoặc thay thế.**
4. **Những API cần điều chỉnh hoặc bổ sung.**
5. **Những thay đổi liên quan đến data model / DTO / Entity / State.**
6. **Những thay đổi về UI (Dark/Light mode), L10n keys (`.arb` / `messages_*.properties`) và GoRouter 3 file (`route_name.dart`, `router_path.dart`, `app_router.dart`).**
7. **Những chức năng phụ thuộc cần cập nhật & các rủi ro regression có thể xảy ra.**

Xây dựng phương án triển khai phù hợp với kiến trúc hiện tại (đối chiếu [Shared Architecture Rules](../../rules/shared-architecture-rules.md)).

> [!CAUTION]
> - Theo `shared-workflow.md` và quy tắc dự án: với thay đổi lớn, đa app, đụng `mobile_shared`, thay đổi API contract / database schema, hoặc mâu thuẫn kiến trúc, phải **trình bày Implementation Plan và chờ Developer xác nhận** trước khi thực hiện Phase 4.
> - Nếu phát hiện yêu cầu phát sinh ngoài phạm vi ban đầu hoặc gây breaking change không mong muốn, phải **DỪNG** và trao đổi với Developer trước khi mở rộng phạm vi.

---

### Phase 4: Implementation

Tiến hành triển khai đồng bộ theo phương án đã xác định (và đã được xác nhận nếu thuộc diện cần approval), tuân thủ các nguyên tắc bắt buộc cho từng layer:

- **Flutter UI Layer (`lib/ui/` & `mobile_shared/lib/core/widgets/`):**
  - Điều chỉnh giao diện phù hợp với nghiệp vụ mới trên cả Mobile/Web/Responsive nếu liên quan (không gộp layout khác nhau vào một file; tái sử dụng chung `Controller` khi logic giống nhau).
  - Hỗ trợ đúng cả **Dark Mode và Light Mode** bằng theme/design token (`DESIGN.md`, `AppTheme`, `AppSemanticColors`), KHÔNG hardcode màu.
  - Mọi user-facing text dùng `AppLocalizations.of(context)!`, cập nhật đủ cả `lib/l10n/app_en.arb` và `lib/l10n/app_vi.arb`, rồi chạy `flutter gen-l10n`.
  - Giữ explicit `FocusNode` chain cho form (Mobile `next`/`done`, Web `Enter` submit); dùng `AppNetworkImage` cho ảnh network; không hardcode GoRouter path (dùng `RouterPath` / `RouteName` và cập nhật đủ 3 file route nếu thay đổi route).
  - Không đưa business logic phức tạp vào Widget/Screen; nếu có chỉnh UI đáng kể, chỉ áp dụng cục bộ quy tắc từ `design-taste-frontend`, không redesign toàn màn hình.

- **UI Controller & Feature Provider (`StateNotifier<T>`):**
  - UI Controller chỉ giữ local UI state, điều phối thao tác người dùng và lắng nghe Feature Provider qua `ref.listen`.
  - Feature Provider giữ domain state bất biến (`copyWith`), gọi `Service` (không gọi trực tiếp `ApiClient`) và không refer đến `BuildContext`/navigate màn hình.
  - Tránh duplicate state và logic xử lý trùng lặp giữa các app; cân nhắc đặt logic dùng chung vào `mobile_shared` nếu thực sự dùng cho nhiều app.

- **Service & Repository (`lib/features/*/services/`, `repositories/`, `models/`):**
  - `Service` stateless, trả về `ApiResponse<T>`.
  - `Repository` (`*Repo`, `*RepoApi`, `*RepoMock`) decode JSON đúng contract, không chứa business logic hay UI logic.
  - Cập nhật `NotificationRouter` / `NotificationAction` / `NotificationWsService` nếu luồng thông báo hoặc action payload thay đổi (tuân thủ `push_notification_rules.md`).

- **Backend (`SmartSpace_Backend`, nếu thuộc phạm vi):**
  - Điều chỉnh đúng tầng: `Controller` (validate `@Valid`, trả `ResponseEntity<ApiResponse>`) -> `Service` (business logic, `@Transactional`, inject service có sẵn) -> `Repository` (`JpaRepository`, `StringRedisTemplate`).
  - Không thao tác `HttpServletRequest`/`HttpServletResponse` trong `Service`; luôn dùng standard `import` ở đầu file Java (không viết FQCN trong code block).
  - Nếu có gửi thông báo WebSocket hoặc FCM: bắt buộc đọc `User.getLanguage()`, dùng `MessageSource` (`messages_vi.properties` / `messages_en.properties`) — không hardcode text thông báo — và giữ đúng chuẩn `Action Data` (`type`, `payload`).

- **Shared Layer (`mobile_shared/`, `SmartSpace_Backend/.../utils/`):**
  - Rà soát toàn bộ call sites trên cả `smartspace_client`, `smartspace_admin`, `smartspace_staff` và `SmartSpace_Backend` trước khi chỉnh sửa để tránh regression chéo.

---

### Phase 5: Verification & Regression Testing

Sau khi triển khai, thực hiện đầy đủ các bước kiểm chứng:

1. Kiểm tra các luồng nghiệp vụ chính trên các app bị ảnh hưởng.
2. Kiểm tra các trường hợp biên, phân quyền (`CLIENT` / `STAFF` / `ADMIN`) và điều kiện đặc biệt.
3. Kiểm tra tính đồng bộ giữa Flutter UI/Model và dữ liệu Backend (kể cả Dark/Light mode & L10n EN/VI nếu có UI/text).
4. Kiểm tra API request/response và trạng thái loading, success, error, empty.
5. Kiểm tra các chức năng liên quan có nguy cơ bị regression.
6. Chạy các lệnh kiểm tra chất lượng và test phù hợp trong phạm vi thay đổi (từ thư mục gốc repo):
   - Nếu sửa `.arb`: chạy `flutter gen-l10n` tại app tương ứng.
   - `smartspace_client`: `npm run client:analyze`, `npm run client:test:native` (và `npm run client:test` nếu có Playwright test).
   - `smartspace_admin`: `npm run admin:analyze`, `npm run admin:test:native` (và `npm run admin:test` nếu cần).
   - `smartspace_staff`: `npm run staff:analyze`, `npm run staff:test:native` (và `npm run staff:test` nếu cần).
   - `mobile_shared`: `Push-Location mobile_shared; flutter analyze; Pop-Location`, `npm run shared:test:native`.
   - `SmartSpace_Backend`: `npm run backend:build`, `npm run backend:test:native` (và `npm run backend:test:integration`, `npm run backend:test`, hoặc `npm run test:smp -- SMP-XXX` nếu môi trường/server đáp ứng).
7. Bổ sung hoặc cập nhật test nếu cần thiết (tham chiếu [`/smp-newTestCase`](../smp-newTestCase/SKILL.md) hoặc [`/smp-newTesting`](../smp-newTesting/SKILL.md)).

> [!IMPORTANT]
> Không được kết luận chức năng hoạt động tốt nếu chưa có bằng chứng kiểm chứng tương ứng. Nếu không thể thực hiện một số bước kiểm thử do thiếu môi trường hoặc dependency (ví dụ: MySQL/Redis/Backend server port 8989 chưa chạy), phải nêu rõ giới hạn đó trong báo cáo.

---

### Phase 6: Completion Report

Sau khi hoàn thành, cung cấp báo cáo đầy đủ 5 phần (các vấn đề/rủi ro còn lại phân loại mức độ theo [Shared Reporting Rules](../../rules/shared-reporting-rules.md)):

1. **Requirement Summary**
   - Tóm tắt yêu cầu thay đổi.
   - Nghiệp vụ trước và sau khi thay đổi.
2. **Implementation Summary**
   - Những thành phần đã chỉnh sửa theo từng module (`SmartSpace_Backend`, `mobile_shared`, `smartspace_client`, `smartspace_admin`, `smartspace_staff`).
   - Những file đã tạo mới hoặc xóa bỏ.
   - Những thay đổi quan trọng ở từng layer (và L10n/Dark-Light mode nếu có).
3. **Business Logic Changes**
   - Mô tả cơ chế hoạt động mới.
   - Những quy tắc nghiệp vụ được thay đổi.
   - Những trường hợp đặc biệt đã xử lý.
4. **Testing Results**
   - Các test / lệnh analyze / build đã chạy.
   - Kết quả thực tế (lệnh, số test pass/fail, status).
   - Những lỗi còn tồn tại (nếu có).
5. **Remaining Issues**
   - Những nội dung chưa triển khai.
   - Những vấn đề cần Developer xác nhận.
   - Những rủi ro hoặc giới hạn môi trường còn tồn tại.
