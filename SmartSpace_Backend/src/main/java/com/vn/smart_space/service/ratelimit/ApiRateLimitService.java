package com.vn.smart_space.service.ratelimit;

import java.util.Collections;
import java.util.List;
import java.util.concurrent.ConcurrentHashMap;
import java.util.concurrent.atomic.AtomicInteger;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.script.DefaultRedisScript;
import org.springframework.stereotype.Service;

import lombok.extern.slf4j.Slf4j;

/**
 * Redis-backed atomic fixed-window rate limiter with local in-memory fallback
 * so brute-force and spam limits remain enforced even if Redis is temporarily unreachable.
 */
@Slf4j
@Service
public class ApiRateLimitService {

    private static final String KEY_PREFIX = "rate_limit:";
    private static final int MAX_LOCAL_KEYS = 10_000;

    @SuppressWarnings("rawtypes")
    private static final DefaultRedisScript<List> INCREMENT_WINDOW_SCRIPT;

    static {
        INCREMENT_WINDOW_SCRIPT = new DefaultRedisScript<>();
        INCREMENT_WINDOW_SCRIPT.setScriptText(
                "local current = redis.call('INCR', KEYS[1]) " +
                "if current == 1 then " +
                "  redis.call('EXPIRE', KEYS[1], tonumber(ARGV[1])) " +
                "end " +
                "local ttl = redis.call('TTL', KEYS[1]) " +
                "if ttl < 0 then ttl = tonumber(ARGV[1]) end " +
                "return {current, ttl}");
        INCREMENT_WINDOW_SCRIPT.setResultType(List.class);
    }

    public record RateLimitResult(boolean allowed, int remaining, long retryAfterSeconds) {}

    private static final class LocalWindow {
        volatile long windowStartMillis;
        final AtomicInteger count = new AtomicInteger(0);

        LocalWindow(long windowStartMillis) {
            this.windowStartMillis = windowStartMillis;
        }
    }

    private final StringRedisTemplate redisTemplate;
    private final boolean enabled;
    private final ConcurrentHashMap<String, LocalWindow> localFallback = new ConcurrentHashMap<>();

    public ApiRateLimitService(
            StringRedisTemplate redisTemplate,
            @Value("${app.rate-limit.enabled:true}") boolean enabled) {
        this.redisTemplate = redisTemplate;
        this.enabled = enabled;
    }

    public boolean isEnabled() {
        return enabled;
    }

    public RateLimitResult consume(String bucket, String subject, int maxRequests, long windowSeconds) {
        if (!enabled || maxRequests <= 0 || windowSeconds <= 0) {
            return new RateLimitResult(true, Math.max(0, maxRequests), 0L);
        }

        String redisKey = KEY_PREFIX + bucket + ":" + subject;
        try {
            @SuppressWarnings("unchecked")
            List<Object> result = redisTemplate.execute(
                    INCREMENT_WINDOW_SCRIPT,
                    Collections.singletonList(redisKey),
                    String.valueOf(windowSeconds));
            if (result != null && result.size() >= 2) {
                long count = toLong(result.get(0), 1L);
                long ttl = Math.max(1L, toLong(result.get(1), windowSeconds));
                boolean allowed = count <= maxRequests;
                int remaining = (int) Math.max(0L, maxRequests - count);
                return new RateLimitResult(allowed, remaining, allowed ? 0L : ttl);
            }
        } catch (Exception e) {
            log.warn("[RateLimit] Redis rate limit failed for key={}, using local fallback: {}", redisKey, e.getMessage());
        }

        return consumeLocal(redisKey, maxRequests, windowSeconds);
    }

    private RateLimitResult consumeLocal(String key, int maxRequests, long windowSeconds) {
        long now = System.currentTimeMillis();
        long windowMillis = windowSeconds * 1000L;

        if (localFallback.size() > MAX_LOCAL_KEYS) {
            localFallback.entrySet().removeIf(entry -> now - entry.getValue().windowStartMillis >= windowMillis);
        }

        LocalWindow window = localFallback.computeIfAbsent(key, k -> new LocalWindow(now));
        synchronized (window) {
            if (now - window.windowStartMillis >= windowMillis) {
                window.windowStartMillis = now;
                window.count.set(0);
            }
            int current = window.count.incrementAndGet();
            boolean allowed = current <= maxRequests;
            int remaining = Math.max(0, maxRequests - current);
            long elapsedMillis = Math.max(0L, now - window.windowStartMillis);
            long retryAfter = Math.max(1L, (windowMillis - elapsedMillis + 999L) / 1000L);
            return new RateLimitResult(allowed, remaining, allowed ? 0L : retryAfter);
        }
    }

    private static long toLong(Object val, long fallback) {
        if (val instanceof Number n) {
            return n.longValue();
        }
        if (val != null) {
            try {
                return Long.parseLong(val.toString());
            } catch (NumberFormatException ignored) {
            }
        }
        return fallback;
    }
}
