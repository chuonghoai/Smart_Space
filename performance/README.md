# Bộ kịch bản Kiểm thử Hiệu năng & Độ trễ WebSocket – SmartSpace

Thư mục này cung cấp bộ công cụ đo lường khách quan cho các chỉ số **Performance** (`PERF-01`, `PERF-02`, `PERF-03`) và **Reliability** (`REL-01`, `REL-02`).

## 1. Thành phần

| File | Mục đích |
|---|---|
| `k6/rest-load-test.js` | Kịch bản k6 mô phỏng tối đa `50 VU` trong `3 phút` cho nhóm API đọc (`/news`, `/reports/feed`, `/reports/map`, `/reports/density`, `/admin/home/overview`), kiểm tra ngưỡng `p(95) <= 500ms`, `error < 1%`, `RPS >= 50`. |
| `k6/ws-stomp-latency.js` | Kịch bản k6 `50 VU` trong `2 phút` kiểm tra STOMP handshake `/ws` (`p(95) <= 500ms`) và độ trễ đẩy thông điệp thời gian thực (`p(95) <= 300ms`). |
| `run-perf-benchmark.mjs` | Script benchmark thuần Node.js (không cần cài thêm k6) đo trực tiếp P50/P95/P99 latency, RPS, tỷ lệ lỗi REST và độ trễ STOMP `SESSION_REVOKED`, xuất JSON kết quả thực tế. |

## 2. Cách thực thi

### Phương án A — Dùng k6 (khuyến nghị khi đo tải lớn nghiệm thu)
```powershell
k6 run -e BASE_URL=http://localhost:8989 performance/k6/rest-load-test.js
k6 run -e BASE_URL=http://localhost:8989 performance/k6/ws-stomp-latency.js
```

### Phương án B — Dùng Node.js runner có sẵn trong repo
```powershell
npm run perf:bench
# Hoặc tùy chỉnh tải và URL (ví dụ server EC2 hoặc 50 VU trong 60 giây):
node performance/run-perf-benchmark.mjs --base-url https://smartspace-project.duckdns.org --vus 50 --duration-sec 60
```

> Lưu ý: Chỉ chạy kiểm thử tải trên môi trường local/staging hoặc khi có sự cho phép vận hành của nhóm, tránh làm quá tải hạn mức miễn phí của dịch vụ bên ngoài.
