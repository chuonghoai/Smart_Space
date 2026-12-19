package com.vn.smart_space.service.sos;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.time.Duration;
import java.util.concurrent.TimeUnit;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;

import com.vn.smart_space.consts.ESosResolution;

@ExtendWith(MockitoExtension.class)
class SosRateLimitServiceTest {

    @Mock
    StringRedisTemplate redisTemplate;
    @Mock
    ValueOperations<String, String> valueOps;

    SosRateLimitService service;

    @BeforeEach
    void setUp() {
        service = new SosRateLimitService(redisTemplate, 180, 1800);
    }

    // Test Case ID: SMP-508
    // Description: Trả số giây chờ còn lại khi khóa cooldown còn hiệu lực; kỳ vọng: Trả đúng số giây còn lại.
    @Test
    void returnsRemainingCooldownSecondsWhenKeyActive() {
        when(redisTemplate.getExpire("sos:cooldown:u1", TimeUnit.SECONDS)).thenReturn(125L);
        assertEquals(125L, service.getRemainingCooldownSeconds("u1"));
    }

    // Test Case ID: SMP-509
    // Description: Redis lỗi khi kiểm tra cooldown thì vẫn cho gửi SOS; kỳ vọng: Không chặn SOS.
    @Test
    void failsOpenWhenRedisThrowsOnCooldownCheck() {
        when(redisTemplate.getExpire("sos:cooldown:u1", TimeUnit.SECONDS))
                .thenThrow(new RuntimeException("redis down"));
        assertEquals(0L, service.getRemainingCooldownSeconds("u1"));
    }

    // Test Case ID: SMP-510
    // Description: Báo động giả có thời gian chờ dài hơn tự báo an toàn; kỳ vọng: Báo động giả 1800 giây, tự báo an toàn 180 giây.
    @Test
    void recordsLongerCooldownForFalseAlarmThanSafeByUser() {
        when(redisTemplate.opsForValue()).thenReturn(valueOps);

        service.recordCooldown("u1", ESosResolution.SAFE_BY_USER);
        service.recordCooldown("u2", ESosResolution.FALSE_ALARM);

        verify(valueOps).set("sos:cooldown:u1", "SAFE_BY_USER", Duration.ofSeconds(180));
        verify(valueOps).set("sos:cooldown:u2", "FALSE_ALARM", Duration.ofSeconds(1800));
    }
}
