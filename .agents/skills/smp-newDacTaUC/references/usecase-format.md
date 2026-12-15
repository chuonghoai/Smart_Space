# Chuẩn Đặc tả Use Case & Định dạng Xuất DOCX (`smp-newDacTaUC`)

Tài liệu quy chuẩn cấu trúc bảng, đánh số luồng xử lý và định dạng Microsoft Word (`.docx`) cho đặc tả Use Case của dự án **SmartSpace**, được chuẩn hóa từ tài liệu mẫu `UC18 & 23.docx`.

---

## 1. Cấu trúc bảng bắt buộc (10 hàng × 2 cột)

Mỗi Use Case **BẮT BUỘC** được trình bày trong một bảng gồm **2 cột**, giữ nguyên tên 10 trường ở cột trái và thứ tự chính xác như sau:

| STT | Trường thông tin (Cột trái) | Quy định nội dung đặc tả (Cột phải) |
|---:|---|---|
| 1 | `Use Case ID` | Mã định danh Use Case (ví dụ `UC-08`, `UC18`). Hàng đầu tô nền `#45B0E1`, in đậm cả 2 cột. |
| 2 | `Tên chức năng` | Tên ngắn gọn, phản ánh đúng nghiệp vụ chính. |
| 3 | `Mô tả` | Giải thích rõ mục đích, phạm vi chức năng và giá trị mang lại cho người dùng/hệ thống. |
| 4 | `Tác nhân` | Liệt kê đầy đủ các Actor trực tiếp tham gia (ví dụ: `Người dân (Client), Nhân viên (Staff), Quản trị viên (Admin)`). |
| 5 | `Trigger` | Sự kiện thực tế kích hoạt Use Case bắt đầu (thao tác nút bấm, truy cập màn hình, hoặc sự kiện hệ thống). |
| 6 | `Điều kiện trước` | **Preconditions:** Các điều kiện tiên quyết cần được đáp ứng **trước khi** Use Case bắt đầu (trạng thái đăng nhập, quyền, dữ liệu đầu vào hợp lệ). |
| 7 | `Điều kiện tiên quyết` | **Postconditions (theo quy ước tên trường trong tài liệu mẫu `UC18 & 23.docx`):** Kết quả hoặc trạng thái hệ thống/dữ liệu cần được đảm bảo **sau khi** Use Case hoàn thành. **Tuyệt đối không nhầm lẫn nội dung với `Điều kiện trước`.** |
| 8 | `Luồng chính` | Các bước xử lý chính tuần tự theo phân cấp `1`, `1.1`, `1.2`, `2`, `2.1`... Nêu rõ hành động của Actor và phản hồi/xử lý của Hệ thống. |
| 9 | `Luồng thay thế` | Các nhánh nghiệp vụ rẽ nhánh hợp lệ, đánh số tham chiếu 3 cấp đến đúng bước của Luồng chính (ví dụ `+ 1.3.1`, `+ 2.2.1`). Nếu không có, ghi rõ `Không có`. |
| 10 | `Luồng ngoại lệ` | Các tình huống lỗi, điều kiện không hợp lệ hoặc bất thường khiến luồng không tiếp tục được, đánh số tham chiếu 3 cấp (ví dụ `+ 1.1.1`, `+ 4.3.1`). Nếu không có, ghi rõ `Không có`. |

---

## 2. Quy tắc viết từng phần

### 2.1. Phân biệt `Điều kiện trước` và `Điều kiện tiên quyết`
- **`Điều kiện trước`:** Trạng thái có sẵn **trước thời điểm Trigger** (ví dụ: đã đăng nhập, tài khoản không bị khóa, bản ghi ở trạng thái `pending`).
- **`Điều kiện tiên quyết`:** Trạng thái đạt được **sau khi Use Case kết thúc** (ví dụ: bản ghi chuyển sang `processing`, thông báo được gửi, dữ liệu lịch sử được ghi nhận).

### 2.2. Quy tắc đánh số và trình bày `Luồng chính`
- Chia luồng chính thành các giai đoạn/nhánh chính cấp 1 (in đậm): `1. <Tên giai đoạn>:`, `2. <Tên giai đoạn>:`, ...
- Các bước chi tiết bên trong đánh số cấp 2: `1.1`, `1.2`, `1.3`, `2.1`, `2.2`, ...
- Mỗi bước phải phân biệt rõ:
  - **Hành động Actor:** Actor/Người dùng/Nhân viên/Quản trị viên thao tác gì trên giao diện hoặc gửi yêu cầu gì.
  - **Phản hồi & xử lý Hệ thống:** Hệ thống kiểm tra gì, lưu/cập nhật trạng thái nào, gửi thông báo gì và hiển thị kết quả gì.
- Viết đủ chi tiết ở mức nghiệp vụ để người đọc hiểu trọn vẹn luồng xử lý mà không cần mở source code; **không** tự bịa API, bảng dữ liệu hay trạng thái không tồn tại.

### 2.3. Quy tắc viết `Luồng thay thế`
- Tham chiếu chính xác tới bước tương ứng trong `Luồng chính` bằng định dạng `+ <giai_đoạn>.<bước>.<thứ_tự>` (ví dụ `+ 2.2.1`, `+ 3.1.1`).
- Mô tả đầy đủ 3 ý: **(1) Điều kiện kích hoạt** -> **(2) Cách hệ thống xử lý** -> **(3) Kết quả/trạng thái sau nhánh thay thế**.
- Nếu Use Case không có luồng thay thế thực tế, ghi rõ `Không có`.

### 2.4. Quy tắc viết `Luồng ngoại lệ`
- Tham chiếu chính xác tới bước phát sinh ngoại lệ trong `Luồng chính` bằng định dạng `+ <giai_đoạn>.<bước>.<thứ_tự>` (ví dụ `+ 1.1.1`, `+ 4.3.1`).
- Mô tả đầy đủ 3 ý: **(1) Nguyên nhân / điều kiện lỗi** -> **(2) Phản hồi của hệ thống (thông báo, rollback, chặn thao tác)** -> **(3) Trạng thái cuối cùng**.
- **Không** đưa các nhánh rẽ nghiệp vụ bình thường (như người dùng chọn nút Hủy có chủ đích hay chọn phương án xử lý hợp lệ khác) vào `Luồng ngoại lệ`.
- Nếu Use Case không có ngoại lệ đặc thù, ghi rõ `Không có`.

---

## 3. Quy chuẩn xuất tài liệu Word (`.docx`) khổ A4

Script `scripts/export_uc_docx.py` tự động định dạng theo chuẩn báo cáo học thuật:
- **Khổ giấy:** A4 (`21.0 cm × 29.7 cm`).
- **Canh lề:** Trái `3.0 cm`, Phải `2.0 cm`, Trên `2.0 cm`, Dưới `2.0 cm` (bề rộng vùng nội dung `16.0 cm`).
- **Font chữ:** `Times New Roman`, cỡ `13 pt` xuyên suốt bảng và tiêu đề văn bản (caption bảng `12 pt` in đậm/nghiêng hoặc `13 pt` đồng bộ).
- **Bố cục phía trên bảng:**
  - Tiêu đề mục: `Chức năng <Tên chức năng>`
  - Chú thích bảng: `Bảng <Số>: Đặc tả chức năng <Tên chức năng>` (hoặc `Bảng: Đặc tả chức năng <Tên chức năng>` nếu chưa gán số chương/bảng).
- **Kích thước bảng cố định (chống tràn lề Word):**
  - Tổng chiều rộng bảng: `16.0 cm` (`autofit = False`, `tblLayout = fixed`).
  - Cột trái (Tên trường): `3.6 cm`, chữ in đậm, căn trên.
  - Cột phải (Nội dung đặc tả): `12.4 cm`, căn trên, giãn dòng `1.15`, khoảng cách đoạn `2 pt` – `4 pt`.
  - Hàng đầu (`Use Case ID`): tô nền `#45B0E1`, chữ đậm cả hai cột, bật `tblHeader` lặp lại đầu bảng nếu sang trang.
  - Viền bảng: nét đơn màu đen mảnh (`sz=4`) bao quanh đầy đủ các ô.
  - Ngắt trang: khóa tách hàng (`cantSplit`) cho các hàng ngắn (`Use Case ID` đến `Điều kiện tiên quyết`, `Luồng thay thế`, `Luồng ngoại lệ` nếu ngắn) và cho phép `Luồng chính` dài ngắt trang tự nhiên mà không mất dữ liệu.
- **Quy ước đặt tên file:** `UCXX_Ten_Chuc_Nang.docx` (ví dụ `UC08_Tiep_Nhan_Va_Xu_Ly_Phan_Anh.docx`).

---

## 4. Schema JSON đầu vào cho `scripts/export_uc_docx.py`

```json
{
  "use_case_id": "UC-08",
  "ten_chuc_nang": "Tiếp nhận và hoàn tất xử lý phản ánh hiện trường",
  "table_caption": "Bảng 2.1: Đặc tả chức năng tiếp nhận và hoàn tất xử lý phản ánh hiện trường",
  "mo_ta": "Mô tả tổng quan mục đích và phạm vi nghiệp vụ...",
  "tac_nhan": "Nhân viên xử lý sự cố (Staff)",
  "trigger": "Nhân viên mở danh sách phản ánh được phân công...",
  "dieu_kien_truoc": "Nhân viên đã đăng nhập với tài khoản đang hoạt động...",
  "dieu_kien_tien_quyet": "Trạng thái phản ánh được cập nhật thành đã xử lý...",
  "luong_chinh": [
    {
      "title": "Xem danh sách phản ánh được phân công",
      "steps": [
        "Nhân viên truy cập màn hình Công việc được giao trên ứng dụng.",
        "Hệ thống truy vấn danh sách phản ánh phân công cho nhân viên và hiển thị kèm trạng thái, mức độ, hạn xử lý."
      ]
    },
    {
      "title": "Cập nhật kết quả hoàn tất xử lý",
      "steps": [
        "Nhân viên mở chi tiết phản ánh, nhấn Hoàn tất xử lý, nhập ghi chú và đính kèm ảnh minh chứng.",
        "Hệ thống kiểm tra hợp lệ, cập nhật trạng thái phản ánh và gửi thông báo tới người phản ánh."
      ]
    }
  ],
  "luong_thay_the": [
    "+ 1.1.1 Nhân viên sử dụng bộ lọc theo trạng thái hoặc quá hạn để thu hẹp danh sách công việc cần ưu tiên."
  ],
  "luong_ngoai_le": [
    "+ 2.2.1 Nếu thiếu ảnh minh chứng hoặc ghi chú bắt buộc, hệ thống giữ nguyên trạng thái hiện tại và hiển thị thông báo yêu cầu bổ sung."
  ]
}
```

---

## 5. Mẫu Fallback Markdown (khi môi trường không hỗ trợ xuất `.docx`)

```markdown
**Chức năng <Tên chức năng>**

*Bảng: Đặc tả chức năng <Tên chức năng>*

| Trường thông tin | Nội dung đặc tả |
|---|---|
| **Use Case ID** | **UC-XX** |
| **Tên chức năng** | <Tên chức năng> |
| **Mô tả** | <Mô tả> |
| **Tác nhân** | <Tác nhân> |
| **Trigger** | <Trigger> |
| **Điều kiện trước** | <Điều kiện trước> |
| **Điều kiện tiên quyết** | <Điều kiện tiên quyết> |
| **Luồng chính** | **1. <Giai đoạn 1>:**<br>1.1 <Bước 1.1><br>1.2 <Bước 1.2><br>**2. <Giai đoạn 2>:**<br>2.1 <Bước 2.1> |
| **Luồng thay thế** | + 1.1.1 <Nhánh thay thế> *(hoặc `Không có`)* |
| **Luồng ngoại lệ** | + 2.1.1 <Ngoại lệ> *(hoặc `Không có`)* |
```
