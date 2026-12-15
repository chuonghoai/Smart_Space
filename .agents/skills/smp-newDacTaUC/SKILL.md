---
name: smp-newDacTaUC
description: >-
  Tiếp nhận mô tả nghiệp vụ Use Case từ Developer (hoặc đối chiếu mã nguồn SmartSpace), phân tích tính nhất quán và biên soạn thành Bảng đặc tả Use Case chuẩn học thuật, hỗ trợ xuất file Word (.docx) khổ A4 để đưa trực tiếp vào báo cáo Tiểu luận chuyên ngành.
---

# smp-newDacTaUC

**Mục đích:** Chuẩn hóa quy trình tiếp nhận yêu cầu nghiệp vụ Use Case, kiểm chứng tính nhất quán (và đối chiếu source code thực tế khi làm cho dự án SmartSpace), trình bày dưới dạng **Bảng đặc tả Use Case 10 hàng × 2 cột** chuẩn mẫu `UC18 & 23.docx` và xuất trực tiếp ra file `.docx` khổ A4.

> [!CAUTION]
> **NGUYÊN TẮC BẮT BUỘC VỀ TÍNH CHÍNH XÁC & PHẠM VI:**
> - **Không tự suy diễn nghiệp vụ:** Nếu mô tả đầu vào thiếu thông tin cốt lõi (tác nhân, điều kiện, luồng xử lý, quy tắc rẽ nhánh), **DỪNG LẠI và hỏi Developer** trước khi viết.
> - **Không bịa đặt thành phần hệ thống:** Không tự tạo chức năng, API, phương thức, trạng thái hay trường dữ liệu không tồn tại.
> - **Xác thực bằng mã nguồn thực tế:** Khi đặc tả Use Case cho hệ thống SmartSpace, phải đọc code thực tế (Controller, Service, Repository, Flutter Screen/Controller) chứ không chỉ nhìn tên file hay tài liệu cũ.
> - **Phân biệt rõ độ tin cậy:** Tách bạch thông tin **đã xác thực**, thông tin **suy luận hợp lý** và thông tin **chưa đủ căn cứ**. Không dùng dữ liệu giả để lấp chỗ trống.
> - **Không thay đổi mã nguồn:** Tuyệt đối không chỉnh sửa source code Flutter/Spring Boot, database hay git state khi thực hiện skill này.

---

## Dependencies (Quy tắc & Tài nguyên tham chiếu)

- [Shared Workflow](../../rules/shared-workflow.md)
- [Shared Reporting Rules](../../rules/shared-reporting-rules.md)
- [Use Case Format & DOCX Specification](./references/usecase-format.md) *(cấu trúc 10 trường chuẩn, quy tắc đánh số `1`/`1.1`/`+ 2.2.1`, schema JSON và mẫu Markdown fallback)*
- [DOCX Export Script](./scripts/export_uc_docx.py) *(script Python xuất file `.docx` khổ A4 dùng `python-docx`)*
- Danh mục UC dự án (khi đặc tả cho SmartSpace): [List_DacTa_UC.md](../../../weekly_reports/DacTaUC/List_DacTa_UC.md)

---

## Cách gọi và tiếp nhận Arguments

- `/smp-newDacTaUC <Mã UC hoặc Tên chức năng + mô tả nghiệp vụ>`
- Ví dụ:
  - `/smp-newDacTaUC UC-08 Tiếp nhận và hoàn tất xử lý phản ánh hiện trường của Staff`
  - `/smp-newDacTaUC Viết đặc tả UC23 Xử lý hoàn trả dựa trên mô tả sau: ...`

**Quy tắc tiếp nhận:**
- Nếu Developer cung cấp tên chức năng trong SmartSpace và yêu cầu đối chiếu hệ thống, chủ động truy vết code thực tế tại `SmartSpace_Backend`, `smartspace_client`, `smartspace_admin`, `smartspace_staff`, `mobile_shared` và đối chiếu mã UC với `weekly_reports/DacTaUC/List_DacTa_UC.md` (nếu có).
- Nếu bài toán thuộc ngữ cảnh ngoài SmartSpace và mô tả chưa đủ thông tin nghiệp vụ, đặt câu hỏi làm rõ ngay ở Bước 1.

---

## Quy trình thực hiện (Workflow 5 bước)

### Bước 1 — Tiếp nhận nghiệp vụ

1. Đọc toàn bộ mô tả Use Case hoặc mã UC mà Developer cung cấp.
2. Kiểm tra sự đầy đủ của thông tin đầu vào:
   - Use Case ID & Tên chức năng.
   - Các Actor tham gia và Trigger kích hoạt.
   - Điều kiện trước, trạng thái kết quả mong đợi, luồng chính và các nhánh thay thế/ngoại lệ.
3. Nếu thiếu thông tin nghiệp vụ quan trọng và không thể xác thực từ mã nguồn dự án -> **hỏi lại Developer** trước khi sang Bước 2.

---

### Bước 2 — Phân tích nghiệp vụ (và xác thực mã nguồn nếu có)

Xác định đầy đủ 10 trường bắt buộc theo [Use Case Format](./references/usecase-format.md):

1. `Use Case ID`
2. `Tên chức năng`
3. `Mô tả`
4. `Tác nhân`
5. `Trigger`
6. `Điều kiện trước` *(Preconditions: điều kiện có sẵn trước khi bắt đầu)*
7. `Điều kiện tiên quyết` *(Postconditions theo chuẩn tài liệu mẫu: kết quả/trạng thái cần đảm bảo sau khi Use Case hoàn thành)*
8. `Luồng chính`
9. `Luồng thay thế`
10. `Luồng ngoại lệ`

**Ràng buộc xác thực:** Nếu Developer yêu cầu đặc tả cho chức năng của SmartSpace hoặc cung cấp source code để đối chiếu, đọc trực tiếp source code liên quan để xác nhận đúng trạng thái entity, điều kiện kiểm tra (`validation`/`permission`), thông báo trả về và các luồng phụ trước khi chốt nội dung.

---

### Bước 3 — Kiểm tra tính nhất quán

Trước khi biên soạn, tự kiểm tra toàn bộ 5 tiêu chí:

1. Các bước trong `Luồng chính` có trình tự nhân-quả liên kết chặt chẽ và không bị nhảy cóc bước quan trọng không?
2. Mọi bước trong `Luồng thay thế` và `Luồng ngoại lệ` có tham chiếu đúng mã bước đang tồn tại trong `Luồng chính` không?
3. Mỗi mục trong `Luồng ngoại lệ` có nêu đủ nguyên nhân lỗi, phản hồi của hệ thống và trạng thái cuối cùng không (và không chứa luồng thay thế thông thường)?
4. `Điều kiện trước` và `Điều kiện tiên quyết` có tách bạch hoàn toàn (không bị đảo lộn hay trùng lặp) không?
5. Kết quả ở `Điều kiện tiên quyết` có đáp ứng trọn vẹn mục tiêu trong `Mô tả` không?

---

### Bước 4 — Biên soạn đặc tả dạng Bảng

1. Trình bày đặc tả **bắt buộc dưới dạng bảng 10 hàng × 2 cột** (tuyệt đối không viết thành đoạn văn xuôi tự do).
2. Tuân thủ quy tắc đánh số:
   - `Luồng chính`: cấp 1 in đậm (`1. <Giai đoạn>:`, `2. <Giai đoạn>:`), cấp 2 chi tiết (`1.1`, `1.2`, `2.1`, ...), tách rõ hành động Actor và xử lý/phản hồi Hệ thống để người đọc hiểu luồng mà không cần xem code.
   - `Luồng thay thế` & `Luồng ngoại lệ`: đánh số 3 cấp bắt đầu bằng `+` (ví dụ `+ 1.3.1`, `+ 2.2.1`). Nếu không có, ghi rõ `Không có`.
3. Không lược bỏ bất kỳ hàng nào trong 10 trường bắt buộc.

---

### Bước 5 — Xuất tài liệu DOCX (ưu tiên) & Báo cáo

1. **Kiểm tra công cụ xuất `.docx`:**
   Chạy kiểm tra `python -c "import docx"` (nếu chưa có, kiểm tra khả năng dùng `pandoc` hoặc thông báo rõ cho Developer).
2. **Xuất file `.docx` khổ A4 qua `scripts/export_uc_docx.py`:**
   - Tạo file JSON UTF-8 tạm trong `$env:TEMP` (ví dụ `$env:TEMP\uc_spec.json`), không tạo file rác JSON trong workspace.
   - Chạy lệnh trên Windows PowerShell 5.1:
     ```powershell
     python ".agents/skills/smp-newDacTaUC/scripts/export_uc_docx.py" --input "$env:TEMP\uc_spec.json" --output "<thu_muc_dich>\UCXX_Ten_Chuc_Nang.docx"
     Remove-Item "$env:TEMP\uc_spec.json" -ErrorAction SilentlyContinue
     ```
   - Quy ước đặt tên file: `UCXX_Ten_Chuc_Nang.docx` (không dấu, dùng gạch dưới, ví dụ `UC08_Tiep_Nhan_Xu_Ly_Phan_Anh.docx`). Mặc định lưu tại `weekly_reports/DacTaUC/` nếu làm cho dự án SmartSpace và Developer chưa chỉ định thư mục khác.
3. **Xác minh file `.docx` sau khi tạo:**
   - Mở lại bằng `python-docx` để kiểm tra kích thước giấy A4 (`21.0cm × 29.7cm`), đủ 10 hàng × 2 cột, dòng đầu tô nền `#45B0E1`, font `Times New Roman 13pt` và không mất nội dung.
4. **Fallback Markdown:** Nếu môi trường không hỗ trợ xuất `.docx`, xuất đầy đủ bảng Markdown chuẩn 10 hàng × 2 cột theo mẫu trong [usecase-format.md](./references/usecase-format.md) và ghi rõ lý do chưa xuất được `.docx`.

---

## Tiêu chí hoàn thành (Completion Checklist)

- [ ] Đặc tả được trình bày 100% dưới dạng bảng 10 hàng × 2 cột chuẩn mẫu.
- [ ] Có đủ 10 trường bắt buộc; tách bạch đúng `Điều kiện trước` và `Điều kiện tiên quyết`.
- [ ] Các luồng được đánh số phân cấp chính xác (`1`, `1.1`, `+ 1.1.1`) và khớp chéo lẫn nhau.
- [ ] Không tự bịa nghiệp vụ, trạng thái hay dữ liệu giả; nêu rõ các điểm chưa đủ căn cứ (nếu có).
- [ ] Xuất thành công file `.docx` khổ A4 không tràn lề (hoặc cung cấp bảng Markdown kèm giải thích nếu thiếu thư viện DOCX).
- [ ] Source code và trạng thái Git của dự án hoàn toàn nguyên vẹn.
