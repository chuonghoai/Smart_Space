package com.vn.smart_space.service.chat;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

import java.time.Duration;
import java.util.Set;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;

@ExtendWith(MockitoExtension.class)
class ChatPresenceServiceTest {

    @Mock
    private StringRedisTemplate redisTemplate;
    @Mock
    private ValueOperations<String, String> valueOperations;

    private ChatPresenceService service;

    @BeforeEach
    void setUp() {
        service = new ChatPresenceService(redisTemplate);
    }

    // Test Case ID: SMP-667
    // Description: Vào, heartbeat và rời hội thoại dùng đúng khóa presence và TTL 60 giây (I-SMP-003).
    @Test
    void enterHeartbeatAndLeaveUseExpectedPresenceKeyAndTtl() {
        when(redisTemplate.opsForValue()).thenReturn(valueOperations);

        service.enterConversation("u-1", "c-1");
        verify(valueOperations).set("chat:presence:u-1:c-1", "1", Duration.ofSeconds(60));

        service.heartbeat("u-1", "c-1");
        verify(redisTemplate).expire("chat:presence:u-1:c-1", Duration.ofSeconds(60));

        service.leaveConversation("u-1", "c-1");
        verify(redisTemplate).delete("chat:presence:u-1:c-1");
    }

    // Test Case ID: SMP-668
    // Description: Kiểm tra đang xem hội thoại xử lý đúng true, false và lỗi Redis (I-SMP-003).
    @Test
    void isUserViewingConversationHandlesTrueFalseAndRedisException() {
        when(redisTemplate.hasKey("chat:presence:u-1:c-1")).thenReturn(Boolean.TRUE);
        assertTrue(service.isUserViewingConversation("u-1", "c-1"));

        when(redisTemplate.hasKey("chat:presence:u-1:c-2")).thenReturn(Boolean.FALSE);
        assertFalse(service.isUserViewingConversation("u-1", "c-2"));

        when(redisTemplate.hasKey("chat:presence:u-1:c-3")).thenThrow(new RuntimeException("redis down"));
        assertFalse(service.isUserViewingConversation("u-1", "c-3"));
    }

    // Test Case ID: SMP-669
    // Description: Xóa presence của người dùng xóa mọi khóa và bỏ qua lỗi Redis (I-SMP-003).
    @Test
    void clearUserPresenceDeletesAllUserKeysAndSwallowsRedisErrors() {
        Set<String> keys = Set.of("chat:presence:u-1:c-1", "chat:presence:u-1:list");
        when(redisTemplate.keys("chat:presence:u-1:*")).thenReturn(keys);

        service.clearUserPresence("u-1");
        verify(redisTemplate).delete(keys);

        when(redisTemplate.keys("chat:presence:u-2:*")).thenThrow(new RuntimeException("redis down"));
        assertDoesNotThrow(() -> service.clearUserPresence("u-2"));
    }
}
