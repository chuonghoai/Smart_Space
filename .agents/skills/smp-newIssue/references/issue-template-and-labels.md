# Issue Template & GitHub Labels Reference (`/smp-newIssue`)

Tài liệu tham chiếu chi tiết cấu trúc Markdown chuẩn và danh mục nhãn phân loại GitHub Issues cho dự án **SmartSpace**.

---

## 1. Cấu trúc Markdown Body chuẩn

Mọi GitHub Issue tạo bởi `/smp-newIssue` sử dụng template sau. Mục nào chưa có dữ liệu từ Developer và không thể xác minh từ source code/tài liệu hiện có **phải ghi rõ `Not specified` hoặc `Needs investigation`**, tuyệt đối không tự bịa nội dung.

```markdown
### Description
<Mô tả ngắn gọn, rõ ràng vấn đề hoặc yêu cầu.>

### Current Behavior
<Hành vi hiện tại của hệ thống. Ghi "Not specified" hoặc "N/A" nếu là Feature Request mới hoàn toàn.>

### Expected Behavior
<Hành vi mong muốn sau khi xử lý.>

### Steps to Reproduce
<Các bước tái hiện nếu là Bug và xác định được; nếu không thể xác định ghi "Not specified" hoặc "Needs investigation".>

### Evidence
- **File path:** `<đường dẫn file liên quan hoặc Not specified>`
- **API Endpoint:** `<method + endpoint hoặc N/A>`
- **Log / Error:** `<log thực tế (đã loại bỏ secret/token) hoặc Not specified>`
- **Screenshot / Reference:** `<liên kết hoặc Not specified>`

### Impact
<Phân tích mức độ ảnh hưởng đến hệ thống, dữ liệu, bảo mật hoặc trải nghiệm người dùng.>

### Suggested Resolution
<Đề xuất hướng xử lý kỹ thuật nếu có đủ cơ sở từ code/tài liệu; nếu chưa đủ cơ sở ghi "Needs investigation".>

### Acceptance Criteria
- [ ] <Điều kiện kiểm chứng cụ thể 1>
- [ ] <Điều kiện kiểm chứng cụ thể 2>
```

---

## 2. Danh mục GitHub Labels chuẩn

Trước khi gắn nhãn, đối chiếu với kết quả `gh label list --limit 200 --json name,description`. **Chỉ gắn nhãn đã tồn tại trên repository và thực sự phù hợp với nội dung.** Nếu nhãn chưa tồn tại, bỏ qua và thông báo Developer (không tự ý `gh label create` trừ khi được cho phép).

### A. Severity (`severity:*`)

| Label | Ý nghĩa sử dụng |
|---|---|
| `severity:blocker` | Lỗi nghiêm trọng làm hệ thống/chức năng chính tê liệt hoặc không thể build/deploy. |
| `severity:critical` | Lỗi nghiêm trọng gây mất dữ liệu, lỗ hổng bảo mật lớn hoặc hỏng nghiệp vụ cốt lõi. |
| `severity:high` | Lỗi quan trọng ảnh hưởng trực tiếp trải nghiệm/nghiệp vụ chính nhưng có workaround tạm hoặc phạm vi hẹp hơn critical. |
| `severity:medium` | Lỗi logic/UI/hiệu năng mức trung bình, cần khắc phục nhưng không chặn luồng chính. |
| `severity:low` | Vấn đề nhỏ, ít ảnh hưởng đến vận hành hoặc thẩm mỹ phụ. |
| `severity:informational` | Ghi nhận thông tin, tài liệu, đề xuất cải tiến không mang tính lỗi. |

### B. Priority (`priority:*`)

| Label | Ý nghĩa sử dụng |
|---|---|
| `priority:p0` | Khẩn cấp, cần xử lý ngay lập tức. |
| `priority:p1` | Ưu tiên cao trong sprint/milestone hiện tại. |
| `priority:p2` | Ưu tiên trung bình, lên lịch xử lý bình thường. |
| `priority:p3` | Ưu tiên thấp, xử lý khi có thời gian/backlog. |

### C. Type (`type:*`)

| Label | Khi nào dùng |
|---|---|
| `type:bug` | Lỗi chức năng, sai nghiệp vụ, exception, regression. |
| `type:security` | Vấn đề xác thực, phân quyền, lộ secret, injection, bảo mật dữ liệu. |
| `type:performance` | Chậm truy vấn DB, N+1 query, memory leak, lag UI, tối ưu tài nguyên. |
| `type:feature` | Yêu cầu tính năng hoặc luồng nghiệp vụ mới. |
| `type:ui-ux` | Vấn đề giao diện, Dark/Light mode, responsive, L10n hiển thị, trải nghiệm người dùng. |
| `type:validation` | Thiếu hoặc sai validation dữ liệu đầu vào (DTO, Form, API). |
| `type:refactor` | Tái cấu trúc mã nguồn không thay đổi hành vi nghiệp vụ. |
| `type:technical-debt` | Nợ kỹ thuật, code trùng lặp, cấu trúc lỗi thời cần dọn dẹp. |
| `type:testing` | Bổ sung hoặc sửa unit test, integration test, Playwright E2E test. |
| `type:database` | Schema, migration, index, ràng buộc dữ liệu MySQL/Redis. |
| `type:infrastructure` | CI/CD, Docker, deploy script, cấu hình môi trường. |
| `type:documentation` | Bổ sung/cập nhật tài liệu kiến trúc, README, hướng dẫn. |

### D. Area (`area:*`)

| Label | Phạm vi SmartSpace tương ứng |
|---|---|
| `area:frontend` | Giao diện web/UI chung (hoặc Flutter Web). |
| `area:backend` | `SmartSpace_Backend` (Spring Boot API, Service, Repository, WebSocket, FCM). |
| `area:database` | MySQL schema, migrations, `database/`, Redis cache. |
| `area:mobile` | Ứng dụng Flutter mobile nói chung. |
| `area:admin` | `smartspace_admin` (Flutter Admin App). |
| `area:client` | `smartspace_client` (Flutter Client App). |
| `area:staff` | `smartspace_staff` (Flutter Staff App). |
| `area:shared` | `mobile_shared` (shared models, interceptors, theme, widgets). |
| `area:devops` | `.github/workflows/`, `deploy/`, CI/CD, AWS/Docker. |

*(Lưu ý: Nếu repository đã có hệ nhãn convention khác, ưu tiên map sang nhãn thực tế đang có trên GitHub.)*
