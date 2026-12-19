package com.vn.smart_space.configuration.websocket;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

import java.time.Instant;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.messaging.Message;
import org.springframework.messaging.MessageChannel;
import org.springframework.messaging.MessagingException;
import org.springframework.messaging.simp.stomp.StompCommand;
import org.springframework.messaging.simp.stomp.StompHeaderAccessor;
import org.springframework.messaging.support.MessageBuilder;
import org.springframework.security.authentication.TestingAuthenticationToken;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtDecoder;
import org.springframework.security.oauth2.jwt.JwtException;
import org.springframework.security.oauth2.server.resource.authentication.JwtAuthenticationConverter;

@ExtendWith(MockitoExtension.class)
class JwtChannelInterceptorTest {

    @Mock
    private JwtDecoder jwtDecoder;
    @Mock
    private JwtAuthenticationConverter jwtAuthenticationConverter;
    @Mock
    private MessageChannel messageChannel;

    private WebSocketSessionRegistry wsSessionRegistry;
    private JwtChannelInterceptor interceptor;

    @BeforeEach
    void setUp() {
        wsSessionRegistry = new WebSocketSessionRegistry();
        interceptor = new JwtChannelInterceptor(jwtDecoder, jwtAuthenticationConverter, wsSessionRegistry);
    }

    private Message<byte[]> stompMessage(StompCommand command, String sessionId, String authHeader, String destination) {
        StompHeaderAccessor accessor = StompHeaderAccessor.create(command);
        accessor.setSessionId(sessionId);
        accessor.setSessionAttributes(new HashMap<>());
        accessor.setLeaveMutable(true);
        if (authHeader != null) {
            accessor.addNativeHeader("Authorization", authHeader);
        }
        if (destination != null) {
            accessor.setDestination(destination);
        }
        return MessageBuilder.createMessage(new byte[0], accessor.getMessageHeaders());
    }

    // Test Case ID: SMP-662
    // Description: Khung STOMP CONNECT thiếu header Authorization bị từ chối (I-SMP-003).
    @Test
    void connectWithoutAuthorizationHeaderThrows() {
        Message<byte[]> msg = stompMessage(StompCommand.CONNECT, "sess-1", null, null);

        MessagingException ex = assertThrows(MessagingException.class, () -> interceptor.preSend(msg, messageChannel));
        assertEquals("auth.token.missing_or_invalid", ex.getMessage());
    }

    // Test Case ID: SMP-663
    // Description: Khung STOMP CONNECT không có tiền tố Bearer bị từ chối (I-SMP-003).
    @Test
    void connectWithoutBearerPrefixThrows() {
        Message<byte[]> msg = stompMessage(StompCommand.CONNECT, "sess-1", "Basic abc", null);

        MessagingException ex = assertThrows(MessagingException.class, () -> interceptor.preSend(msg, messageChannel));
        assertEquals("auth.token.missing_or_invalid", ex.getMessage());
    }

    // Test Case ID: SMP-664
    // Description: Khung STOMP CONNECT với JWT không hợp lệ bị từ chối và không đăng ký phiên (I-SMP-003).
    @Test
    void connectWithInvalidJwtThrowsAndDoesNotRegisterSession() {
        when(jwtDecoder.decode("bad-token")).thenThrow(new JwtException("expired"));
        Message<byte[]> msg = stompMessage(StompCommand.CONNECT, "sess-bad", "Bearer bad-token", null);

        MessagingException ex = assertThrows(MessagingException.class, () -> interceptor.preSend(msg, messageChannel));
        assertEquals("auth.token.invalid", ex.getMessage());
    }

    // Test Case ID: SMP-665
    // Description: Khung STOMP CONNECT với JWT hợp lệ gắn principal userId và đăng ký phiên (I-SMP-003).
    @Test
    void connectWithValidJwtWrapsUserIdPrincipalAndRegistersSession() {
        Instant exp = Instant.now().plusSeconds(600);
        Jwt jwt = new Jwt(
                "good-token",
                Instant.now(),
                exp,
                Map.of("alg", "HS512"),
                Map.of("sub", "user@test.local", "userId", "u-123", "deviceId", "dev-1"));
        TestingAuthenticationToken delegateAuth = new TestingAuthenticationToken("user@test.local", null, List.of());

        when(jwtDecoder.decode("good-token")).thenReturn(jwt);
        when(jwtAuthenticationConverter.convert(jwt)).thenReturn(delegateAuth);

        Message<byte[]> msg = stompMessage(StompCommand.CONNECT, "sess-ok", "Bearer good-token", null);
        Message<?> result = interceptor.preSend(msg, messageChannel);

        StompHeaderAccessor outAccessor = StompHeaderAccessor.wrap(result);
        assertInstanceOf(UserIdAuthenticationToken.class, outAccessor.getUser());
        assertEquals("u-123", outAccessor.getUser().getName());
        assertEquals("u-123", outAccessor.getSessionAttributes().get("userId"));
        assertEquals("dev-1", outAccessor.getSessionAttributes().get("deviceId"));
        assertTrue(wsSessionRegistry.hasValidConnection("u-123"));
        assertFalse(wsSessionRegistry.hasValidCallConnection("u-123"));
    }

    // Test Case ID: SMP-666
    // Description: Đăng ký hàng đợi /user/queue/call đánh dấu phiên có khả năng nhận cuộc gọi (I-SMP-003).
    @Test
    void subscribeCallQueueMarksSessionAsCallCapable() {
        wsSessionRegistry.registerSession("sess-call", "u-call", "dev-1", Instant.now().plusSeconds(600));

        Message<byte[]> newsSub = stompMessage(StompCommand.SUBSCRIBE, "sess-call", null, "/topic/news");
        interceptor.preSend(newsSub, messageChannel);
        assertFalse(wsSessionRegistry.hasValidCallConnection("u-call"));

        Message<byte[]> callSub = stompMessage(StompCommand.SUBSCRIBE, "sess-call", null, "/user/queue/call");
        interceptor.preSend(callSub, messageChannel);
        assertTrue(wsSessionRegistry.hasValidCallConnection("u-call"));
    }
}
