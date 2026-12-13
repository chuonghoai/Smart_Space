package com.vn.smart_space.controller.report;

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
 * Kiểm thử tích hợp Live HTTP cho Trung tâm Điều phối Tự động (/admin/auto-assign/*).
 */
public class AdminAutoAssignIntegrationTest {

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

    // Test Case ID: SMP-363
    // Description: Kiểm tra các endpoint Auto-Assign (config, simulate, analytics, logs) cho Admin và xác minh Client/Staff bị chặn 403.
    @Test
    @DisplayName("Kiểm tra API Auto-Assign cho Admin và chặn quyền 403 đối với Client/Staff")
    void testAutoAssignEndpointsAndRbac() throws Exception {
        String adminToken = login(
                envOrDefault("pw.admin.email", "PW_ADMIN_EMAIL", "admin@gmail.com"),
                envOrDefault("pw.admin.password", "PW_ADMIN_PASSWORD", "Ad123456!"),
                "admin");
        String clientToken = login(
                envOrDefault("pw.client.email", "PW_CLIENT_EMAIL", "user@gmail.com"),
                envOrDefault("pw.client.password", "PW_CLIENT_PASSWORD", "Ad123456!"),
                "client");
        String staffToken = login(
                envOrDefault("pw.staff.email", "PW_STAFF_EMAIL", "staff1@gmail.com"),
                envOrDefault("pw.staff.password", "PW_STAFF_PASSWORD", "Ad123456!"),
                "staff");

        try {
            HttpResponse<String> cfgRes = get("/admin/auto-assign/config", adminToken);
            assertEquals(200, cfgRes.statusCode(), "GET /admin/auto-assign/config thất bại: " + cfgRes.body());
            assertTrue(MAPPER.readTree(cfgRes.body()).path("data").has("mode"),
                    "Phản hồi config phải có trường mode");

            HttpResponse<String> simRes = post("/admin/auto-assign/simulate", Map.of(
                    "latitude", 10.7769,
                    "longitude", 106.7009,
                    "limit", 5), adminToken);
            assertEquals(200, simRes.statusCode(), "POST /admin/auto-assign/simulate thất bại: " + simRes.body());
            assertTrue(MAPPER.readTree(simRes.body()).path("success").asBoolean());

            HttpResponse<String> analyticsRes = get("/admin/auto-assign/analytics", adminToken);
            assertEquals(200, analyticsRes.statusCode());
            assertTrue(MAPPER.readTree(analyticsRes.body()).path("success").asBoolean());

            HttpResponse<String> logsRes = get("/admin/auto-assign/logs?page=1&size=10", adminToken);
            assertEquals(200, logsRes.statusCode());
            assertTrue(MAPPER.readTree(logsRes.body()).path("data").has("content"));

            assertEquals(403, get("/admin/auto-assign/config", clientToken).statusCode());
            assertEquals(403, get("/admin/auto-assign/config", staffToken).statusCode());
            assertEquals(403, post("/admin/auto-assign/simulate", Map.of(
                    "latitude", 10.7769,
                    "longitude", 106.7009), clientToken).statusCode());
            assertEquals(403, post("/admin/auto-assign/simulate", Map.of(
                    "latitude", 10.7769,
                    "longitude", 106.7009), staffToken).statusCode());
        } finally {
            logout(adminToken);
            logout(clientToken);
            logout(staffToken);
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
                "deviceId", "it-autoassign-" + role + "-" + UUID.randomUUID(),
                "deviceName", "Integration Test",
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
}
