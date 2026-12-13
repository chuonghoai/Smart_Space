package com.vn.smart_space.service.sos;

import java.time.Duration;
import java.util.concurrent.TimeUnit;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Service;

import com.vn.smart_space.consts.ESosResolution;

import lombok.extern.slf4j.Slf4j;

/**
 * Giới hạn chống spam SOS lưu trên Redis: cooldown sau khi kết thúc SOS.
 * Fail-open khi Redis gián đoạn để không chặn nhầm tình huống khẩn cấp thật.
 */
@Slf4j
@Service
public class SosRateLimitService {

    static final String COOLDOWN_KEY_PREFIX = "sos:cooldown:";

    private final StringRedisTemplate redisTemplate;
    private final long safeCooldownSeconds;
    private final long falseAlarmCooldownSeconds;

    public SosRateLimitService(
            StringRedisTemplate redisTemplate,
            @Value("${app.sos.anti-spam.safe-cooldown-seconds:180}") long safeCooldownSeconds,
            @Value("${app.sos.anti-spam.false-alarm-cooldown-seconds:1800}") long falseAlarmCooldownSeconds) {
        this.redisTemplate = redisTemplate;
        this.safeCooldownSeconds = safeCooldownSeconds;
        this.falseAlarmCooldownSeconds = falseAlarmCooldownSeconds;
    }

    /** Số giây còn lại trong thời gian chờ trước khi user được tạo SOS mới (0 = không bị chặn). */
    public long getRemainingCooldownSeconds(String userId) {
        try {
            Long ttl = redisTemplate.getExpire(cooldownKey(userId), TimeUnit.SECONDS);
            return ttl != null && ttl > 0 ? ttl : 0L;
        } catch (Exception e) {
            log.warn("[SOS] Redis cooldown check failed for user={}, failing open: {}", userId, e.getMessage());
            return 0L;
        }
    }

    public long getFalseAlarmCooldownSeconds() {
        return falseAlarmCooldownSeconds;
    }

    /** Đặt cooldown sau khi kết thúc SOS: báo động nhầm bị chờ lâu hơn tự báo an toàn. */
    public void recordCooldown(String userId, ESosResolution resolution) {
        long seconds = resolution == ESosResolution.FALSE_ALARM ? falseAlarmCooldownSeconds : safeCooldownSeconds;
        if (seconds <= 0) {
            return;
        }
        try {
            redisTemplate.opsForValue().set(
                    cooldownKey(userId),
                    resolution != null ? resolution.name() : "CLOSED",
                    Duration.ofSeconds(seconds));
        } catch (Exception e) {
            log.warn("[SOS] Redis cooldown write failed for user={}: {}", userId, e.getMessage());
        }
    }

    private static String cooldownKey(String userId) {
        return COOLDOWN_KEY_PREFIX + userId;
    }
}
