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
| `deploy/docker-compose.prod.yml` | Stack backend + Redis + Caddy (backend dùng image do CI build) |
| `deploy/docker-compose.build.yml` | Override build image ngay trên server (lần đầu / khi CI lỗi) |
| `deploy/deploy.sh` | Script deploy chạy trên EC2: pull image ECR → đổi container → health check → tự rollback |
| `.github/workflows/deploy-backend.yml` | CI/CD: build image → push ECR → deploy qua AWS SSM (xem Bước 7) |
| `deploy/Caddyfile` | HTTPS + reverse proxy |
| `deploy/.env.example` | Mẫu biến môi trường (domain, TiDB) |

File **bí mật** (đã git-ignore, chỉ tồn tại trên server):

| File trên server | Nguồn |
|---|---|
| `deploy/.env` | Copy từ `.env.example`, điền thông tin TiDB + domain |
| `deploy/backend.env` | Copy từ `SmartSpace_Backend/.env` ở máy dev (JWT, Mail, Cloudinary, Google…) |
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

> `DB_PASSWORD`, `REDIS_URL` trong `backend.env` bị compose ghi đè — không cần sửa. `MAIL_PASSWORD` phải là Gmail **App Password**.

---

## Bước 4 — Chạy hệ thống

*(EC2)*
```bash
cd ~/Smart_Space/deploy
# Lần đầu build ngay trên server (~5–10 phút); từ lần sau CI/CD lo (Bước 7)
docker compose -f docker-compose.prod.yml -f docker-compose.build.yml up -d --build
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
| Cập nhật code | **Tự động**: merge vào `main` → workflow *Deploy Backend* (Bước 7). Không `git pull` tay trên server nữa |
| Rollback | Actions → *Deploy Backend* → *Run workflow* → `ref` = SHA cũ |
| Commit đang chạy | `cat ~/Smart_Space/deploy/.state/last_good_sha` |
| Build tay (CI/ECR lỗi) | `cd ~/Smart_Space/deploy && docker compose -f docker-compose.prod.yml -f docker-compose.build.yml up -d --build backend` |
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

---

## Bước 7 — CI/CD tự động deploy backend

```
Merge vào main (đổi SmartSpace_Backend/** hoặc deploy/**)  ── hoặc ──  Actions → Run workflow (deploy/rollback tay)
  └─► .github/workflows/deploy-backend.yml
       ├─ Resolve Target Commit : commit phải thuộc main
       ├─ Wait for CI Tests     : chờ check "Final Summary" (Playwright Automation Testing) của đúng commit đó pass
       ├─ Build & Push Image    : docker build → ECR, tag = full commit SHA (bỏ qua nếu image đã có)
       └─ Deploy to EC2         : AWS SSM Run Command → git checkout <sha> → deploy/deploy.sh <sha>
                                    ├─ pull image ECR (EC2 dùng IAM role, không lưu secret)
                                    ├─ đổi container backend, chờ healthcheck /v3/api-docs (≤ 5 phút)
                                    ├─ lỗi → tự rollback về image + commit chạy tốt trước đó
                                    └─ áp dụng thay đổi compose/Caddyfile, smoke test https://<DOMAIN>
```

GitHub Actions ra lệnh cho EC2 qua **SSM**: không mở cổng 22 cho GitHub, không lưu SSH key. GitHub gọi AWS bằng access key của một IAM user **chỉ có quyền tối thiểu** (push 1 repo ECR + gửi lệnh tới 1 EC2), lưu trong *environment secrets* `production` — tài khoản AWS **Free plan** không tạo được OIDC identity provider nên chưa dùng token ngắn hạn được.

> Làm **7.1 → 7.3 trước khi merge** các file CI/CD vào `main`. Khi chưa đặt variable `EC2_INSTANCE_ID`, workflow tự bỏ qua (không báo lỗi).

### 7.1 — AWS

Làm trên **AWS Console** (đúng region của EC2). Có thể dùng **CloudShell** (biểu tượng `>_`) với các lệnh CLI bên dưới, nhưng tài khoản mới đang xác minh sẽ chưa mở được CloudShell.

**Account ID**: bấm tên tài khoản góc trên phải. **Instance ID / Region**: chạy trên EC2:
```bash
TOKEN=$(curl -s -X PUT http://169.254.169.254/latest/api/token -H "X-aws-ec2-metadata-token-ttl-seconds: 60")
curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/instance-id; echo
curl -s -H "X-aws-ec2-metadata-token: $TOKEN" http://169.254.169.254/latest/meta-data/placement/region; echo
```

*CLI (CloudShell)* — điền 3 giá trị đầu rồi chạy lần lượt từng khối:

```bash
REGION=ap-southeast-1
INSTANCE_ID=i-xxxxxxxxxxxxxxxxx          # EC2 → Instances → Instance ID
ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)
ECR_REPO=smartspace/backend
```

**a) ECR** — tag bất biến, scan lỗ hổng khi push, chỉ giữ 15 image gần nhất.

*Console*: **Elastic Container Registry → Private registry → Repositories → Create repository** → name `smartspace/backend`, *Image tag mutability* **Immutable** → Create. Mở repo → **Lifecycle Policy → Create rule**: priority `1`, *Image status* **Any**, *Image count more than* `15` → Save.

*CLI*:
```bash
aws ecr create-repository --region $REGION --repository-name $ECR_REPO \
  --image-tag-mutability IMMUTABLE --image-scanning-configuration scanOnPush=true
aws ecr put-lifecycle-policy --region $REGION --repository-name $ECR_REPO --lifecycle-policy-text \
  '{"rules":[{"rulePriority":1,"description":"Keep last 15 images","selection":{"tagStatus":"any","countType":"imageCountMoreThan","countNumber":15},"action":{"type":"expire"}}]}'
```

**b) IAM role cho EC2** (SSM + pull ECR).

*Console*: **EC2 → Instances** → chọn instance → tab **Security** → xem *IAM Role*.
- Đã có role → **IAM → Roles** → mở role đó → **Add permissions → Attach policies** → thêm `AmazonSSMManagedInstanceCore`, `AmazonEC2ContainerRegistryReadOnly`.
- Trống → **IAM → Roles → Create role** → *AWS service* / *EC2* → tick 2 policy trên → name `smartspace-ec2-role` → Create. Rồi **EC2 → Instances** → chọn instance → **Actions → Security → Modify IAM role** → chọn `smartspace-ec2-role` → Update.

*CLI* — kiểm tra trước instance đã có role chưa:
```bash
aws ec2 describe-iam-instance-profile-associations --region $REGION \
  --filters Name=instance-id,Values=$INSTANCE_ID --query 'IamInstanceProfileAssociations[].IamInstanceProfile.Arn'
```
- Đã có role → chỉ cần `attach-role-policy` 2 policy bên dưới vào role đó.
- Chưa có (`[]`) → tạo mới:
```bash
aws iam create-role --role-name smartspace-ec2-role --assume-role-policy-document \
  '{"Version":"2012-10-17","Statement":[{"Effect":"Allow","Principal":{"Service":"ec2.amazonaws.com"},"Action":"sts:AssumeRole"}]}'
aws iam attach-role-policy --role-name smartspace-ec2-role --policy-arn arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore
aws iam attach-role-policy --role-name smartspace-ec2-role --policy-arn arn:aws:iam::aws:policy/AmazonEC2ContainerRegistryReadOnly
aws iam create-instance-profile --instance-profile-name smartspace-ec2-profile
aws iam add-role-to-instance-profile --instance-profile-name smartspace-ec2-profile --role-name smartspace-ec2-role
sleep 15
aws ec2 associate-iam-instance-profile --region $REGION --instance-id $INSTANCE_ID \
  --iam-instance-profile Name=smartspace-ec2-profile
```

**c) IAM user cho GitHub Actions** (quyền tối thiểu: push đúng 1 repo ECR, gửi lệnh đúng 1 instance):

1. **IAM → Users → Create user** → name `smartspace-github-deploy`, **không** tick *Provide user access to the AWS Management Console* → Next → *Attach policies directly*, **không chọn policy nào** → Next → **Create user**.
2. Mở user → tab **Permissions → Add permissions → Create inline policy** → chế độ **JSON** → dán đoạn dưới, thay `<REGION>`, `<ACCOUNT_ID>`, `<INSTANCE_ID>` (mỗi giá trị 2 chỗ) → Next → name `deploy` → **Create policy**:
   ```json
   {
     "Version": "2012-10-17",
     "Statement": [
       { "Sid": "EcrAuth", "Effect": "Allow", "Action": "ecr:GetAuthorizationToken", "Resource": "*" },
       { "Sid": "EcrPush", "Effect": "Allow",
         "Action": ["ecr:BatchCheckLayerAvailability", "ecr:BatchGetImage", "ecr:CompleteLayerUpload", "ecr:DescribeImages",
                    "ecr:GetDownloadUrlForLayer", "ecr:InitiateLayerUpload", "ecr:PutImage", "ecr:UploadLayerPart"],
         "Resource": "arn:aws:ecr:<REGION>:<ACCOUNT_ID>:repository/smartspace/backend" },
       { "Sid": "SsmRunDeploy", "Effect": "Allow", "Action": "ssm:SendCommand",
         "Resource": ["arn:aws:ec2:<REGION>:<ACCOUNT_ID>:instance/<INSTANCE_ID>",
                      "arn:aws:ssm:<REGION>::document/AWS-RunShellScript"] },
       { "Sid": "SsmReadResult", "Effect": "Allow", "Action": "ssm:GetCommandInvocation", "Resource": "*" }
     ]
   }
   ```
3. Tab **Security credentials → Access keys → Create access key** → use case *Application running outside AWS* → Next → description `github-actions` → **Create access key**.
4. Copy **Access key ID** và **Secret access key** (secret chỉ hiện **một lần**) → dán thẳng vào GitHub ở bước 7.3. **Không** lưu ra file, không gửi qua chat/Zalo/Messenger.

> **Bảo quản key:** đổi key mỗi ~90 ngày (tạo key mới → cập nhật GitHub secret → *Deactivate* rồi *Delete* key cũ). Nghi lộ key → vào user → **Deactivate** key ngay. Khi tài khoản nâng lên Paid plan, nên chuyển sang OIDC để bỏ hẳn access key.

### 7.2 — Chuẩn bị EC2 *(EC2, qua SSH)*

```bash
sudo snap install aws-cli --classic
aws sts get-caller-identity                    # "Arn" phải chứa assumed-role/smartspace-ec2-role
sudo snap restart amazon-ssm-agent             # để agent nhận IAM role mới
docker run --rm eclipse-temurin:17-jre curl --version   # healthcheck cần curl trong image
cd ~/Smart_Space && git status                 # phải sạch (chỉ file đã git-ignore) và `git fetch` chạy không hỏi mật khẩu
```

Kiểm tra trên console: **Systems Manager → Fleet Manager** thấy instance ở trạng thái **Online** (có thể mất 1–5 phút).

### 7.3 — GitHub *(cần quyền admin repo)*

1. **Settings → Environments → New environment** `production` → *Deployment branches and tags*: **Selected branches** → thêm `main`. *(Không bật Required reviewers: job build và deploy đều dùng environment này nên sẽ bị hỏi duyệt 2 lần.)*
2. Trong environment `production` → **Environment secrets → Add environment secret** (để ở environment chứ không ở repository: chỉ job chạy từ `main` mới đọc được key):

   | Secret | Giá trị |
   |---|---|
   | `AWS_ACCESS_KEY_ID` | Access key ID ở 7.1 c) |
   | `AWS_SECRET_ACCESS_KEY` | Secret access key ở 7.1 c) |

3. **Settings → Secrets and variables → Actions → tab Variables** (để ở *Variables*, **không** để ở *Secrets*: giá trị secret bị che làm hỏng output giữa các job):

   | Variable | Ví dụ |
   |---|---|
   | `AWS_REGION` | `ap-southeast-1` |
   | `ECR_REPOSITORY` | `smartspace/backend` |
   | `EC2_INSTANCE_ID` | `i-0abc...` |
   | `PROD_DOMAIN` | `<DOMAIN>` (không có `https://`) — dùng cho smoke test |
   | `EC2_APP_DIR`, `EC2_APP_USER` | *Tuỳ chọn*, mặc định `/home/ubuntu/Smart_Space`, `ubuntu` |

4. **Settings → Branches (hoặc Rules) → `main`**: *Require a pull request* + *Require status checks* → chọn **Final Summary**.

### 7.4 — Deploy lần đầu & diễn tập rollback

1. Merge PR chứa các file CI/CD vào `main` → workflow *Deploy Backend* tự chạy (hoặc **Actions → Deploy Backend → Run workflow**, nhánh `main`, để trống `ref`).
2. Theo dõi tab **Actions**: *Wait for CI Tests* chờ test xong (~15–40 phút) trong khi *Build & Push Image* chạy song song.
3. Lần đầu, `deploy.sh` lấy image đang chạy (build tay ở Bước 4) làm bản `previous` → vẫn rollback được nếu lỗi.
4. Kiểm tra `https://<DOMAIN>/swagger-ui/index.html` + test app qua 4G.
5. **Diễn tập rollback**: Run workflow với `ref` = SHA commit trước đó trên `main` → xác nhận backend chạy lại bản cũ → Run workflow lần nữa (để trống `ref`) để về bản mới nhất.

> **Lưu ý schema:** backend dùng `ddl-auto: update`, rollback image **không** rollback cột/bảng đã thêm. Mọi thay đổi entity phải tương thích ngược (chỉ thêm cột nullable, không đổi tên/xoá cột đang dùng).

### 7.5 — Xử lý lỗi CI/CD

| Triệu chứng | Nguyên nhân / Cách xử lý |
|---|---|
| Mọi job đều *skipped* | Chưa đặt variable `EC2_INSTANCE_ID`, hoặc chạy workflow từ nhánh khác `main` |
| `Credentials could not be loaded` / `security token ... is invalid` | Chưa đặt 2 secret trong environment `production` (không phải repository secrets), hoặc copy thiếu ký tự |
| `AccessDenied ... not authorized to perform ecr:...` / `ssm:SendCommand` | Inline policy `deploy` còn sót `<REGION>`/`<ACCOUNT_ID>`/`<INSTANCE_ID>` hoặc sai giá trị |
| *Wait for CI Tests* fail | Test của commit đó fail/bị huỷ → sửa rồi merge lại. Rollback khẩn cấp: tick `skip_test_gate` |
| SSM `Undeliverable` / `InvalidInstanceId` | Instance chưa *Online* trong Fleet Manager → kiểm tra IAM role EC2, `sudo snap restart amazon-ssm-agent` |
| `aws CLI not found` | Chưa cài ở Bước 7.2 |
| `git checkout` báo *would be overwritten* | Có file tracked bị sửa trực tiếp trên server → `git status`, bỏ thay đổi đó (secrets đã git-ignore, không bị ảnh hưởng) |
| `backend did not become healthy` | Mở nhóm log *EC2 output* (có 80 dòng log backend). Script đã tự rollback về bản trước |
| `Caddy rejected the new Caddyfile` | Backend đã chạy bản mới; sửa Caddyfile và merge lại, Caddy vẫn dùng cấu hình cũ |
| Smoke test fail nhưng EC2 báo thành công | Kiểm tra DNS DuckDNS / Caddy / Security Group cổng 443 |
