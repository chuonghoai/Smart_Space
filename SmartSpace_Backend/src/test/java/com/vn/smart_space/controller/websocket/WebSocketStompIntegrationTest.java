package com.vn.smart_space.controller.websocket;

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
import java.net.http.WebSocket;
import java.nio.charset.StandardCharsets;
import java.time.Duration;
import java.util.Map;
import java.util.UUID;
import java.util.concurrent.BlockingQueue;
import java.util.concurrent.CompletionStage;
import java.util.concurrent.LinkedBlockingQueue;
import java.util.concurrent.TimeUnit;

import static org.junit.jupiter.api.Assertions.*;

/**
 * Kiểm thử End-to-End WebSocket + STOMP qua cổng thật /ws:
 * xác thực JWT ở CONNECT, từ chối token lỗi, đẩy sự kiện SESSION_REVOKED và khôi phục kết nối.
 */
public class WebSocketStompIntegrationTest {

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

    // Test Case ID: SMP-366
    // Description: Kiểm tra kết nối WebSocket STOMP tới /ws từ chối frame CONNECT thiếu/sai JWT và chấp nhận kết nối với JWT hợp lệ kèm heartbeat.
    @Test
    @DisplayName("STOMP CONNECT từ chối thiếu/sai JWT và chấp nhận kết nối với JWT hợp lệ")
    void testStompConnectAuthenticationGuard() throws Exception {
        // 1. Không có header Authorization
        try (StompTestClient missingAuthClient = StompTestClient.open(wsUrl())) {
            missingAuthClient.sendConnect(null);
            String frame = missingAuthClient.awaitNonHeartbeatFrame(3000);
            assertTrue(frame == null || frame.startsWith("ERROR") || !frame.startsWith("CONNECTED"),
                    "STOMP CONNECT thiếu token không được phép trả về CONNECTED, nhận: " + frame);
        }

        // 2. JWT không hợp lệ
        try (StompTestClient invalidAuthClient = StompTestClient.open(wsUrl())) {
            invalidAuthClient.sendConnect("invalid.jwt.token");
            String frame = invalidAuthClient.awaitNonHeartbeatFrame(3000);
            assertTrue(frame == null || frame.startsWith("ERROR") || !frame.startsWith("CONNECTED"),
                    "STOMP CONNECT với JWT giả không được phép trả về CONNECTED, nhận: " + frame);
        }

        // 3. JWT hợp lệ
        String token = login(
                envOrDefault("pw.client.email", "PW_CLIENT_EMAIL", "user@gmail.com"),
                envOrDefault("pw.client.password", "PW_CLIENT_PASSWORD", "Ad123456!"),
                "client",
                "it-ws-auth-" + UUID.randomUUID());
        try (StompTestClient validClient = StompTestClient.open(wsUrl())) {
            validClient.sendConnect(token);
            String connected = validClient.awaitNonHeartbeatFrame(5000);
            assertNotNull(connected, "Không nhận được frame CONNECTED trong thời gian chờ");
            assertTrue(connected.startsWith("CONNECTED"), "Kỳ vọng CONNECTED frame, nhận: " + connected);
            assertTrue(connected.contains("heart-beat:"), "CONNECTED frame phải khai báo heart-beat");
        } finally {
            logout(token);
        }
    }

    // Test Case ID: SMP-367
    // Description: Kiểm tra phân phối sự kiện thời gian thực SESSION_REVOKED qua kênh STOMP /user/queue/session, đo độ trễ truyền tin và xác minh reconnect sau khi ngắt kết nối.
    @Test
    @DisplayName("Đẩy sự kiện SESSION_REVOKED qua STOMP /user/queue/session và khôi phục kết nối (reconnect)")
    void testStompSessionRevocationRealtimeDeliveryAndReconnect() throws Exception {
        String email = envOrDefault("pw.client.email", "PW_CLIENT_EMAIL", "user@gmail.com");
        String password = envOrDefault("pw.client.password", "PW_CLIENT_PASSWORD", "Ad123456!");
        String devPrimary = "it-ws-primary-" + UUID.randomUUID();
        String devTarget = "it-ws-target-" + UUID.randomUUID();

        String tokenPrimary = login(email, password, "client", devPrimary);
        String tokenTarget = login(email, password, "client", devTarget);

        try (StompTestClient targetWs = StompTestClient.open(wsUrl())) {
            targetWs.sendConnect(tokenTarget);
            String connected = targetWs.awaitNonHeartbeatFrame(5000);
            assertNotNull(connected);
            assertTrue(connected.startsWith("CONNECTED"), "Target WS kết nối thất bại: " + connected);

            targetWs.sendSubscribe("sub-session", "/user/queue/session");
            // Đợi ngắn để broker hoàn tất đăng ký subscription trước khi kích hoạt sự kiện
            Thread.sleep(250);

            long startedNs = System.nanoTime();
            HttpResponse<String> revokeRes = HTTP.send(
                    HttpRequest.newBuilder(URI.create(BASE_URL + "/auth/sessions/" + devTarget))
                            .header("Authorization", "Bearer " + tokenPrimary)
                            .DELETE()
                            .build(),
                    HttpResponse.BodyHandlers.ofString(StandardCharsets.UTF_8));
            assertEquals(200, revokeRes.statusCode(), "Thu hồi phiên thất bại: " + revokeRes.body());

            String msgFrame = targetWs.awaitMessageContaining("SESSION_REVOKED", 5000);
            long deliveryMs = TimeUnit.NANOSECONDS.toMillis(System.nanoTime() - startedNs);

            assertNotNull(msgFrame, "Không nhận được frame MESSAGE chứa SESSION_REVOKED qua WebSocket");
            assertTrue(msgFrame.contains(devTarget),
                    "Payload SESSION_REVOKED phải chứa deviceId bị thu hồi (" + devTarget + "): " + msgFrame);
            assertTrue(deliveryMs < 5000, "Độ trễ đẩy sự kiện WS vượt 5000ms: " + deliveryMs + "ms");
            System.out.println("[WS-BENCH] SESSION_REVOKED delivery latency: " + deliveryMs + " ms");
        } finally {
            logout(tokenTarget);
        }

        // Kiểm tra khả năng đóng và reconnect lại với tokenPrimary
        try (StompTestClient firstConn = StompTestClient.open(wsUrl())) {
            firstConn.sendConnect(tokenPrimary);
            String firstConnected = firstConn.awaitNonHeartbeatFrame(5000);
            assertNotNull(firstConnected);
            assertTrue(firstConnected.startsWith("CONNECTED"));
        }

        try (StompTestClient reconnectedConn = StompTestClient.open(wsUrl())) {
            reconnectedConn.sendConnect(tokenPrimary);
            String secondConnected = reconnectedConn.awaitNonHeartbeatFrame(5000);
            assertNotNull(secondConnected, "Reconnect WebSocket STOMP thất bại");
            assertTrue(secondConnected.startsWith("CONNECTED"));
        } finally {
            logout(tokenPrimary);
        }
    }

    private static String wsUrl() {
        URI uri = URI.create(BASE_URL);
        String scheme = "https".equalsIgnoreCase(uri.getScheme()) ? "wss" : "ws";
        int port = uri.getPort();
        String portPart = port > 0 ? ":" + port : "";
        return scheme + "://" + uri.getHost() + portPart + "/ws";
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
                "deviceName", "WS Integration Test",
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

    private static final class StompTestClient implements AutoCloseable {
        private final WebSocket webSocket;
        private final BlockingQueue<String> frames;
        private volatile boolean closed = false;

        private StompTestClient(WebSocket webSocket, BlockingQueue<String> frames) {
            this.webSocket = webSocket;
            this.frames = frames;
        }

        static StompTestClient open(String url) throws Exception {
            StompTestClient[] holder = new StompTestClient[1];
            BlockingQueue<String> queue = new LinkedBlockingQueue<>();
            StringBuilder buf = new StringBuilder();

            WebSocket ws = HTTP.newWebSocketBuilder()
                    .connectTimeout(Duration.ofSeconds(5))
                    .buildAsync(URI.create(url), new WebSocket.Listener() {
                        @Override
                        public CompletionStage<?> onText(WebSocket webSocket, CharSequence data, boolean last) {
                            synchronized (buf) {
                                buf.append(data);
                                if (last) {
                                    String raw = buf.toString();
                                    buf.setLength(0);
                                    for (String part : raw.split("\u0000")) {
                                        String trimmed = part.trim();
                                        if (!trimmed.isEmpty()) {
                                            queue.offer(trimmed);
                                        }
                                    }
                                }
                            }
                            webSocket.request(1);
                            return null;
                        }

                        @Override
                        public CompletionStage<?> onClose(WebSocket webSocket, int statusCode, String reason) {
                            if (holder[0] != null) holder[0].closed = true;
                            queue.offer("__WS_CLOSED__");
                            return null;
                        }

                        @Override
                        public void onError(WebSocket webSocket, Throwable error) {
                            if (holder[0] != null) holder[0].closed = true;
                            queue.offer("__WS_ERROR__:" + error.getMessage());
                        }
                    })
                    .get(5, TimeUnit.SECONDS);

            StompTestClient client = new StompTestClient(ws, queue);
            holder[0] = client;
            return client;
        }

        void sendConnect(String bearerToken) {
            StringBuilder sb = new StringBuilder("CONNECT\naccept-version:1.2\nheart-beat:10000,10000\n");
            if (bearerToken != null) {
                sb.append("Authorization:Bearer ").append(bearerToken).append('\n');
            }
            sb.append('\n').append('\u0000');
            webSocket.sendText(sb.toString(), true).join();
        }

        void sendSubscribe(String id, String destination) {
            String frame = "SUBSCRIBE\nid:" + id + "\ndestination:" + destination + "\n\n\u0000";
            webSocket.sendText(frame, true).join();
        }

        String awaitNonHeartbeatFrame(long timeoutMs) throws InterruptedException {
            long deadline = System.currentTimeMillis() + timeoutMs;
            while (System.currentTimeMillis() < deadline) {
                long remaining = Math.max(1, deadline - System.currentTimeMillis());
                String frame = frames.poll(remaining, TimeUnit.MILLISECONDS);
                if (frame == null) return null;
                if (frame.startsWith("__WS_CLOSED__") || frame.startsWith("__WS_ERROR__")) return null;
                return frame;
            }
            return null;
        }

        String awaitMessageContaining(String needle, long timeoutMs) throws InterruptedException {
            long deadline = System.currentTimeMillis() + timeoutMs;
            while (System.currentTimeMillis() < deadline) {
                long remaining = Math.max(1, deadline - System.currentTimeMillis());
                String frame = frames.poll(remaining, TimeUnit.MILLISECONDS);
                if (frame == null) return null;
                if (frame.contains(needle)) return frame;
                if (frame.startsWith("__WS_CLOSED__") || frame.startsWith("__WS_ERROR__")) return null;
            }
            return null;
        }

        @Override
        public void close() {
            if (!closed) {
                try {
                    webSocket.sendText("DISCONNECT\n\n\u0000", true).join();
                    webSocket.sendClose(WebSocket.NORMAL_CLOSURE, "done").join();
                } catch (Exception ignored) {
                }
                closed = true;
            }
        }
    }
}
