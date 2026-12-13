---
name: smp-mergeFromDev
description: >-
  Đồng bộ code mới nhất từ remote branch origin/dev vào branch hiện tại của developer bằng Git Fetch và Merge an toàn; tự động git stash nếu có thay đổi chưa commit và git stash pop sau khi merge xong; cảnh báo và hỏi người dùng muốn tự sửa hay nhờ AI sửa luôn khi xuất hiện git conflict, tuyệt đối không tự push lên remote.
---

# smp-mergeFromDev

Mục đích: Đồng bộ code mới nhất từ remote branch `dev` (`origin/dev`) vào branch làm việc hiện tại của developer trong dự án **SmartSpace** theo quy trình **an toàn dữ liệu tuyệt đối**. Nếu phát hiện file chưa commit trong `git status --short` trên branch làm việc hợp lệ, skill tự động cất tạm bằng `git stash`, tiến hành fetch & merge `origin/dev`, rồi khôi phục lại bằng `git stash pop` sau khi merge xong. Khi xuất hiện bất kỳ **git conflict** nào (lúc merge `origin/dev` hoặc lúc `git stash pop`), skill cảnh báo rõ và hỏi người dùng muốn tự sửa hay nhờ AI sửa luôn giúp, **không tự ý push hoặc chuyển branch ngoài phạm vi được phép**.

> [!CAUTION]
> **NGUYÊN TẮC BẮT BUỘC VỀ AN TOÀN GIT:**
> - **KHÔNG** checkout hoặc chuyển sang branch khác (`dev`, `main`, v.v.).
> - **KHÔNG** merge branch hiện tại vào `dev` hoặc `main`.
> - **Chỉ tự động chạy `git stash push -u -m "smp-mergeFromDev-auto-stash"`** khi đang ở trên branch làm việc hợp lệ và phát hiện thay đổi chưa commit trong `git status --short`, sau đó **bắt buộc khôi phục lại bằng `git stash pop`**.
> - **KHÔNG** tự ý `git commit` các thay đổi chưa commit của developer; **KHÔNG** sử dụng `git stash drop`, `git stash clear`, `git reset --hard`, `git clean`, `git checkout -- .`, `git merge --abort` khi chưa được developer cho phép.
> - **KHÔNG** push hoặc force push lên remote repository.
> - **KHÔNG** tự ý giải quyết git conflict (cả conflict khi merge `origin/dev` lẫn conflict khi `git stash pop`, hoặc chọn `ours`/`theirs`) khi chưa hỏi và chưa được developer xác nhận.

## Dependencies (Quy tắc phải tuân thủ)
- [Shared Git Rules](../../rules/shared-git-rules.md)
- [Shared Reporting Rules](../../rules/shared-reporting-rules.md)
- [Shared Workflow](../../rules/shared-workflow.md)

---

## Quy trình thực hiện (Workflow 7 bước)

*(Lưu ý môi trường Shell: Trên Windows PowerShell 5.1 KHÔNG sử dụng toán tử `&&`; hãy tách dòng hoặc nối lệnh bằng `;` và kiểm tra `$LASTEXITCODE`. Các lệnh Git bên dưới chạy tương thích cả trên Windows PowerShell và Git Bash).*

### Bước 1 — Kiểm tra trạng thái Git ban đầu & Tự động Stash (nếu có thay đổi chưa commit)
Trước khi fetch hoặc merge bất kỳ thay đổi nào, thực thi các lệnh kiểm tra:
```powershell
git branch --show-current
git status --short
git remote -v
git ls-remote --heads origin dev
Test-Path .git/MERGE_HEAD
```
Kiểm tra các điều kiện dừng **TRƯỚC** khi thực hiện stash:
1. **Kiểm tra branch hiện tại:**
   - Nếu `git branch --show-current` trả về rỗng (trạng thái `detached HEAD`): DỪNG (`BLOCKED`) và yêu cầu developer checkout đúng feature branch trước khi tiếp tục (**không stash**).
   - Nếu branch hiện tại là `main`: **DỪNG NGAY LẬP TỨC** (`BLOCKED`). Nhánh `main` của SmartSpace là nhánh release chỉ nhận merge qua PR từ `dev`; không thực hiện merge trực tiếp từ skill này khi đang đứng trên `main` (**không stash**).
   - Nếu branch hiện tại là `dev`: Thông báo rằng **đang ở trên branch `dev`, không cần merge `origin/dev` vào chính nó** (gợi ý dùng `git pull origin dev` nếu muốn cập nhật `dev` cục bộ), và xuất báo cáo kết thúc an toàn (**không stash**).
2. **Kiểm tra trạng thái merge dở dang:**
   - Nếu `Test-Path .git/MERGE_HEAD` là `True` (đang có merge chưa hoàn tất từ trước): **DỪNG NGAY LẬP TỨC** (`BLOCKED`) và yêu cầu developer xử lý xong trạng thái merge hiện tại trước (**không stash** trạng thái đang merge dở).
3. **Kiểm tra Remote & Branch `dev`:**
   - Xác định remote đang sử dụng (mặc định `origin`). Nếu không có remote hợp lệ hoặc `git ls-remote --heads origin dev` không tìm thấy branch `dev` trên remote -> **DỪNG NGAY**, báo cáo chính xác lỗi kết nối/cấu hình remote (**không stash**).
4. **Kiểm tra Working Tree & Tự động Stash nếu có thay đổi chưa commit:**
   - Nếu `git status --short` rỗng (working tree sạch): ghi nhận `stashed = false`, chuyển sang Bước 2.
   - Nếu `git status --short` **tồn tại file thay đổi chưa commit** (staged, unstaged hoặc untracked):
     - Liệt kê minh bạch danh sách file đang thay đổi cho developer nắm được.
     - Chạy lệnh stash bao gồm cả untracked files (`-u`):
       ```powershell
       git stash push -u -m "smp-mergeFromDev-auto-stash"
       git stash list -n 1
       git status --short
       ```
     - Xác nhận lệnh `git stash push` thoát với exit code `0` và `git status --short` đã sạch; ghi nhận `stashed = true`.
     - Nếu `git stash push` thất bại (exit code khác `0`), **DỪNG NGAY** (`FAILED`), báo cáo nguyên nhân chính xác và không chạy merge.

### Bước 2 — Fetch code mới nhất từ Remote
Chỉ fetch nhánh `dev` mới nhất từ remote (không sử dụng dữ liệu `origin/dev` cũ đang lưu cục bộ):
```powershell
git fetch origin dev
git rev-parse --short HEAD
git rev-parse --short origin/dev
git log -n 1 --oneline origin/dev
```
- Xác nhận lệnh `git fetch origin dev` kết thúc với exit code `0`.
- **Hoàn tác an toàn nếu Fetch lỗi:** Nếu `git fetch origin dev` thất bại (lỗi mạng, xác thực hoặc remote) và `stashed === true`, **lập tức chạy `git stash pop`** để trả lại nguyên trạng các thay đổi chưa commit cho developer trước khi dừng và xuất báo cáo `FAILED`.

### Bước 3 — Kiểm tra lịch sử & quan hệ Commit
Kiểm tra chính xác tương quan giữa `HEAD` (branch hiện tại) và `origin/dev`:
```powershell
git rev-list --left-right --count HEAD...origin/dev
git log --oneline HEAD..origin/dev
git log --oneline origin/dev..HEAD
```
Xác định rõ:
- Số commit **behind** (`HEAD..origin/dev`): `origin/dev` có bao nhiêu commit mới mà branch hiện tại chưa có.
- Số commit **ahead** (`origin/dev..HEAD`): branch hiện tại có bao nhiêu commit riêng chưa nằm trên `origin/dev`.
- Trạng thái phân nhánh:
  - `behind === 0`: Branch hiện tại đã chứa toàn bộ commit mới nhất của `origin/dev` -> **Không cần merge**. Nếu `stashed === true`, **BẮT BUỘC chuyển sang Bước 6 (`git stash pop`)** để khôi phục thay đổi chưa commit trước khi kết thúc với trạng thái `SUCCESS`.
  - `behind > 0 && ahead === 0`: Branch hiện tại chỉ đi sau `origin/dev` (có thể fast-forward merge).
  - `behind > 0 && ahead > 0`: Hai branch đã **diverged** (cùng có commit mới riêng).

Thông báo ngắn gọn tình trạng (`ahead`, `behind`, số commit sắp tích hợp từ `origin/dev`) cho developer trước khi chạy lệnh merge.

### Bước 4 — Merge `origin/dev` vào branch hiện tại
Thực thi lệnh merge trực tiếp trên branch hiện tại:
```powershell
git merge origin/dev
```
**Điều kiện bắt buộc trong bước này:**
- Chỉ merge `origin/dev` vào branch hiện tại.
- Nếu `git merge origin/dev` thành công (exit code `0`), chuyển tiếp sang **Bước 6** (khôi phục `git stash pop` nếu `stashed === true`).
- Không checkout sang `dev` hoặc `main`, không merge ngược branch hiện tại vào `dev` hoặc `main`.
- Không push bất kỳ thay đổi nào lên remote.
- Không tự ý tạo commit thủ công ngoài merge commit (hoặc fast-forward) do Git thực hiện.
- Không sử dụng bất kỳ lệnh phá hủy dữ liệu nào (`git reset --hard`, `git clean`, `git checkout -- .`).

### Bước 5 — Xử lý khi xuất hiện Git Conflict lúc Merge `origin/dev`
Nếu lệnh `git merge origin/dev` trả về mã lỗi khác `0` và Git báo có conflict (`CONFLICT (...)`, hoặc có đường dẫn chưa hợp nhất):

1. **Dừng toàn bộ quy trình xử lý ngay lập tức.**
2. **Không chỉnh sửa** bất kỳ file conflict nào, **không tự động chọn `ours` hoặc `theirs`**.
3. **Không chạy** `git merge --abort` hoặc `git reset`, và **KHÔNG chạy `git stash pop`** khi `MERGE_HEAD` vẫn còn conflict (giữ nguyên stash an toàn cho tới khi merge xong).
4. Thu thập thông tin chẩn đoán (chỉ dùng lệnh đọc):
   ```powershell
   git status --short
   git diff --name-only --diff-filter=U
   git log -n 3 --oneline HEAD...origin/dev
   ```
   - Danh sách đầy đủ các file xảy ra conflict.
   - Loại conflict theo trạng thái Git (`UU`: both modified, `AA`: both added, `DU`/`UD`: deleted by us/them, `DD`: both deleted).
   - Trạng thái merge hiện tại (`MERGE_HEAD` đang tồn tại).
   - Nguyên nhân conflict sơ bộ (những thay đổi chạm cùng vùng code giữa branch hiện tại và `origin/dev`).
5. **Cảnh báo rõ ràng cho người dùng** danh sách file và chi tiết conflict phát hiện được (nếu `stashed === true`, thông báo thêm rằng các thay đổi chưa commit trước đó vẫn đang được giữ an toàn trong `stash@{0}`), sau đó **BẮT BUỘC hỏi người dùng** (qua `ask_question` hoặc câu hỏi trực tiếp):

   > **"Cảnh báo: Đã phát hiện git conflict khi merge `origin/dev` vào branch hiện tại. Bạn muốn tự sửa conflict hay nhờ AI sửa luôn conflict giúp?"**

   Tùy chọn đề xuất khi gọi `ask_question`:
   - `Nhờ AI sửa luôn conflict (phân tích kỹ và bảo toàn logic cả hai phía)`
   - `Tôi sẽ tự sửa conflict (giữ nguyên trạng thái conflict hiện tại)`

6. **Rẽ nhánh hành vi theo quyết định của người dùng:**
   - **Nếu người dùng chọn tự sửa:**
     - Giữ nguyên trạng thái conflict hiện tại (`MERGE_HEAD` nguyên vẹn) và giữ nguyên `stash@{0}` (nếu `stashed === true`).
     - Tuyệt đối không chỉnh sửa bất kỳ file nào đang conflict và không chạy `git merge --abort`.
     - Nhắc người dùng nhớ chạy `git stash pop` (nếu `stashed === true`) sau khi tự xử lý và hoàn tất merge xong, rồi xuất báo cáo `CONFLICT`.
   - **Nếu người dùng chọn nhờ AI sửa luôn:**
     - Đọc toàn bộ file conflict, so sánh thay đổi từ cả hai phía (`HEAD` và `origin/dev`) kèm lịch sử commit liên quan để hiểu đúng ngữ cảnh nghiệp vụ.
     - Giải quyết từng conflict theo hướng **bảo toàn logic hợp lệ của cả hai branch**; **tuyệt đối không** chọn máy móc toàn bộ `ours` hoặc `theirs`, không tự ý xóa tính năng hoặc phá vỡ nghiệp vụ đang hoạt động.
     - Nếu thiếu ngữ cảnh để quyết định logic đúng tại một điểm conflict cụ thể -> **dừng lại và hỏi người dùng** thay vì suy đoán.
     - Sau khi chỉnh sửa xong toàn bộ file conflict, kiểm tra lại không còn conflict marker (`<<<<<<<`, `=======`, `>>>>>>>`):
       ```powershell
       git diff --check
       Select-String -Path (git diff --name-only --diff-filter=U) -Pattern '^(<<<<<<<|=======|>>>>>>>)'
       ```
     - Stage các file đã xử lý xong (`git add -- "<resolved-file>"`).
     - Chạy kiểm tra phù hợp với phạm vi workspace của các file đã thay đổi (`SmartSpace_Backend`: `npm run backend:build`, `npm run backend:test:native`; `smartspace_client`: `npm run client:analyze`, `npm run client:test:native`; `smartspace_admin`: `npm run admin:analyze`, `npm run admin:test:native`; `smartspace_staff`: `npm run staff:analyze`, `npm run staff:test:native`; `mobile_shared`: `Push-Location mobile_shared; flutter analyze; Pop-Location`, `npm run shared:test:native`; `playwright/`: `npm run test:smp -- SMP-XXX` nếu có test liên quan). Nếu phát hiện lỗi logic hoặc test fail do giải quyết conflict, sửa cho đúng và kiểm tra lại trước khi hoàn tất merge.
     - Hoàn tất merge (`git commit --no-edit` hoặc `git merge --continue`), sau đó **tiếp tục sang Bước 6** (`git stash pop` nếu `stashed === true`).

### Bước 6 — Khôi phục thay đổi cục bộ bằng `git stash pop` & Xử lý Conflict (nếu có)
- Nếu `stashed === false`: bỏ qua bước này và chuyển thẳng sang **Bước 7**.
- Nếu `stashed === true`: sau khi merge `origin/dev` hoàn tất (hoặc khi `behind === 0`), chạy lệnh khôi phục:
  ```powershell
  git stash pop
  ```
- **Nếu `git stash pop` thành công (exit code `0`):** Chuyển sang **Bước 7**.
- **Nếu `git stash pop` gặp Git Conflict (exit code khác `0` / Git báo `CONFLICT`):**
  1. **Dừng ngay lập tức.** Không chỉnh sửa bất kỳ file nào đang conflict, không chọn máy móc `ours`/`theirs`, và **KHÔNG** chạy `git stash drop`, `git checkout -- .`, hay `git reset --hard` (khi `git stash pop` bị conflict, Git tự động giữ lại bản sao lưu trong `stash@{0}` nên dữ liệu gốc vẫn an toàn).
  2. Thu thập thông tin chẩn đoán:
     ```powershell
     git status --short
     git diff --name-only --diff-filter=U
     ```
  3. **Cảnh báo rõ ràng cho người dùng** rằng quá trình merge `origin/dev` đã xong nhưng xuất hiện **git conflict khi chạy `git stash pop`**, liệt kê đầy đủ file conflict và thông báo bản stash gốc vẫn đang được giữ an toàn trong `stash@{0}`. Sau đó **BẮT BUỘC hỏi người dùng** (qua `ask_question` hoặc câu hỏi trực tiếp):

     > **"Cảnh báo: Đã phát hiện git conflict khi chạy `git stash pop` để khôi phục các thay đổi chưa commit sau khi merge `origin/dev`. Bạn muốn tự sửa conflict hay nhờ AI sửa luôn conflict giúp?"**

     Tùy chọn đề xuất khi gọi `ask_question`:
     - `Nhờ AI sửa luôn conflict (phân tích kỹ và bảo toàn thay đổi cục bộ lẫn code mới từ origin/dev)`
     - `Tôi sẽ tự sửa conflict (giữ nguyên trạng thái conflict hiện tại)`

  4. **Rẽ nhánh hành vi theo quyết định của người dùng:**
     - **Nếu người dùng chọn tự sửa:**
       - Giữ nguyên trạng thái conflict hiện tại và giữ nguyên `stash@{0}`.
       - Nhắc người dùng sau khi tự giải quyết conflict và kiểm tra ổn định có thể chạy `git stash drop` để dọn bản stash backup, rồi xuất báo cáo `CONFLICT`.
     - **Nếu người dùng chọn nhờ AI sửa luôn:**
       - Đọc toàn bộ file conflict, đối chiếu phần thay đổi cục bộ trong `stash@{0}` và code mới từ `origin/dev` để hợp nhất chính xác (nếu thiếu ngữ cảnh tại điểm nào thì hỏi người dùng trước khi sửa).
       - Kiểm tra không còn bất kỳ conflict marker nào (`git diff --check` và `Select-String`).
       - Xóa cờ unmerged trong index mà vẫn giữ nguyên thay đổi ở trạng thái chưa commit như ban đầu (`git add -- "<resolved-file>"` rồi `git restore --staged -- "<resolved-file>"`).
       - Chạy kiểm tra phù hợp (analyze/build/test) theo phạm vi file bị conflict; giữ nguyên `stash@{0}` làm bản dự phòng an toàn và thông báo cho người dùng có thể tự `git stash drop` sau khi review xong, rồi chuyển sang **Bước 7**.

### Bước 7 — Kiểm tra sau khi Merge & Stash Pop hoàn tất
Sau khi merge không conflict (hoặc đã xử lý xong mọi conflict ở Bước 5/Bước 6):
1. Kiểm tra trạng thái Git:
   ```powershell
   git status --short
   ```
   - Nếu `stashed === false`: xác nhận working tree sạch.
   - Nếu `stashed === true`: xác nhận chỉ còn các thay đổi chưa commit đã được khôi phục từ stash và **không còn đường dẫn unmerged (`UU`, `AA`, `DU`, `UD`, `DD`)**.
2. Kiểm tra lịch sử commit gần nhất để xác nhận merge commit / fast-forward hợp lệ:
   ```powershell
   git log -n 5 --oneline --graph
   ```
3. Xác nhận branch hiện tại không còn behind `origin/dev` (`0` commits):
   ```powershell
   git rev-list --count HEAD..origin/dev
   ```
4. Kiểm tra chắc chắn không còn bất kỳ conflict marker (`<<<<<<<`, `=======`, `>>>>>>>`) nào còn sót lại (`git diff --check`).
5. Chạy kiểm tra phù hợp (analyze / build / test) theo phạm vi file thay đổi từ `origin/dev` nếu môi trường cho phép.
6. **Không tự ý push code lên remote.**

---

## Quy định an toàn Git (Mandatory Safety Rules)

1. Không checkout hoặc chuyển branch ngoài yêu cầu.
2. Không tự ý commit các thay đổi chưa commit trước đó của developer.
3. Chỉ dùng `git stash push -u -m "smp-mergeFromDev-auto-stash"` khi phát hiện thay đổi chưa commit trên branch hợp lệ và bắt buộc chạy `git stash pop` để khôi phục; tuyệt đối không `git stash drop`, `git stash clear`, hoặc xóa bỏ thay đổi của developer.
4. Không reset lịch sử Git (`git reset --hard`, `git rebase` ngoài phạm vi).
5. Không force push (`git push --force`, `--force-with-lease`).
6. Không push lên remote (`git push`).
7. Không tự động xử lý git conflict (lúc merge hoặc lúc `git stash pop`) khi chưa cảnh báo và chưa được developer đồng ý.
8. Không bỏ qua lỗi Git hoặc báo merge thành công khi chưa xác minh thực tế qua đầu ra lệnh.
9. Nếu xảy ra lỗi ngoài dự kiến (mạng, permission, trạng thái Git bất thường), dừng ngay và báo cáo nguyên nhân chính xác.

---

## Báo cáo kết quả (Output Format)

Sau khi kết thúc quy trình (dù `SUCCESS`, `CONFLICT`, `BLOCKED` hay `FAILED`), bắt buộc xuất báo cáo theo cấu trúc chuẩn dưới đây (chỉ điền dữ liệu thật đã quan sát từ kết quả lệnh Git/Build/Test):

```markdown
### Git Merge Report

**Branch information**
- Current branch: `<branch>`
- Remote: `<remote>`
- Source branch: `origin/dev`
- Initial working tree status: `<Clean / Dirty (liệt kê ngắn gọn)>`

**Stash information**
- Auto-stash triggered: `Yes` / `No`
- Stashed files: `<Danh sách file hoặc "Không có">`
- Stash pop result: `<Restored cleanly / Conflict detected (stash@{0} retained) / Kept in stash@{0} (not popped due to merge conflict or block) / Not applicable>`

**Merge information**
- Fetch status: `<Success / Failed>`
- Dev latest commit: `<short-hash> <message>`
- Merge result: `<Already up to date / Fast-forward / Merge commit <hash> / Conflict paused / Not executed>`
- Number of commits integrated: `<N>`

**Conflict information**
- Conflict detected: `Yes` / `No`
- Conflict stage: `<Merge origin/dev / Stash pop / None>`
- Conflicted files: `<Danh sách file hoặc "Không có">`
- Resolution status: `<Resolved by developer approval / Waiting for developer decision / Kept unresolved / Not applicable>`

**Validation**
- Git status: `<Clean / Restored uncommitted changes (no conflicts) / MERGE_HEAD active / Unmerged paths present>`
- Conflict markers: `<0 markers remaining / Chưa xử lý>`
- Build/Analyze/Test result: `<Kết quả thực tế hoặc lý do chưa chạy>`

**Final status**
- `<SUCCESS | CONFLICT | BLOCKED | FAILED>`: `<Mô tả kết quả cụ thể>`
```
