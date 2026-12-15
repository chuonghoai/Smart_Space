# Resolution Report & Skill Delegation Reference (`/smp-resolveIssue`)

Tài liệu tham chiếu nhanh cho việc điều phối skill chuyên biệt, phân loại trạng thái xác minh và xuất Completion Report trong `/smp-resolveIssue`.

---

## 1. Ma trận điều phối Skill (Delegation Matrix)

| Nhóm vấn đề của GitHub Issue | Skill được điều phối | Quy trình & Tài liệu áp dụng | Hành động khi hoàn tất phân tích |
|---|---|---|---|
| **Functional / Business Logic Bug**, API sai hành vi, sai dữ liệu, Validation Bug, Auth/Authz Bug, UI Interaction Bug, Integration Bug, Runtime Exception, Regression Bug | [`/smp-fixbug`](../../smp-fixbug/SKILL.md) | 5 bước của `/smp-fixbug` (`Understand -> Trace -> Git History -> Root Cause -> Plan/Fix`) + `shared-ui-l10n-rules.md` | Triển khai sửa lỗi (hoặc chờ duyệt Plan nếu chưa được ủy quyền sửa code / phạm vi lớn), chạy test & regression |
| **Performance**, DB Query Optimization, Memory/CPU Optimization, Architecture Improvement, Code Quality, Refactoring, Technical Debt, Scalability, Resource Optimization | [`/smp-optimize`](../../smp-optimize/SKILL.md) | 6-Phase Workflow của `/smp-optimize` + [`layer-trace-checklist.md`](../../smp-optimize/references/layer-trace-checklist.md) | Trình bày Plan & xin xác nhận nếu thay đổi lớn / đụng `mobile_shared` / API contract / DB schema; triển khai đồng bộ & kiểm chứng |
| **Mixed Issue** *(chứa cả Bug và Optimization)* | Phối hợp `/smp-fixbug` + `/smp-optimize` | Tách phạm vi từng phần, xử lý tuần tự/thống nhất không trùng lặp code | Kiểm thử lại toàn bộ hành vi nghiệp vụ lẫn hiệu năng/chất lượng liên quan |
| **Unsupported Issue** *(Feature mới hoàn toàn, UI redesign lớn, thay đổi kiến trúc diện rộng)* | Không ép vào `fixbug`/`optimize`; đề xuất [`/smp-newFeature`](../../smp-newFeature/SKILL.md) / [`/smp-analyzeTask`](../../smp-analyzeTask/SKILL.md) / [`design-taste-frontend`](../../design-taste-frontend/SKILL.md) | Đánh giá phạm vi & rủi ro kiến trúc | **DỪNG**, thông báo Developer và chỉ tiếp tục khi đã chọn đúng quy trình triển khai |

---

## 2. Tiêu chí gán trạng thái kết quả (Status Criteria)

| Trạng thái | Điều kiện bắt buộc để gán | Lưu ý trung thực |
|---|---|---|
| **`Resolved`** | Code đã sửa đúng Root Cause, mọi Acceptance Criteria của Issue được kiểm chứng và các lệnh test/analyze liên quan đều **PASS** | Tuyệt đối không gán nếu thiếu bằng chứng kiểm thử hoặc phải skip test |
| **`Partially Resolved`** | Đã hoàn thành một phần giải pháp hoặc sửa xong code nhưng còn Acceptance Criteria / test integration chưa xác minh được do giới hạn môi trường | Nêu rõ phần đã hoàn tất và phần còn thiếu |
| **`Blocked`** | Không thể tiến hành hoặc tiếp tục do thiếu điều kiện tiên quyết (chưa đăng nhập `gh`, Issue đang `Closed` chờ xác nhận, thiếu dependency/môi trường, xung đột kiến trúc chờ quyết định) | Ghi rõ blocker và điều kiện cần để gỡ bỏ |
| **`Unresolved`** | Chưa tìm được hướng xử lý chắc chắn (ví dụ không thể tái hiện lỗi, không đủ thông tin đầu vào) | Không đoán mò hoặc sửa đại để che triệu chứng |

---

## 3. Mẫu Completion Report chuẩn (`/smp-resolveIssue`)

```markdown
## Issue Resolution Report (`/smp-resolveIssue`)

### 1. Issues Summary
| Issue ID | GitHub # | Title | State | Delegation | Resolution Status |
|---|---|---|---|---|---|
| I-SMP-025 | #112 | ... | OPEN | `/smp-fixbug` | Resolved |

### 2. Root Cause & Changes Applied
- **[I-SMP-025] (#112):**
  - **Root Cause:** ...
  - **Shared Root Cause / Dependencies:** *(nếu có nhiều Issue liên quan)*
  - **Files Changed:** `...`
  - **Summary of Fix / Optimization:** ...

### 3. Verification & Acceptance Criteria
- **Acceptance Criteria Check:**
  - [x] / [ ] Criterion 1 — *(bằng chứng thực tế)*
- **Commands / Tests Executed:**
  - `<command>`: PASS / FAIL / NOT RUN *(nêu rõ phạm vi & lý do nếu chưa chạy)*
- **Regression & Git Diff Audit:**
  - `git status --short` / `git diff --stat`: Không có thay đổi ngoài phạm vi; các thay đổi chưa commit trước đó được bảo toàn.

### 4. Out-of-Scope Findings *(nếu có)*
- Phát hiện thêm vấn đề X tại `<file>` — chưa sửa để giữ nguyên phạm vi *(đề xuất tạo Issue bằng `/smp-newIssue` nếu cần)*.

### 5. Recommended GitHub Issue Status & Next Steps
- **Đề xuất trạng thái GitHub Issue:** Giữ `OPEN` / Đề xuất đóng `#112` sau khi Developer review.
- **Thao tác GitHub / Git chờ xác nhận:** Chưa tự ý đóng Issue, gắn label, commit hay tạo PR. Vui lòng xác nhận nếu muốn thực hiện bước tiếp theo.
```
