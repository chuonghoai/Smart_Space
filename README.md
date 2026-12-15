<a id="top"></a>

<div align="center">

<img src="mobile_shared/assets/icon_client.png" alt="Logo SmartSpace Client" width="128" height="128" />

<h1>SMARTSPACE</h1>

<p>
  <strong>Nền tảng Phản ánh Sự cố Khu Chung cư, Điều phối GIS và Ứng phó Khẩn cấp Thời gian thực</strong>
</p>

<p>
  Hệ sinh thái đa ứng dụng toàn diện kết nối <strong>Người dùng (Client)</strong>, <strong>Quản trị viên (Admin)</strong> và <strong>Nhân viên hiện trường (Staff)</strong> thông qua bản đồ GIS tương tác, phân tích mật độ không gian Uber H3, nhắn tin WebSocket STOMP, gọi thoại WebRTC và điều phối xử lý tự động.
</p>

<p>
  <img src="https://img.shields.io/badge/Flutter-Dart_%5E3.10.7-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter & Dart ^3.10.7" />
  <img src="https://img.shields.io/badge/Spring_Boot-4.1.0-558B2F?style=for-the-badge&logo=springboot&logoColor=white" alt="Spring Boot 4.1.0" />
  <img src="https://img.shields.io/badge/Java-17-00796B?style=for-the-badge&logo=openjdk&logoColor=white" alt="Java 17" />
  <img src="https://img.shields.io/badge/MySQL-8.0_%2F_TiDB-4479A1?style=for-the-badge&logo=mysql&logoColor=white" alt="MySQL 8.0 / TiDB" />
  <img src="https://img.shields.io/badge/Redis-7_%2F_Valkey-DC382D?style=for-the-badge&logo=redis&logoColor=white" alt="Redis 7 / Valkey" />
  <img src="https://img.shields.io/badge/Th%E1%BB%9Di_gian_th%E1%BB%B1c-STOMP_%2B_WebRTC-00796B?style=for-the-badge&logo=webrtc&logoColor=white" alt="Thời gian thực STOMP + WebRTC" />
  <img src="https://img.shields.io/badge/Ki%E1%BB%83m_th%E1%BB%AD-373_SMP_Tests-2EAD33?style=for-the-badge&logo=playwright&logoColor=white" alt="Bộ kiểm thử 373 SMP Tests" />
</p>

<p>
  <a href="#about-the-project">Giới thiệu</a> ·
  <a href="#system-applications">Ứng dụng</a> ·
  <a href="#features">Tính năng</a> ·
  <a href="#system-architecture">Kiến trúc</a> ·
  <a href="#installation--setup">Cài đặt nhanh</a> ·
  <a href="#testing--quality-assurance">Kiểm thử</a>
</p>

</div>

---

<a id="table-of-contents"></a>
## 📑 Mục lục

<table>
  <tr>
    <td width="50%" valign="top">
      <ul>
        <li><a href="#about-the-project">🧭 Giới thiệu dự án</a></li>
        <li><a href="#system-applications">📱 Các ứng dụng trong hệ thống</a></li>
        <li><a href="#features">✨ Tính năng nổi bật</a></li>
        <li><a href="#system-architecture">🏗️ Kiến trúc hệ thống</a></li>
        <li><a href="#technology-stack">🛠️ Công nghệ sử dụng</a></li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <ul>
        <li><a href="#project-structure">📁 Cấu trúc thư mục</a></li>
        <li><a href="#installation--setup">🚀 Cài đặt &amp; Khởi chạy</a></li>
        <li><a href="#testing--quality-assurance">🧪 Kiểm thử &amp; Đảm bảo chất lượng</a></li>
        <li><a href="#development-workflow">🔄 Quy trình phát triển</a></li>
        <li><a href="#license--acknowledgements">📄 Giấy phép &amp; Ghi nhận</a></li>
      </ul>
    </td>
  </tr>
</table>

---

<a id="about-the-project"></a>
## 🧭 Giới thiệu dự án

**SmartSpace** là nền tảng phản ánh sự cố không gian thông minh, giám sát bản đồ số và điều phối xử lý thời gian thực được thiết kế chuyên biệt cho **bối cảnh sinh sống tại khu chung cư** — bao gồm các vấn đề về cơ sở hạ tầng tòa nhà, vệ sinh môi trường, bảo trì tiện ích nội khu và an toàn cộng đồng cư dân.

### Vấn đề thực tế giải quyết

Các kênh tiếp nhận phản ánh truyền thống tại khu chung cư (gọi điện cho ban quản lý/lễ tân, ghi sổ hoặc nhắn tin trong nhóm chat rời rạc) thường khó theo dõi tiến độ, thiếu định vị trực quan tại khu vực nội khu và không có cơ chế nghiệm thu hai chiều. SmartSpace hợp nhất toàn bộ quy trình từ lúc cư dân ghi nhận sự cố, ban quản lý điều phối kỹ thuật viên xử lý đến khi xác nhận hoàn tất trên cùng một nền tảng đồng bộ tức thì.

### Vòng lặp vận hành cốt lõi

1. **Người dùng (Client)** (cư dân sinh sống trong khu chung cư) chụp ảnh kèm tọa độ GPS để gửi phản ánh sự cố nội khu (hoặc kích hoạt cảnh báo khẩn cấp SOS), theo dõi hạn xử lý và đánh giá kết quả sau khi hoàn tất.
2. **Quản trị viên (Admin)** giám sát trung tâm điều hành trên giao diện Web/Desktop &amp; Mobile qua bản đồ gom cụm và bản đồ nhiệt mật độ Uber H3 — phân loại, phê duyệt/từ chối, phân công thủ công hoặc qua Trung tâm Điều phối Tự động, đồng thời quản lý SOS, danh mục, nhân sự và người dùng.
3. **Nhân viên xử lý (Staff)** tiếp nhận nhiệm vụ được giao trên ứng dụng di động, di chuyển tới vị trí sự cố, trao đổi trực tiếp qua chat STOMP và gọi thoại WebRTC, nhờ đồng nghiệp làm giùm (delegation) khi cần và cập nhật minh chứng hoàn thành.

### Giá trị mang lại

- **Phản ánh nhanh tại hiện trường**: Tạo báo cáo đa phương tiện trực quan kèm định vị tự động và tùy chọn gửi ẩn danh.
- **Đồng bộ thời gian thực**: Cập nhật trạng thái tức thì qua **WebSocket STOMP** (`/ws`) và **Firebase Cloud Messaging (FCM)** giữa Client, Admin và Staff.
- **Cảnh báo chủ động theo vị trí**: Tự động cảnh báo sự cố nguy hiểm trong **bán kính 200m** (`NearbyReportsAlertModal`) và theo dõi lộ trình SOS trực tiếp.
- **Trải nghiệm tiếp cận toàn diện &amp; song ngữ**: Hỗ trợ đầy đủ **Light Mode &amp; Dark Mode** (bộ màu Teal `#00796B` + Green `#558B2F`, tương phản chuẩn WCAG AA) và bản địa hóa 100% **Tiếng Việt (`vi`) / Tiếng Anh (`en`)**.

---

<a id="system-applications"></a>
## 📱 Các ứng dụng trong hệ thống

SmartSpace được tổ chức dưới dạng monorepo gồm ba ứng dụng Flutter chuyên biệt, dùng chung gói thư viện lõi và kết nối tới máy chủ API Spring Boot.

<table>
  <tr>
    <td width="33%" align="center" valign="top">
      <br />
      <img src="mobile_shared/assets/icon_client.png" alt="Logo SmartSpace Client" width="84" height="84" />
      <h3>SmartSpace Client</h3>
      <p><code>smartspace_client/</code></p>
      <p align="left">
        Ứng dụng di động &amp; web dành cho cư dân khu chung cư để gửi phản ánh sự cố nội khu kèm GPS và hình ảnh, xem bảng tin cộng đồng, khám phá bản đồ GIS &amp; lớp mật độ H3, nhận cảnh báo nguy hiểm trong bán kính 200m, kích hoạt SOS với danh bạ khẩn cấp, đánh giá kết quả xử lý và chat/gọi thoại với nhân viên &amp; quản trị viên.
      </p>
    </td>
    <td width="33%" align="center" valign="top">
      <br />
      <img src="mobile_shared/assets/icon_admin.png" alt="Logo SmartSpace Admin" width="84" height="84" />
      <h3>SmartSpace Admin</h3>
      <p><code>smartspace_admin/</code></p>
      <p align="left">
        Cổng điều hành thích ứng Web/Desktop &amp; Mobile với bảng điều khiển KPI (<code>fl_chart</code>), bản đồ gom cụm sự cố &amp; phân tích không gian, duyệt và điều phối phản ánh qua Trung tâm Auto-Assign, giám sát SOS, quản lý nhân viên/chức vụ/danh mục/tin tức/người dùng và bỏ phiếu đa quản trị cho yêu cầu khóa tài khoản.
      </p>
    </td>
    <td width="33%" align="center" valign="top">
      <br />
      <img src="mobile_shared/assets/icon_staff.png" alt="Logo SmartSpace Staff" width="84" height="84" />
      <h3>SmartSpace Staff</h3>
      <p><code>smartspace_staff/</code></p>
      <p align="left">
        Ứng dụng tác nghiệp hiện trường giúp nhân viên theo dõi các phản ánh được phân công trên bản đồ &amp; dashboard, cập nhật tiến độ và hình ảnh nghiệm thu, tùy chỉnh vị trí đại diện (base location), ủy quyền xử lý (delegation) cho nhân viên khác và trao đổi qua chat thời gian thực &amp; gọi thoại WebRTC.
      </p>
    </td>
  </tr>
</table>

> **Thư viện di động dùng chung (`mobile_shared/`)**: Package Flutter nội bộ được sử dụng bởi cả ba ứng dụng, tập trung hóa `Dio` API client và các interceptor (auth, ngôn ngữ, xử lý lỗi), state kết nối &amp; xác thực với `Riverpod`, giám sát phiên thiết bị/JWT qua WebSocket, chat thời gian thực STOMP, engine gọi thoại `flutter_webrtc`, gom cụm bản đồ Mapbox &amp; kiểm soát tải theo khung nhìn, module News/SOS dùng chung, hệ thống theme Light/Dark `AppTheme` và gói bản địa hóa EN/VI dùng chung.

---

<a id="features"></a>
## ✨ Tính năng nổi bật

<table>
  <tr>
    <td width="50%" valign="top">
      <h4>🔐 Xác thực, Bảo mật &amp; Quản lý phiên</h4>
      <ul>
        <li>Đăng ký bằng Email + OTP, đăng nhập tài khoản và Google OAuth2 Sign-In</li>
        <li>Quên mật khẩu với mã OTP lưu trên Redis kèm thời gian chờ gửi lại</li>
        <li>Xác thực JWT Bearer (<code>nimbus-jose-jwt</code>) &amp; quản lý phiên đa thiết bị (<code>RefreshTokenSession</code>)</li>
        <li>Thu hồi phiên đăng nhập tức thì (<code>SESSION_REVOKED</code>) qua WebSocket</li>
        <li>Phân quyền chặt chẽ theo vai trò (<code>ADMIN</code>, <code>STAFF</code>, <code>CLIENT</code>)</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <h4>📝 Vòng đời Phản ánh &amp; Đánh giá xử lý</h4>
      <ul>
        <li>Tạo, chỉnh sửa và hủy phản ánh (chỉ áp dụng khi trạng thái là <code>pending</code>)</li>
        <li>Chế độ gửi ẩn danh &amp; tải lên nhiều hình ảnh qua Cloudinary</li>
        <li>Phân loại mức độ nghiêm trọng (<code>critical</code>, <code>high</code>, <code>medium</code>, <code>low</code>) &amp; danh mục</li>
        <li>Theo dõi hạn xử lý SLA, gắn nhãn quá hạn và đồng bộ hạn định kỳ</li>
        <li>Đánh giá hai chiều: <em>Đã xử lý</em> (chấm sao) hoặc <em>Chưa thỏa đáng</em> (lý do + ảnh minh chứng để Admin mở lại và xử lý lại)</li>
        <li>Bảng tin phản ánh với bộ lọc trạng thái, mức độ, khoảng ngày, từ khóa và sắp xếp <code>nearby</code> theo GPS</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h4>🎯 Điều phối, Auto-Assign &amp; Ủy quyền xử lý</h4>
      <ul>
        <li>Admin phân công nhân viên thủ công hoặc từ chối phản ánh kèm lý do</li>
        <li><strong>Trung tâm Auto-Assign</strong>: cấu hình chế độ &amp; trọng số điều phối, mô phỏng thử (dry-run), thống kê hiệu quả và nhật ký quyết định (<code>AssignmentDecisionLog</code>)</li>
        <li><strong>Nhờ làm giùm / Ủy quyền (<code>ReportDelegation</code>)</strong>: giữ thưởng tạm, chấp nhận, từ chối, hủy và thu hồi</li>
        <li>Cho phép Staff tùy chỉnh vị trí cơ sở đại diện phục vụ định tuyến khoảng cách</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <h4>🗺️ Bản đồ GIS, Mật độ H3 &amp; Cảnh báo vùng lân cận</h4>
      <ul>
        <li>Bản đồ Mapbox &amp; <code>flutter_map</code> tích hợp tải trước khung nhìn và cache độ tươi dữ liệu</li>
        <li>Gom cụm điểm phản ánh thông minh (<code>MapClusterSheet</code>), ưu tiên các sự cố nguy hiểm / đang chờ</li>
        <li>Bản đồ nhiệt mật độ lục giác <strong>Uber H3</strong> (khung <code>1m</code>–<code>12m</code> / <code>all</code>) lưu cache trên Redis</li>
        <li><strong>Cảnh báo phản ánh bán kính 200m</strong> dạng modal &amp; FCM khi người dùng đến gần khu vực có sự cố</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h4>🆘 Khẩn cấp SOS &amp; Người giám hộ</h4>
      <ul>
        <li>Kích hoạt tín hiệu SOS một chạm từ Client kèm ghi nhận chuỗi tọa độ GPS (<code>SosLocationPoint</code>)</li>
        <li>Cơ chế chống spam bằng Redis cooldown khi đóng SOS ở trạng thái <code>safe</code> hoặc <code>false_alarm</code></li>
        <li>Quản lý Danh bạ khẩn cấp &amp; xác nhận quyền giám hộ</li>
        <li>Màn hình Admin theo dõi vị trí SOS trực tiếp và xử lý kết thúc sự cố</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <h4>💬 Chat Thời gian thực, Gọi thoại WebRTC &amp; Thông báo</h4>
      <ul>
        <li>Chat WebSocket STOMP (<code>/ws</code>) hỗ trợ văn bản, thư viện ảnh/video, tin nhắn thoại, đính kèm phản ánh liên quan, trạng thái đang nhập, trực tuyến (<code>ChatPresenceService</code>) và lọc theo vai trò/chức vụ</li>
        <li><strong>Gọi thoại WebRTC 1-1</strong> (<code>flutter_webrtc</code>) dùng STUN, tùy chọn Coturn/Cloudflare TURN, nhạc chuông và kiểm soát timeout cuộc gọi</li>
        <li>Thông báo đẩy Firebase Cloud Messaging (FCM) &amp; hộp thông báo trong app hỗ trợ lọc Tất cả / Chưa đọc và điều hướng sâu</li>
      </ul>
    </td>
  </tr>
  <tr>
    <td width="50%" valign="top">
      <h4>📊 Bảng điều khiển Admin, Quản trị &amp; Nội dung</h4>
      <ul>
        <li>Tổng quan chỉ số KPI, biểu đồ xu hướng (<code>fl_chart</code>) và lịch sử hoạt động phân trang</li>
        <li>Quản lý Người dùng, Nhân viên, Chức vụ và Danh mục phản ánh</li>
        <li>Đăng tải và quản lý Tin tức hỗ trợ định dạng Markdown</li>
        <li><strong>Đề xuất khóa tài khoản đa quản trị</strong> kèm bằng chứng và cơ chế bỏ phiếu đồng thuận giữa các Admin</li>
      </ul>
    </td>
    <td width="50%" valign="top">
      <h4>🎨 Giao diện thích ứng, Theme &amp; Đa ngôn ngữ</h4>
      <ul>
        <li>Bố cục tối ưu cho cả màn hình di động lẫn web/desktop</li>
        <li>Đồng bộ hoàn chỉnh Light Mode &amp; Dark Mode theo bộ token Teal/Green (độ tương phản WCAG AA)</li>
        <li>Bản địa hóa 100% song ngữ <strong>Tiếng Việt (<code>vi</code>)</strong> &amp; <strong>Tiếng Anh (<code>en</code>)</strong> trên cả Flutter và thông điệp phản hồi từ Spring Boot</li>
      </ul>
    </td>
  </tr>
</table>

---

<a id="system-architecture"></a>
## 🏗️ Kiến trúc hệ thống

SmartSpace áp dụng kiến trúc client-server tách lớp rõ ràng, kết nối ba ứng dụng Flutter (thông qua `mobile_shared`) với backend Spring Boot N-Tier, sử dụng MySQL/TiDB Cloud, Redis/Valkey cùng các dịch vụ tích hợp thời gian thực và đa phương tiện.

```mermaid
flowchart TB
  subgraph Clients["Ứng dụng Flutter (Mobile & Web)"]
    C["SmartSpace Client\n(smartspace_client)"]
    A["SmartSpace Admin\n(smartspace_admin)"]
    S["SmartSpace Staff\n(smartspace_staff)"]
    MS["Thư viện lõi dùng chung\n(mobile_shared)"]
    C --> MS
    A --> MS
    S --> MS
  end

  Proxy["Caddy 2 Reverse Proxy\n(Tự động HTTPS / WSS khi Production)"]
  MS -- "REST API & WebSocket STOMP (/ws)" --> Proxy

  subgraph Backend["SmartSpace_Backend (Spring Boot 4.1.0 / Java 17 :8989)"]
    API["28 REST & WS Controllers\n(Bảo mật JWT + RBAC)"]
    Core["Tầng Business Services\n(Phản ánh, Auto-Assign, SOS, Chat, Call, Mật độ H3)"]
    API --> Core
  end

  Proxy --> API

  subgraph Data["Tầng Lưu trữ & Bộ nhớ đệm"]
    DB[("MySQL 8.0 (Local/CI)\nTiDB Cloud (Production TLS)")]
    Redis[("Redis 7 / Aiven Valkey\nPhiên đăng nhập, OTP, Presence, Cache H3, Cooldown SOS")]
  end

  Core --> DB
  Core --> Redis

  subgraph External["Dịch vụ Tích hợp & Media bên ngoài"]
    FCM["Firebase Admin / FCM\n(Thông báo đẩy Push)"]
    Cloud["Cloudinary\n(Lưu trữ Ảnh, Âm thanh & Video)"]
    OAuth["Google OAuth2 & Gmail SMTP\n(Đăng nhập Google & Mail OTP/Tài khoản)"]
    Map["Mapbox\n(Bản đồ GIS & Gom cụm)"]
    RTC["STUN / Coturn TURN\n(Truyền tải Tín hiệu & Thoại WebRTC)"]
  end

  Core --> FCM
  Core --> Cloud
  Core --> OAuth
  MS -. "Dữ liệu bản đồ" .-> Map
  MS -. "Thoại P2P / Relay" .-> RTC
```

### Tài liệu Kiến trúc chi tiết

| Tầng | Mô hình áp dụng | Tài liệu tham chiếu |
|---|---|---|
| **Ứng dụng Flutter** | Phân lớp UI → Controller/Provider (Riverpod) → Service → Repository → Dio API / STOMP WS, điều hướng GoRouter | [app_architecture/README.md](app_architecture/README.md) |
| **Backend Spring Boot** | Mô hình N-Tier: Controller → Kiểm tra DTO → Service (`@Transactional`) → Spring Data JPA Repository → MySQL &amp; Redis | [backend_architecture/README.md](backend_architecture/README.md) |

---

<a id="technology-stack"></a>
## 🛠️ Công nghệ sử dụng

<div align="center">
  <img src="https://skillicons.dev/icons?i=flutter,dart,java,spring,maven,mysql,redis,firebase,docker,nodejs,ts,githubactions&perline=6" alt="Ngăn xếp công nghệ SmartSpace" />
</div>

<br />

| Nhóm công nghệ | Công nghệ &amp; Thư viện chính |
|---|---|
| **Phát triển Mobile &amp; Web** | Flutter, Dart (`^3.10.7`), `flutter_riverpod` (`^2.6.1`), `go_router` (`^17.3.0`), `dio` (`^5.11.0`), `mapbox_maps_flutter`, `flutter_map` (`^8.3.2`), `fl_chart` (`^0.70.2`), `flutter_secure_storage`, `flutter_localizations`, `intl` |
| **Phát triển Backend** | Spring Boot (`4.1.0`), Java `17`, Maven, Spring Security &amp; OAuth2 Resource Server, Nimbus JOSE + JWT (`10.3`), Spring Data JPA / Hibernate, MapStruct (`1.6.3`), Lombok, Thymeleaf, Springdoc OpenAPI / Swagger UI (`2.8.8`), Uber H3 (`4.1.1`) |
| **Cơ sở dữ liệu &amp; Cache** | MySQL `8.0` (Local/CI) &amp; TiDB Cloud (Production TLS), Redis `7` (Local/Docker/CI) &amp; Aiven Valkey (Production TLS qua Lettuce) |
| **Hạ tầng &amp; Dịch vụ tích hợp** | Firebase Admin SDK (`9.2.0`) &amp; FCM, Cloudinary (`2.0.0`), Google API Client (`2.7.2`), Gmail SMTP, Mapbox Maps |
| **Giao tiếp Thời gian thực** | Spring WebSocket + STOMP (`stomp_dart_client ^3.0.1`), Gọi thoại WebRTC 1-1 (`flutter_webrtc ^1.6.3`), STUN &amp; Coturn `4.6.2` TURN / Cloudflare TURN |
| **DevOps &amp; CI/CD** | Docker &amp; Docker Compose, Caddy `2` (Reverse proxy tự động HTTPS/WSS), GitHub Actions (`playwright-automation.yml`), quy trình triển khai AWS EC2 |
| **Kiểm thử &amp; QA** | Playwright (`^1.65.1`, TypeScript), JUnit 5 / Spring Boot Test, Flutter Test, JaCoCo (`0.8.12`), k6 &amp; Node.js Benchmark hiệu năng |

---

<a id="project-structure"></a>
## 📁 Cấu trúc thư mục

```text
SmartSpace/
├── .github/
│   ├── scripts/detect-changes.mjs           # Kiểm tra đường dẫn thay đổi để kích hoạt CI
│   └── workflows/playwright-automation.yml  # Pipeline CI đầy đủ (Backend, Admin, Staff, Client)
├── SmartSpace_Backend/                      # Backend Spring Boot 4.1.0 / Java 17 (REST API & WS)
│   ├── src/main/java/com/vn/smart_space/
│   │   ├── configuration/                   # Cấu hình Security/JWT, Redis, WebSocket STOMP, Firebase, Swagger, i18n
│   │   ├── consts/                          # Các enum nghiệp vụ (severity, status, role, SOS, delegation)
│   │   ├── controller/                      # 28 REST & STOMP controllers theo từng phân hệ
│   │   ├── dto/                             # Request & response DTOs
│   │   ├── exception/                       # Xử lý ngoại lệ tập trung
│   │   ├── mapper/                          # MapStruct mappers
│   │   ├── model/                           # JPA entities (Report, SosAlert, ChatMessage, CallSession, ...)
│   │   ├── repository/                      # Spring Data JPA & Redis repositories
│   │   ├── service/                         # Tầng xử lý nghiệp vụ
│   │   ├── utils/                           # Tiện ích dùng chung phía backend
│   │   └── validation/                      # Custom validators
│   ├── src/main/resources/                  # application.yaml, application-local.yaml, i18n, mẫu email HTML
│   ├── src/test/                            # JUnit unit tests, controller integration & app context tests
│   ├── Dockerfile                           # Multi-stage build Maven + Eclipse Temurin 17 JRE
│   ├── docker-compose.yaml                  # Container Redis 7 phục vụ môi trường local
│   ├── pom.xml                              # Cấu hình Maven & JaCoCo plugin
│   ├── seed_data.sql                        # Dữ liệu mẫu chuẩn cho kiểm thử & CI
│   └── seed_data_realistic.sql              # Bộ dữ liệu demo thực tế
├── mobile_shared/                           # Package Flutter dùng chung (API, auth, chat, call, map, theme, l10n)
│   ├── assets/                              # Logo nhận diện (icon_client, icon_admin, icon_staff) & nhạc chuông
│   ├── lib/                                 # Core mạng, interceptors, theme, tính năng & l10n dùng chung
│   └── test/                                # Unit test dùng chung cho Flutter
├── smartspace_client/                       # Ứng dụng Flutter Client (mobile & web)
├── smartspace_admin/                        # Cổng điều hành Flutter Admin (web/desktop & mobile)
├── smartspace_staff/                        # Ứng dụng Flutter Staff (mobile & web)
├── deploy/
│   ├── Caddyfile                            # Cấu hình Caddy tự động cấp HTTPS & proxy WebSocket
│   ├── docker-compose.prod.yml              # Stack Production (Caddy + Backend + Redis -> TiDB Cloud)
│   └── .env.example                         # Mẫu biến môi trường cho domain & TiDB
├── playwright/                              # Bộ kiểm thử tự động Playwright E2E & API đa dự án
│   ├── backend/                             # Spec kiểm thử REST API, RBAC & Realtime
│   ├── admin/                               # Spec kiểm thử Web Admin E2E
│   ├── staff/                               # Spec kiểm thử Web Staff E2E
│   ├── client/                              # Spec kiểm thử Web Client E2E
│   ├── config/ fixtures/ helpers/ scripts/  # Trình quản lý dịch vụ, static SPA server & runner SMP
├── performance/                             # Kịch bản k6 & Node.js đo hiệu năng REST / độ trễ STOMP
├── app_architecture/                        # Tài liệu kiến trúc Flutter, GoRouter & quy chuẩn L10n
├── backend_architecture/                    # Tài liệu kiến trúc Backend N-Tier, bảo mật & luồng API
├── docs/
│   ├── TestCases/                           # 373 tài liệu đặc tả test case SMP-001..SMP-373
│   ├── TestCaseList.md                      # Danh mục tổng hợp toàn bộ test case
│   ├── deploy-aws.md                        # Hướng dẫn triển khai từng bước lên AWS EC2 + TiDB Cloud
│   ├── HowToDesignUI-UX.md                  # Tài liệu hướng dẫn thiết kế UI/UX
│   ├── evaluation/                          # Kế hoạch kiểm thử tương thích & đánh giá khả dụng SUS
│   └── sql/                                 # Các script SQL migration
├── scripts/help.mjs                         # Lệnh trợ giúp CLI (`npm run help`)
├── docker-compose.coturn.yml                # Dịch vụ Coturn TURN server cho cuộc gọi WebRTC khác mạng
├── package.json                             # Bộ lệnh điều phối monorepo
├── playwright.config.ts                     # Cấu hình Playwright cho 4 project
├── runAllTests.ps1                          # Chạy toàn bộ Playwright + Native test và in báo cáo tổng hợp
├── testapi.ps1                              # Công cụ chạy kịch bản integration test Backend trực tiếp
├── update_ip.ps1                            # Tự động lấy LAN IP máy host ghi vào mobile_shared/assets/local.json
├── buildApkRelease.ps1 / buildApkDebug.ps1  # Script đóng gói APK Release & Debug cho Android
├── installApkRelease.ps1 / installApkDebug.ps1
├── PRODUCT.md                               # Định nghĩa sản phẩm, đối tượng & nguyên tắc thiết kế
├── DESIGN.md                                # Hệ thống Design Token (Light/Dark, màu sắc, typography)
└── README.md
```

---

<a id="installation--setup"></a>
## 🚀 Cài đặt &amp; Khởi chạy

### 1. Yêu cầu môi trường (Prerequisites)

Đảm bảo máy phát triển đã cài đặt đầy đủ các công cụ sau:

- **Java 17 (JDK)** &amp; **Maven 3.9+** (hoặc dùng `SmartSpace_Backend/mvnw`)
- **Flutter SDK** tương thích với **Dart `^3.10.7`**
- **Node.js 22+** &amp; **npm** *(chỉ dùng làm task runner cho monorepo và chạy Playwright — không thay thế Flutter hoặc Maven)*
- **MySQL 8.0** (cài local) hoặc cụm **TiDB Cloud**
- **Docker &amp; Docker Compose** (để chạy Redis `7` local và Coturn TURN server tùy chọn)

### 2. Clone mã nguồn

```bash
git clone https://github.com/chuonghoai/Smart_Space.git
cd Smart_Space
```

### 3. Cấu hình biến môi trường

Tạo các file `.env` cục bộ:

<details>
<summary><strong>Biến môi trường Backend (<code>SmartSpace_Backend/.env</code>)</strong></summary>

| Biến môi trường | Mục đích | Ghi chú |
|---|---|---|
| `DB_CONNECTION` | Chuỗi kết nối JDBC chính (MySQL / TiDB Cloud) | Mặc định: `jdbc:mysql://localhost:3306/smart_space?createDatabaseIfNotExist=true` |
| `DB_USERNAME` / `DB_PASSWORD` | Tài khoản đăng nhập cơ sở dữ liệu | `DB_USERNAME` mặc định là `root` |
| `DB_LOCAL_CONNECTION` / `DB_LOCAL_USERNAME` / `DB_LOCAL_PASSWORD` | Giá trị ghi đè khi chạy Spring profile `local` | Khai báo trong `application-local.yaml` |
| `REDIS_URL` | URI kết nối Redis hoặc Valkey TLS | Mặc định: `redis://localhost:6379` |
| `JWT_SIGNER_KEY` | Khóa ký HS512 cho JWT token | Bắt buộc |
| `MAIL_USERNAME` / `MAIL_PASSWORD` | Tài khoản Gmail SMTP | `MAIL_PASSWORD` cần dùng Gmail App Password |
| `GOOGLE_CLIENT_ID` / `GOOGLE_CLIENT_SECRET` / `GOOGLE_REDIRECT_URI` | Tích hợp đăng nhập Google OAuth2 | Redirect mặc định trỏ về `/auth/google/callback` |
| `CLOUDINARY_CLOUD_NAME` / `CLOUDINARY_API_KEY` / `CLOUDINARY_API_SECRET` | Tải lên và lưu trữ hình ảnh, âm thanh, video | Thư mục mặc định là `smartspace` trong `application.yaml` |
| `WEBRTC_STUN_URLS` / `WEBRTC_TURN_MODE` | Cấu hình ICE cho cuộc gọi WebRTC | Các chế độ: `stun_only` (mặc định), `coturn_hmac`, `cloudflare`, `static_env` |

> **Firebase Admin SDK**: Đặt file JSON service account của Firebase vào `SmartSpace_Backend/src/main/resources/` khớp với giá trị `firebase.service-account-path` trong `SmartSpace_Backend/src/main/resources/application.yaml`.

</details>

<details>
<summary><strong>File môi trường cho các ứng dụng Flutter (<code>smartspace_client/.env</code>, <code>smartspace_admin/.env</code>, <code>smartspace_staff/.env</code>)</strong></summary>

| Biến môi trường | Mục đích |
|---|---|
| `GOOGLE_CLIENT_ID` | Client ID phục vụ đăng nhập Google Sign-In |
| `MAPBOX_ACCESS_TOKEN` | Token truy cập Mapbox để hiển thị bản đồ GIS |

</details>

> Với môi trường **Production trên AWS EC2 + Caddy + TiDB Cloud** (`deploy/.env.example` và `deploy/docker-compose.prod.yml`), vui lòng xem hướng dẫn chi tiết tại [docs/deploy-aws.md](docs/deploy-aws.md) và cấu hình Valkey TLS tại [SmartSpace_Backend/README.md](SmartSpace_Backend/README.md).

### 4. Khởi chạy hạ tầng

Khởi động container **Redis 7** phục vụ quản lý phiên đăng nhập, OTP, trạng thái trực tuyến, cache mật độ H3 và cooldown SOS:

```bash
cd SmartSpace_Backend
docker compose up -d redis
```

*(Tùy chọn)* Khi cần kiểm thử gọi thoại WebRTC khác mạng (ví dụ giữa 4G và Wi-Fi), khởi chạy thêm **Coturn** TURN server từ thư mục gốc:

```bash
docker compose -f docker-compose.coturn.yml up -d
```

### 5. Khởi chạy Backend

Chạy máy chủ Spring Boot trên cổng `8989`:

```bash
# Chạy với cấu hình mặc định (dùng DB_CONNECTION trong SmartSpace_Backend/.env)
npm run backend:dev

# Hoặc chạy với profile 'local' chỉ kết nối MySQL trên máy cá nhân
npm run backend:dev:local
```

Sau khi ứng dụng khởi động, kiểm tra trạng thái qua:
- **Swagger UI**: `http://localhost:8989/swagger-ui/index.html`
- **OpenAPI Spec**: `http://localhost:8989/v3/api-docs`
- *(Tùy chọn)* Sau lần chạy đầu tiên để Hibernate tạo bảng (`ddl-auto: update`), bạn có thể import `SmartSpace_Backend/seed_data.sql` hoặc `SmartSpace_Backend/seed_data_realistic.sql` vào schema `smart_space`.

### 6. Cài đặt gói phụ thuộc Flutter

Cài đặt các package Node.js phục vụ task runner/Playwright và đồng bộ dependency cho `mobile_shared` cùng ba ứng dụng Flutter:

```bash
npm install
npm run flutter:get
```

> Trên Windows, các lệnh `npm run client:dev`, `npm run admin:dev` và `npm run staff:dev` sẽ tự động chạy `update_ip.ps1` để ghi địa chỉ IPv4 LAN của máy host vào `mobile_shared/assets/local.json`, giúp thiết bị Android thật và máy ảo kết nối được tới Backend cục bộ.

### 7. Chạy &amp; Đóng gói ứng dụng

```bash
# Chạy các ứng dụng Flutter (tự động cập nhật LAN IP và mở cổng 9090)
npm run client:dev
npm run admin:dev
npm run staff:dev

# Chạy trực tiếp bản Flutter Web trên Chrome (cổng 9090)
npm run client-web:dev
npm run admin-web:dev
npm run staff-web:dev
```

```bash
# Đóng gói JAR Backend & build APK Release / Debug
npm run backend:build
npm run build:release    # Cho phép chọn tương tác Backend Local LAN hoặc AWS EC2
npm run build:debug      # Build APK Debug cho cả 3 app Client, Admin, Staff
npm run install:release  # Cài đặt APK Release lên thiết bị Android qua ADB

# Xem toàn bộ hơn 40 lệnh sẵn có trong monorepo
npm run help
```

---

<a id="testing--quality-assurance"></a>
## 🧪 Kiểm thử &amp; Đảm bảo chất lượng

SmartSpace duy trì danh mục QA tập trung ([docs/TestCaseList.md](docs/TestCaseList.md)) quản lý **373 test case chuẩn hóa** (`SMP-001` – `SMP-373`), bao phủ cả Native Unit/Widget/Integration Test lẫn Playwright Automation E2E/API.

### Phân bổ bộ kiểm thử

| Phân hệ | Số lượng | Dải mã SMP | Công cụ kiểm thử |
|---|---:|---|---|
| **Spring Boot Backend** (`SmartSpace_Backend` + `playwright/backend`) | 172 | `SMP-164`–`SMP-315`, `SMP-336`–`SMP-345`, `SMP-361`–`SMP-370` | JUnit 5, Spring Boot Test, Playwright API |
| **Flutter Admin** (`smartspace_admin` + `playwright/admin`) | 85 | `SMP-062`–`SMP-140`, `SMP-346`–`SMP-350`, `SMP-371` | Flutter Test, Playwright Web |
| **Flutter Client** (`smartspace_client` + `playwright/client`) | 67 | `SMP-001`–`SMP-061`, `SMP-356`–`SMP-360`, `SMP-372` | Flutter Test, Playwright Web |
| **Flutter Staff** (`smartspace_staff` + `playwright/staff`) | 29 | `SMP-141`–`SMP-163`, `SMP-351`–`SMP-355`, `SMP-373` | Flutter Test, Playwright Web |
| **Flutter Shared** (`mobile_shared`) | 20 | `SMP-316`–`SMP-335` | Flutter Test |
| **Tổng cộng** | **373** | **`SMP-001` – `SMP-373`** | **Native + Playwright** |

### Các lệnh kiểm thử

```bash
# Chạy toàn bộ Native + Playwright và in báo cáo chi tiết ra terminal (Windows PowerShell)
npm run test:full

# Kiểm thử tự động Playwright E2E & API
npm run test:all          # Chạy song song cả 4 project (backend, admin, staff, client)
npm run backend:test      # Kiểm thử REST/Auth/Realtime API Backend
npm run admin:test        # Kiểm thử E2E giao diện Web Admin
npm run staff:test        # Kiểm thử E2E giao diện Web Staff
npm run client:test       # Kiểm thử E2E giao diện Web Client
npm run test:smp -- SMP-001   # Chạy đích danh 1 test case theo mã SMP

# Kiểm thử Native (JUnit & Flutter Test)
npm run backend:test:native        # Unit test Backend (không cần server đang chạy)
npm run backend:test:integration   # Controller integration test (cần Backend chạy tại :8989)
npm run backend:test:app           # Kiểm thử toàn bộ Spring Boot context (cần MySQL + Redis)
npm run client:test:native         # Unit/widget test cho smartspace_client
npm run admin:test:native          # Unit/widget test cho smartspace_admin
npm run staff:test:native          # Unit/widget test cho smartspace_staff
npm run shared:test:native         # Unit test cho mobile_shared

# Phân tích mã tĩnh & đo độ phủ (Coverage)
npm run analyze:all                # Chạy flutter analyze cho cả 4 package Flutter
npm run backend:coverage           # Xuất báo cáo độ phủ JaCoCo cho Backend
npm run client:coverage            # Đo độ phủ Flutter (tương tự với admin, staff, shared)
```

- **Chạy kịch bản tương tác Backend trực tiếp (`testapi.ps1`)**: Dùng lệnh `.\testapi.ps1 help` hoặc `.\testapi.ps1 <CommandName>` (ví dụ: `CreateReport`, `HandleReport`, `SosAndEmergency`, `WebSocketStomp`, `RbacSecurity`) để thực thi 22 kịch bản kiểm thử tích hợp end-to-end với Backend đang chạy.
- **Đo kiểm hiệu năng &amp; độ trễ WebSocket**: Chạy `npm run perf:bench` hoặc dùng các kịch bản k6 (`performance/k6/rest-load-test.js`, `performance/k6/ws-stomp-latency.js`) — xem hướng dẫn tại [performance/README.md](performance/README.md).

### Quy trình CI/CD với GitHub Actions

Workflow [.github/workflows/playwright-automation.yml](.github/workflows/playwright-automation.yml) được kích hoạt tự động khi có `push` hoặc `pull_request` vào `main` và `dev`:

- **Nhận diện thay đổi theo đường dẫn**: `.github/scripts/detect-changes.mjs` phân tích phạm vi file thay đổi trước khi chạy các job kiểm thử.
- **Dịch vụ kiểm thử độc lập**: Tự động khởi tạo container **MySQL 8.0** và **Redis 7** riêng cho từng job.
- **Chạy song song đa phân hệ**: Thực thi song song 4 job `backend-test`, `admin-test`, `staff-test`, `client-test` (kết hợp Native + Playwright) và tổng hợp kết quả tại job `summary`, lưu trữ report artifact trong 14 ngày.

---

<a id="development-workflow"></a>
## 🔄 Quy trình phát triển

- **Chiến lược nhánh (Branch Strategy)**: `main` lưu giữ phiên bản ổn định; `dev` là nhánh tích hợp chính; các tính năng mới và bản sửa lỗi được phát triển trên nhánh riêng (`feat/*`, `fix/*`) trước khi tạo Pull Request.
- **Quy ước Commit**: Áp dụng Conventional Commits (`feat`, `fix`, `build`, `style`, `refactor`, `docs`, `chore`) kèm phạm vi module như `admin`, `staff`, `client`, `backend`, `chat`, `scripts`, `test`.
- **Tiêu chuẩn kiểm duyệt (Quality Gates)**: Mọi thay đổi UI bắt buộc hỗ trợ đầy đủ Light Mode &amp; Dark Mode (`DESIGN.md`) và bản địa hóa 100% EN/VI (không hardcode text hiển thị); tuân thủ phân lớp kiến trúc trong `app_architecture/` và `backend_architecture/`, đồng thời vượt qua toàn bộ kiểm tra CI.

### Tài liệu tham khảo bổ sung

| Tài liệu | Nội dung |
|---|---|
| [PRODUCT.md](PRODUCT.md) | Định vị sản phẩm, chân dung người dùng và các nguyên tắc cốt lõi |
| [DESIGN.md](DESIGN.md) | Hệ thống Design System (bảng màu Teal/Green, Light/Dark Mode, typography) |
| [app_architecture/README.md](app_architecture/README.md) | Quy chuẩn Clean Architecture, GoRouter và L10n cho Flutter |
| [backend_architecture/README.md](backend_architecture/README.md) | Kiến trúc N-Tier, quy tắc bảo mật và vòng đời API Backend |
| [SmartSpace_Backend/README.md](SmartSpace_Backend/README.md) | Cấu hình Redis / Aiven Valkey TLS và triển khai Backend |
| [docs/deploy-aws.md](docs/deploy-aws.md) | Hướng dẫn triển khai thực tế lên AWS EC2 + Caddy + TiDB Cloud |
| [docs/TestCaseList.md](docs/TestCaseList.md) | Danh mục 373 kịch bản kiểm thử chuẩn `SMP-XXX` |
| [performance/README.md](performance/README.md) | Hướng dẫn chạy benchmark hiệu năng REST &amp; WebSocket STOMP |

---

<a id="license--acknowledgements"></a>
## 📄 Giấy phép &amp; Ghi nhận

- **Giấy phép (License)**: Repository hiện chưa công bố file `LICENSE` ở thư mục gốc. Thông tin bản quyền tài nguyên âm thanh đi kèm được ghi nhận tại [mobile_shared/assets/audio/LICENSE-AUDIO.md](mobile_shared/assets/audio/LICENSE-AUDIO.md).
- **Ghi nhận công nghệ**: Dự án sử dụng các nền tảng và thư viện mã nguồn mở gồm [Flutter](https://flutter.dev/), [Spring Boot](https://spring.io/projects/spring-boot), [Riverpod](https://riverpod.dev/), [GoRouter](https://pub.dev/packages/go_router), [Uber H3](https://h3geo.org/), [Mapbox](https://www.mapbox.com/), [Redis](https://redis.io/), [Playwright](https://playwright.dev/), [k6](https://k6.io/), [Caddy](https://caddyserver.com/) và [coturn](https://github.com/coturn/coturn).

---

<div align="center">

<img src="mobile_shared/assets/icon_client.png" alt="Logo SmartSpace" width="48" height="48" />

<p><strong>SmartSpace</strong> — Nền tảng Phản ánh &amp; Điều phối Sự cố Khu Chung cư Thông minh Thời gian thực</p>

<p>
  <a href="app_architecture/README.md">Kiến trúc App</a> ·
  <a href="backend_architecture/README.md">Kiến trúc Backend</a> ·
  <a href="docs/deploy-aws.md">Triển khai AWS</a> ·
  <a href="docs/TestCaseList.md">Danh mục QA</a> ·
  <a href="#top">Lên đầu trang</a>
</p>

<sub>Phát triển với Flutter, Spring Boot, Redis và WebSocket STOMP.</sub>

</div>
