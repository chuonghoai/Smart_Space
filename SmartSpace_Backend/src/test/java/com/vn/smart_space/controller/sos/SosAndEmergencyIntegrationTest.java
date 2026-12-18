package com.vn.smart_space.controller.sos;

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
import java.util.LinkedHashMap;
import java.util.Map;
import java.util.UUID;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Kiểm thử tích hợp Live HTTP cho Danh bạ khẩn cấp (/emergency-contacts) và SOS (/sos, /admin/sos).
 */
public class SosAndEmergencyIntegrationTest {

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

    // Test Case ID: SMP-361
    // Description: Kiểm tra luồng CRUD Danh bạ khẩn cấp của Client (tạo, đọc, cập nhật, xóa) và chặn quyền 403 đối với Admin/Staff.
    @Test
    @DisplayName("CRUD Danh bạ khẩn cấp cho Client và chặn quyền 403 đối với Admin/Staff")
    void testEmergencyContactCrudAndRoleRestriction() throws Exception {
        String clientToken = login(
                envOrDefault("pw.client.email", "PW_CLIENT_EMAIL", "user@gmail.com"),
                envOrDefault("pw.client.password", "PW_CLIENT_PASSWORD", "Ad123456!"),
                "client");
        String adminToken = login(
                envOrDefault("pw.admin.email", "PW_ADMIN_EMAIL", "admin@gmail.com"),
                envOrDefault("pw.admin.password", "PW_ADMIN_PASSWORD", "Ad123456!"),
                "admin");
        String staffToken = login(
                envOrDefault("pw.staff.email", "PW_STAFF_EMAIL", "staff1@gmail.com"),
                envOrDefault("pw.staff.password", "PW_STAFF_PASSWORD", "Ad123456!"),
                "staff");

        String createdId = null;
        try {
            assertEquals(403, get("/emergency-contacts", adminToken).statusCode(),
                    "Admin không được phép gọi /emergency-contacts");
            assertEquals(403, get("/emergency-contacts", staffToken).statusCode(),
                    "Staff không được phép gọi /emergency-contacts");

            HttpResponse<String> initialList = get("/emergency-contacts", clientToken);
            assertEquals(200, initialList.statusCode());
            JsonNode initialData = MAPPER.readTree(initialList.body()).path("data");
            assertTrue(initialData.isArray(), "Danh sách liên hệ phải là mảng");
            assertTrue(initialData.size() < 5,
                    "Tài khoản kiểm thử đã có tối đa 5 liên hệ khẩn cấp, không thể tạo mới");

            String suffix = String.format("%07d", Math.abs(UUID.randomUUID().hashCode()) % 10_000_000);
            String phone = "098" + suffix;

            Map<String, Object> createBody = new LinkedHashMap<>();
            createBody.put("name", "Liên hệ kiểm thử SMP-361");
            createBody.put("phone", phone);
            createBody.put("relationship", "RELATIVE");
            createBody.put("consent_confirmed", true);

            HttpResponse<String> createRes = post("/emergency-contacts", createBody, clientToken);
            assertEquals(200, createRes.statusCode(), "Tạo liên hệ khẩn cấp thất bại: " + createRes.body());
            JsonNode createdData = MAPPER.readTree(createRes.body()).path("data");
            createdId = createdData.path("id").asText();
            assertFalse(createdId.isBlank(), "ID liên hệ vừa tạo không được rỗng");
            assertEquals("Liên hệ kiểm thử SMP-361", createdData.path("name").asText());

            HttpResponse<String> listAfterCreate = get("/emergency-contacts", clientToken);
            assertEquals(200, listAfterCreate.statusCode());
            assertTrue(listAfterCreate.body().contains(createdId),
                    "GET /emergency-contacts phải chứa bản ghi vừa tạo");

            Map<String, Object> updateBody = new LinkedHashMap<>();
            updateBody.put("name", "Liên hệ đã cập nhật SMP-361");
            updateBody.put("phone", phone);
            updateBody.put("relationship", "FRIEND");
            updateBody.put("consent_confirmed", true);

            HttpResponse<String> updateRes = put("/emergency-contacts/" + createdId, updateBody, clientToken);
            assertEquals(200, updateRes.statusCode(), "Cập nhật liên hệ thất bại: " + updateRes.body());
            assertEquals("Liên hệ đã cập nhật SMP-361",
                    MAPPER.readTree(updateRes.body()).path("data").path("name").asText());

            HttpResponse<String> deleteRes = delete("/emergency-contacts/" + createdId, clientToken);
            assertEquals(200, deleteRes.statusCode(), "Xóa liên hệ thất bại: " + deleteRes.body());
            createdId = null;
        } finally {
            if (createdId != null && !createdId.isBlank()) {
                delete("/emergency-contacts/" + createdId, clientToken);
            }
            logout(clientToken);
            logout(adminToken);
            logout(staffToken);
        }
    }

    // Test Case ID: SMP-362
    // Description: Kiểm tra luồng SOS đầu-cuối (kích hoạt / cập nhật tọa độ / Admin tiếp nhận / báo an toàn) và kiểm soát quyền truy cập giữa Client và Admin.
    @Test
    @DisplayName("Luồng SOS Client - Admin (khởi tạo, vị trí, acknowledge, safe) và phân quyền")
    void testSosLifecycleAndAdminOperations() throws Exception {
        String clientEmail = System.getProperty("pw.client.email",
                System.getenv("PW_CLIENT_EMAIL") != null && !System.getenv("PW_CLIENT_EMAIL").isBlank()
                        ? System.getenv("PW_CLIENT_EMAIL")
                        : "cudan@gmail.com");
        String clientToken = login(
                clientEmail,
                envOrDefault("pw.client.password", "PW_CLIENT_PASSWORD", "Ad123456!"),
                "client");
        String adminToken = login(
                envOrDefault("pw.admin.email", "PW_ADMIN_EMAIL", "admin@gmail.com"),
                envOrDefault("pw.admin.password", "PW_ADMIN_PASSWORD", "Ad123456!"),
                "admin");

        String startedSosId = null;
        try {
            assertEquals(403, get("/admin/sos", clientToken).statusCode(),
                    "Client không được truy cập /admin/sos");
            assertEquals(403, post("/sos", Map.of("latitude", 10.77, "longitude", 106.70), adminToken).statusCode(),
                    "Admin không được phát tín hiệu /sos");

            HttpResponse<String> adminList = get("/admin/sos?status=all&page=1&size=10", adminToken);
            assertEquals(200, adminList.statusCode());
            assertTrue(MAPPER.readTree(adminList.body()).path("data").has("content"));

            HttpResponse<String> openCount = get("/admin/sos/open-count", adminToken);
            assertEquals(200, openCount.statusCode());
            assertTrue(MAPPER.readTree(openCount.body()).path("data").has("count"));

            HttpResponse<String> startRes = post("/sos", Map.of(
                    "latitude", 10.7769,
                    "longitude", 106.7009,
                    "accuracy", 12.0,
                    "message", "Kiểm thử tích hợp SOS SMP-362"), clientToken);

            if (startRes.statusCode() == 200) {
                JsonNode startData = MAPPER.readTree(startRes.body()).path("data");
                startedSosId = startData.path("id").asText();
                assertFalse(startedSosId.isBlank(), "ID phiên SOS vừa tạo không được rỗng");

                HttpResponse<String> activeRes = get("/sos/active", clientToken);
                assertEquals(200, activeRes.statusCode());
                assertEquals(startedSosId, MAPPER.readTree(activeRes.body()).path("data").path("id").asText());

                HttpResponse<String> locRes = patch("/sos/" + startedSosId + "/location", Map.of(
                        "latitude", 10.7775,
                        "longitude", 106.7015,
                        "accuracy", 8.5), clientToken);
                assertEquals(200, locRes.statusCode());

                HttpResponse<String> ackRes = post("/admin/sos/" + startedSosId + "/acknowledge", Map.of(), adminToken);
                assertEquals(200, ackRes.statusCode());
                assertEquals("ACKNOWLEDGED",
                        MAPPER.readTree(ackRes.body()).path("data").path("status").asText().toUpperCase());

                HttpResponse<String> detailRes = get("/admin/sos/" + startedSosId, adminToken);
                assertEquals(200, detailRes.statusCode());
                assertEquals(startedSosId, MAPPER.readTree(detailRes.body()).path("data").path("id").asText());

                HttpResponse<String> safeRes = post("/sos/" + startedSosId + "/safe", Map.of(), clientToken);
                assertEquals(200, safeRes.statusCode());
                assertEquals("RESOLVED",
                        MAPPER.readTree(safeRes.body()).path("data").path("status").asText().toUpperCase());
                startedSosId = null;

                HttpResponse<String> afterSafe = get("/sos/active", clientToken);
                assertEquals(200, afterSafe.statusCode());
                assertTrue(MAPPER.readTree(afterSafe.body()).path("data").isNull(),
                        "Sau khi báo an toàn, GET /sos/active phải trả về data=null");
            } else {
                String bodyLower = startRes.body() == null ? "" : startRes.body().toLowerCase();
                boolean isCooldown = (startRes.statusCode() == 400 || startRes.statusCode() == 429)
                        && (bodyLower.contains("cooldown")
                                || bodyLower.contains("giây")
                                || bodyLower.contains("phút")
                                || bodyLower.contains("second")
                                || bodyLower.contains("minute")
                                || bodyLower.contains("chờ")
                                || bodyLower.contains("wait"));
                if (isCooldown) {
                    org.junit.jupiter.api.Assumptions.assumeTrue(false,
                            "Bỏ qua vòng đời SOS do tài khoản đang trong cooldown Redis: " + startRes.body());
                }
                fail("Mã lỗi bất ngờ khi kích hoạt SOS: " + startRes.statusCode() + " -> " + startRes.body());
            }
        } finally {
            if (startedSosId != null && !startedSosId.isBlank()) {
                post("/sos/" + startedSosId + "/safe", Map.of(), clientToken);
            }
            logout(clientToken);
            logout(adminToken);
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

    private static String login(String email, String password, String role) throws Exception {
        String payload = MAPPER.writeValueAsString(Map.of(
                "email", email,
                "password", password,
                "deviceId", "it-sos-" + role + "-" + UUID.randomUUID(),
                "deviceName", "Integration Test",
                "platform", "android",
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
        String token = data.hasNonNull("access_token") ? data.get("access_token").asText() : data.path("accessToken").asText("");
        assertFalse(token.isBlank(), "Thiếu access_token khi đăng nhập");
        return token;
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
        return HTTP.send(
                HttpRequest.newBuilder(URI.create(BASE_URL + path))
                        .header("Authorization", "Bearer " + token)
                        .GET()
                        .build(),
                HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
    }

    private static HttpResponse<String> post(String path, Object body, String token) throws Exception {
        String json = MAPPER.writeValueAsString(body);
        return HTTP.send(
                HttpRequest.newBuilder(URI.create(BASE_URL + path))
                        .header("Authorization", "Bearer " + token)
                        .header("Content-Type", "application/json")
                        .POST(HttpRequest.BodyPublishers.ofString(json, StandardCharsets.UTF_8))
                        .build(),
                HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
    }

    private static HttpResponse<String> put(String path, Object body, String token) throws Exception {
        String json = MAPPER.writeValueAsString(body);
        return HTTP.send(
                HttpRequest.newBuilder(URI.create(BASE_URL + path))
                        .header("Authorization", "Bearer " + token)
                        .header("Content-Type", "application/json")
                        .PUT(HttpRequest.BodyPublishers.ofString(json, StandardCharsets.UTF_8))
                        .build(),
                HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
    }

    private static HttpResponse<String> patch(String path, Object body, String token) throws Exception {
        String json = MAPPER.writeValueAsString(body);
        return HTTP.send(
                HttpRequest.newBuilder(URI.create(BASE_URL + path))
                        .header("Authorization", "Bearer " + token)
                        .header("Content-Type", "application/json")
                        .method("PATCH", HttpRequest.BodyPublishers.ofString(json, StandardCharsets.UTF_8))
                        .build(),
                HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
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
