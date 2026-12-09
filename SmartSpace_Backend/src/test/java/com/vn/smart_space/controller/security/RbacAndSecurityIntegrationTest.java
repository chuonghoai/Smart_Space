package com.vn.smart_space.controller.security;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import java.net.InetSocketAddress;
import java.net.Socket;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Kiểm thử ma trận phân quyền RBAC (401/403) và thu hồi phiên đa thiết bị tức thời.
 */
public class RbacAndSecurityIntegrationTest {

    private static final String BASE_URL = System.getProperty("smartspace.baseUrl", "http://localhost:8989");
    private static final ObjectMapper MAPPER = new ObjectMapper();
    private static final HttpClient HTTP = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(10))
            .build();

    @BeforeAll
    static void checkBackendRunning() {
        URI base = URI.create(BASE_URL);
        try (Socket socket = new Socket()) {
            socket.connect(new InetSocketAddress(base.getHost(), base.getPort()), 1500);
        } catch (Exception e) {
            fail("[LỖI] Backend chưa chạy tại " + BASE_URL + "! Bật backend trước khi chạy test.");
        }
    }

    // Test Case ID: SMP-364
    // Description: Kiểm tra ma trận phân quyền RBAC trên các endpoint trọng yếu (401 khi thiếu token; 403 khi Client/Staff gọi endpoint Admin hoặc trái vai trò, kể cả /notifications/broadcast-test và /notifications/test).
    @Test
    @DisplayName("Ma trận kiểm soát xác thực (401) và phân quyền RBAC (403) trên các endpoint trọng yếu")
    void testRbacAndUnauthenticatedSecurityMatrix() throws Exception {
        String[] unauthGetPaths = {
                "/sos/active",
                "/emergency-contacts",
                "/calls/ice-servers",
                "/notifications/my",
                "/auth/sessions",
                "/admin/sos",
                "/admin/auto-assign/config"
        };
        for (String path : unauthGetPaths) {
            assertEquals(401, get(path, null).statusCode(), "Thiếu token tại GET " + path + " phải trả 401");
        }
        assertEquals(401, post("/notifications/broadcast-test", null).statusCode());

        String clientToken = login(
                envOrDefault("pw.client.email", "PW_CLIENT_EMAIL", "user@gmail.com"),
                envOrDefault("pw.client.password", "PW_CLIENT_PASSWORD", "Ad123456!"),
                "client",
                "it-rbac-client-" + UUID.randomUUID());
        String staffToken = login(
                envOrDefault("pw.staff.email", "PW_STAFF_EMAIL", "staff1@gmail.com"),
                envOrDefault("pw.staff.password", "PW_STAFF_PASSWORD", "Ad123456!"),
                "staff",
                "it-rbac-staff-" + UUID.randomUUID());

        try {
            // Client bị chặn 403 trên các API quản trị và API test broadcast thông báo
            assertEquals(403, post("/notifications/broadcast-test", clientToken).statusCode());
            assertEquals(403, post("/notifications/test", clientToken).statusCode());
            assertEquals(403, get("/admin/sos", clientToken).statusCode());
            assertEquals(403, get("/admin/auto-assign/config", clientToken).statusCode());
            assertEquals(403, get("/admin/accounts", clientToken).statusCode());
            assertEquals(403, get("/admin/lock-requests", clientToken).statusCode());
            assertEquals(403, get("/admin/staffs", clientToken).statusCode());

            // Staff bị chặn 403 trên API quản trị, test notification và API riêng của Client
            assertEquals(403, post("/notifications/broadcast-test", staffToken).statusCode());
            assertEquals(403, post("/notifications/test", staffToken).statusCode());
            assertEquals(403, get("/emergency-contacts", staffToken).statusCode());
            assertEquals(403, get("/sos/active", staffToken).statusCode());
            assertEquals(403, get("/admin/sos", staffToken).statusCode());
            assertEquals(403, get("/admin/auto-assign/config", staffToken).statusCode());
        } finally {
            logout(clientToken);
            logout(staffToken);
        }
    }

    // Test Case ID: SMP-365
    // Description: Kiểm tra đăng nhập 2 thiết bị trên cùng tài khoản Client, thiết bị A thu hồi phiên thiết bị B qua DELETE /auth/sessions/{deviceId} làm access token thiết bị B mất hiệu lực 401 ngay lập tức.
    @Test
    @DisplayName("Thu hồi phiên thiết bị từ xa vô hiệu hóa ngay Access Token của thiết bị bị thu hồi")
    void testSessionRevocationInvalidatesAccessTokenImmediately() throws Exception {
        String email = envOrDefault("pw.client.email", "PW_CLIENT_EMAIL", "user@gmail.com");
        String password = envOrDefault("pw.client.password", "PW_CLIENT_PASSWORD", "Ad123456!");
        String deviceA = "it-sess-a-" + UUID.randomUUID();
        String deviceB = "it-sess-b-" + UUID.randomUUID();

        String tokenA = login(email, password, "client", deviceA);
        String tokenB = login(email, password, "client", deviceB);

        try {
            assertEquals(200, get("/auth/me", tokenB).statusCode(), "Token B phải hợp lệ trước khi thu hồi");

            HttpResponse<String> sessionsRes = get("/auth/sessions?currentDeviceId=" + deviceA, tokenA);
            assertEquals(200, sessionsRes.statusCode());
            assertTrue(sessionsRes.body().contains(deviceA), "Danh sách phiên phải chứa deviceA");
            assertTrue(sessionsRes.body().contains(deviceB), "Danh sách phiên phải chứa deviceB");

            HttpResponse<String> revokeRes = delete("/auth/sessions/" + deviceB, tokenA);
            assertEquals(200, revokeRes.statusCode(), "Thu hồi phiên deviceB thất bại: " + revokeRes.body());

            HttpResponse<String> meBAfterRevoke = get("/auth/me", tokenB);
            assertEquals(401, meBAfterRevoke.statusCode(),
                    "Access token của deviceB phải trả về 401 ngay sau khi phiên bị xóa khỏi Redis");
        } finally {
            logout(tokenA);
            logout(tokenB);
        }
    }

    private static String envOrDefault(String propKey, String envKey, String fallback) {
        String prop = System.getProperty(propKey);
        if (prop != null && !prop.isBlank()) {
            return prop.trim();
        }
        String env = System.getenv(envKey);
        if (env != null && !env.isBlank()) {
            return env.trim();
        }
        return fallback;
    }

    private static String login(String email, String password, String role, String deviceId) throws Exception {
        String payload = MAPPER.writeValueAsString(Map.of(
                "email", email,
                "password", password,
                "deviceId", deviceId,
                "deviceName", "Security Integration Test",
                "platform", "web",
                "role", role,
                "rememberMe", false));
        HttpResponse<String> res = HTTP.send(
                HttpRequest.newBuilder(URI.create(BASE_URL + "/auth/login"))
                        .header("Content-Type", "application/json")
                        .POST(HttpRequest.BodyPublishers.ofString(payload, StandardCharsets.UTF_8))
                        .build(),
                HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
        assertEquals(200, res.statusCode(), "Đăng nhập thất bại (" + email + "): " + res.body());
        JsonNode data = MAPPER.readTree(res.body()).path("data");
        return data.hasNonNull("access_token") ? data.get("access_token").asText() : data.path("accessToken").asText("");
    }

    private static void logout(String token) {
        if (token == null || token.isBlank()) return;
        try {
            HTTP.send(
                    HttpRequest.newBuilder(URI.create(BASE_URL + "/auth/logout"))
                            .header("Authorization", "Bearer " + token)
                            .POST(HttpRequest.BodyPublishers.noBody())
                            .build(),
                    HttpResponse.BodyHandlers.discarding());
        } catch (Exception ignored) {
        }
    }

    private static HttpResponse<String> get(String path, String token) throws Exception {
        HttpRequest.Builder builder = HttpRequest.newBuilder(URI.create(BASE_URL + path)).GET();
        if (token != null) {
            builder.header("Authorization", "Bearer " + token);
        }
        return HTTP.send(builder.build(), HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
    }

    private static HttpResponse<String> post(String path, String token) throws Exception {
        HttpRequest.Builder builder = HttpRequest.newBuilder(URI.create(BASE_URL + path))
                .POST(HttpRequest.BodyPublishers.noBody());
        if (token != null) {
            builder.header("Authorization", "Bearer " + token);
        }
        return HTTP.send(builder.build(), HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
    }

    private static HttpResponse<String> delete(String path, String token) throws Exception {
        return HTTP.send(
                HttpRequest.newBuilder(URI.create(BASE_URL + path))
                        .header("Authorization", "Bearer " + token)
                        .DELETE()
                        .build(),
                HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
    }
}
