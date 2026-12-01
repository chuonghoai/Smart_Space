# Deploy SmartSpace Backend lên AWS EC2 (MySQL trên TiDB Cloud)

Hướng dẫn deploy backend Spring Boot lên một máy AWS EC2 bằng Docker Compose. Database MySQL đã được host trên **TiDB Cloud**.

```
App Flutter ──HTTPS / WSS──> [EC2]
                               ├─ Caddy    : tự cấp SSL (Let's Encrypt), reverse proxy API + WebSocket /ws
                               ├─ Backend  : Spring Boot (Java 17), cổng nội bộ 8989
                               └─ Redis    : cooldown SOS, session
                                     │ TLS :4000
                                     ▼
                               TiDB Cloud (MySQL)
```

File deploy trong repo:

| File | Vai trò |
|---|---|
| `SmartSpace_Backend/Dockerfile` | Build jar bằng Maven → chạy trên JRE 17, múi giờ `Asia/Ho_Chi_Minh` |
| `SmartSpace_Backend/.dockerignore` | Loại `target/`, `.env`, Firebase key khỏi image |
| `deploy/docker-compose.prod.yml` | Stack backend + Redis + Caddy |
| `deploy/Caddyfile` | HTTPS + reverse proxy |
| `deploy/.env.example` | Mẫu biến môi trường (domain, TiDB) |

File **bí mật** (đã git-ignore, chỉ tồn tại trên server):

| File trên server | Nguồn |
|---|---|
| `deploy/.env` | Copy từ `.env.example`, điền thông tin TiDB + domain |
| `deploy/backend.env` | Copy từ `SmartSpace_Backend/.env` ở máy dev (JWT, Mail, Cloudinary, Google, eSMS…) |
| `deploy/secrets/firebase-adminsdk.json` | Copy từ `SmartSpace_Backend/src/main/resources/*-firebase-adminsdk-*.json` |

> **Chạy lệnh ở đâu?** Dấu nhắc `PS D:\...>` là **máy Windows**; dấu nhắc `ubuntu@ip-...:~$` là **server EC2** (sau khi `ssh`). Mỗi bước bên dưới đều ghi rõ.

---

## Bước 0 — Chuẩn bị thông tin

**TiDB Cloud** (console → cluster → **Connect**): Region, Host, Port (`4000`), User (dạng `<prefix>.root`), Password, tên database. Hỏi team: có bật **IP Access List** không, đã seed dữ liệu chưa.

**GitHub**: nếu repo private, tạo *Fine-grained Personal Access Token* (Settings → Developer settings) với quyền **Contents: Read-only** cho repo.

---

## Bước 1 — Hạ tầng AWS *(trình duyệt)*

1. **Region**: chọn **trùng region với TiDB** (vd TiDB Singapore → `ap-southeast-1`). Mọi bước sau làm trong cùng region.
2. **Budgets** → Create budget → *Monthly cost budget* $100, cảnh báo email. Xem hạn credit tại **Billing → Credits**.
3. **EC2 → Key Pairs → Create**: tên `smartspace-key`, RSA, `.pem`. Lưu vào `D:\aws\`, rồi *(PowerShell Windows)*:
   ```powershell
   cd D:\aws
   icacls .\smartspace-key.pem /inheritance:r
   icacls .\smartspace-key.pem /grant:r "$($env:USERNAME):(R)"
   ```
4. **EC2 → Security Groups → Create** `smartspace-sg`, Inbound:

   | Type | Source |
   |---|---|
   | SSH (22) | **My IP** |
   | HTTP (80) | Anywhere-IPv4 |
   | HTTPS (443) | Anywhere-IPv4 |

   KHÔNG mở 8989 / 6379.
5. **EC2 → Launch instance**: Ubuntu Server 24.04 LTS, `c7i-flex.large` (*Free tier eligible*), key `smartspace-key`, security group `smartspace-sg`, ổ **30 GiB gp3**.
6. **EC2 → Elastic IPs → Allocate → Associate** vào instance. Ghi lại `<EIP>`.
7. **TiDB IP Access List** (nếu có): thêm `<EIP>`.
8. **DuckDNS** (https://www.duckdns.org): tạo subdomain, *current ip* = `<EIP>`. Domain là `<DOMAIN>`.

---

## Bước 2 — Cài đặt server

*(PowerShell Windows)*
```powershell
ssh -i D:\aws\smartspace-key.pem ubuntu@<EIP>
```

*(EC2)*
```bash
sudo apt update && sudo apt upgrade -y
sudo timedatectl set-timezone Asia/Ho_Chi_Minh

# 2GB swap cho lúc build Maven
sudo fallocate -l 2G /swapfile && sudo chmod 600 /swapfile
sudo mkswap /swapfile && sudo swapon /swapfile
echo '/swapfile none swap sw 0 0' | sudo tee -a /etc/fstab

# Docker + Compose
curl -fsSL https://get.docker.com | sudo sh
sudo usermod -aG docker ubuntu
exit
```
SSH lại, kiểm tra `docker compose version`.

Kiểm tra kết nối TiDB *(EC2)*:
```bash
docker run --rm -it mysql:8.4 mysql -h <TIDB_HOST> -P 4000 -u '<TIDB_USER>' -p \
  --ssl-mode=VERIFY_IDENTITY --ssl-ca=/etc/pki/tls/certs/ca-bundle.crt \
  -e "SELECT VERSION(); SHOW DATABASES;"
```

---

## Bước 3 — Lấy code và cấu hình bí mật

*(EC2)*
```bash
git clone https://github.com/chuonghoai/Smart_Space.git
cd Smart_Space && git checkout <nhánh-deploy>
cd deploy && mkdir -p secrets
cp .env.example .env && nano .env      # điền DOMAIN + TIDB_*  (Ctrl+O, Enter, Ctrl+X)
```

*(PowerShell Windows — cửa sổ mới, tại thư mục gốc dự án)*
```powershell
scp -i D:\aws\smartspace-key.pem SmartSpace_Backend\.env `
    ubuntu@<EIP>:~/Smart_Space/deploy/backend.env

scp -i D:\aws\smartspace-key.pem `
    SmartSpace_Backend\src\main\resources\smart-space-36687-firebase-adminsdk-fbsvc-5c08d9199a.json `
    ubuntu@<EIP>:~/Smart_Space/deploy/secrets/firebase-adminsdk.json
```

*(EC2)*
```bash
chmod 600 ~/Smart_Space/deploy/.env ~/Smart_Space/deploy/backend.env ~/Smart_Space/deploy/secrets/*
```

> `DB_PASSWORD`, `REDIS_URL` trong `backend.env` bị compose ghi đè — không cần sửa. Giữ `ESMS_SANDBOX=true` khi demo. `MAIL_PASSWORD` phải là Gmail **App Password**.

---

## Bước 4 — Chạy hệ thống

*(EC2)*
```bash
cd ~/Smart_Space/deploy
docker compose -f docker-compose.prod.yml up -d --build     # lần đầu ~5–10 phút
docker compose -f docker-compose.prod.yml logs -f backend   # chờ "Started SmartSpaceApplication", Ctrl+C để thoát
```

Kiểm tra: mở `https://<DOMAIN>/swagger-ui/index.html` (có ổ khoá HTTPS).

**Seed dữ liệu** — *chỉ khi team chưa seed* (chạy 2 lần sẽ trùng dữ liệu), sau khi backend đã khởi động (Hibernate tạo bảng):
```bash
cd ~/Smart_Space && set -a && source deploy/.env && set +a
( echo "SET time_zone='+07:00';"; cat SmartSpace_Backend/seed_data_realistic.sql ) | \
docker run -i --rm mysql:8.4 mysql -h "$TIDB_HOST" -P "${TIDB_PORT:-4000}" -u "$TIDB_USER" -p"$TIDB_PASSWORD" \
  --ssl-mode=VERIFY_IDENTITY --ssl-ca=/etc/pki/tls/certs/ca-bundle.crt "$TIDB_DATABASE"
```

> Backend dùng `ddl-auto: update` → tự sửa schema trên TiDB. Chỉ backend production nên trỏ vào database này; dev local dùng MySQL local.

---

## Bước 5 — Build APK trỏ về server *(PowerShell Windows)*

```powershell
cd D:\Smart-Space-Project\Smart_Space
.\buildApkRelease.ps1 all "--dart-define=API_URL=https://<DOMAIN>"
```

- WebSocket tự chuyển thành `wss://<DOMAIN>/ws`.
- **Build trên máy dev có SHA-1 đã đăng ký Firebase** (APK đang ký bằng debug keystore) — máy khác sẽ lỗi đăng nhập Google.
- Test bằng **4G**: đăng nhập, đặt chỗ, push, SOS + bản đồ, thống kê admin.

---

## Bước 6 — Vận hành

| Việc | Lệnh / thao tác |
|---|---|
| Cập nhật code | `cd ~/Smart_Space && git pull && cd deploy && docker compose -f docker-compose.prod.yml up -d --build backend` |
| Xem log | `docker compose -f docker-compose.prod.yml logs -f --tail=200 backend` |
| Restart backend | `docker compose -f docker-compose.prod.yml restart backend` |
| RAM/CPU | `docker stats`, `free -h` |
| Tiết kiệm credit | EC2 → **Stop** khi không dùng; **Start** lại thì container tự chạy, IP giữ nguyên |
| Kết thúc dự án | **Terminate** instance + **Release** Elastic IP |

### Xử lý lỗi thường gặp

| Triệu chứng | Nguyên nhân / Cách xử lý |
|---|---|
| `Communications link failure` | Sai `TIDB_HOST` hoặc chưa thêm `<EIP>` vào TiDB IP Access List |
| `Access denied for user` | `TIDB_USER` thiếu tiền tố `<prefix>.` hoặc sai password |
| Caddy lỗi certificate | DuckDNS chưa trỏ đúng `<EIP>` / chưa mở cổng 80 |
| Không SSH được | IP mạng đổi → sửa rule SSH về **My IP** |
| Gửi mail lỗi | `MAIL_PASSWORD` không phải Gmail App Password |
| Giờ / thống kê lệch 7 tiếng | URL JDBC thiếu `connectionTimeZone` (đã có sẵn trong compose) |
| App không kết nối | Thiếu `--dart-define=API_URL` khi build APK |

### Gọi thoại khác mạng (tuỳ chọn)

Mặc định `WEBRTC_TURN_MODE=stun_only` — đủ khi 2 máy demo cùng Wi-Fi. Gọi 4G ↔ Wi-Fi cần chạy coturn (`docker-compose.coturn.yml` ở thư mục gốc) với `--external-ip=<EIP>/<private-IP>`, mở UDP `3478` + `49152-49252` trong Security Group, và đặt `WEBRTC_TURN_MODE=coturn_hmac`, `WEBRTC_TURN_URLS=turn:<EIP>:3478`, `WEBRTC_TURN_SHARED_SECRET` trong `backend.env`.
