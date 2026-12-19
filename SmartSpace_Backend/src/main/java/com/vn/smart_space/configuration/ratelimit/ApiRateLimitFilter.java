package com.vn.smart_space.configuration.ratelimit;

import java.io.IOException;
import java.nio.charset.StandardCharsets;
import java.util.Locale;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.context.MessageSource;
import org.springframework.http.HttpStatus;
import org.springframework.http.MediaType;
import org.springframework.stereotype.Component;
import org.springframework.web.filter.OncePerRequestFilter;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.vn.smart_space.dto.ApiResponse;
import com.vn.smart_space.service.ratelimit.ApiRateLimitService;

import jakarta.servlet.FilterChain;
import jakarta.servlet.ServletException;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.servlet.http.HttpServletResponse;

/**
 * Enforces IP-scoped rate limits on authentication, OTP email relay, and
 * resource-intensive write endpoints before hitting controllers.
 */
@Component
public class ApiRateLimitFilter extends OncePerRequestFilter {

    private final ApiRateLimitService rateLimitService;
    private final MessageSource messageSource;
    private final ObjectMapper objectMapper;

    private final int loginMaxRequests;
    private final long loginWindowSeconds;
    private final int otpSendMaxRequests;
    private final long otpSendWindowSeconds;
    private final int otpVerifyMaxRequests;
    private final long otpVerifyWindowSeconds;
    private final int writeApiMaxRequests;
    private final long writeApiWindowSeconds;

    public ApiRateLimitFilter(
            ApiRateLimitService rateLimitService,
            MessageSource messageSource,
            ObjectMapper objectMapper,
            @Value("${app.rate-limit.login.max-requests:30}") int loginMaxRequests,
            @Value("${app.rate-limit.login.window-seconds:60}") long loginWindowSeconds,
            @Value("${app.rate-limit.otp-send.max-requests:10}") int otpSendMaxRequests,
            @Value("${app.rate-limit.otp-send.window-seconds:60}") long otpSendWindowSeconds,
            @Value("${app.rate-limit.otp-verify.max-requests:15}") int otpVerifyMaxRequests,
            @Value("${app.rate-limit.otp-verify.window-seconds:60}") long otpVerifyWindowSeconds,
            @Value("${app.rate-limit.write-api.max-requests:60}") int writeApiMaxRequests,
            @Value("${app.rate-limit.write-api.window-seconds:60}") long writeApiWindowSeconds) {
        this.rateLimitService = rateLimitService;
        this.messageSource = messageSource;
        this.objectMapper = objectMapper;
        this.loginMaxRequests = loginMaxRequests;
        this.loginWindowSeconds = loginWindowSeconds;
        this.otpSendMaxRequests = otpSendMaxRequests;
        this.otpSendWindowSeconds = otpSendWindowSeconds;
        this.otpVerifyMaxRequests = otpVerifyMaxRequests;
        this.otpVerifyWindowSeconds = otpVerifyWindowSeconds;
        this.writeApiMaxRequests = writeApiMaxRequests;
        this.writeApiWindowSeconds = writeApiWindowSeconds;
    }

    private record Policy(String bucket, int maxRequests, long windowSeconds) {}

    @Override
    protected void doFilterInternal(
            HttpServletRequest request,
            HttpServletResponse response,
            FilterChain filterChain) throws ServletException, IOException {

        if (!rateLimitService.isEnabled()) {
            filterChain.doFilter(request, response);
            return;
        }

        Policy policy = resolvePolicy(request.getMethod(), request.getServletPath());
        if (policy == null) {
            filterChain.doFilter(request, response);
            return;
        }

        String clientIp = resolveClientIp(request);
        ApiRateLimitService.RateLimitResult result = rateLimitService.consume(
                policy.bucket(), clientIp, policy.maxRequests(), policy.windowSeconds());

        response.setHeader("X-RateLimit-Limit", String.valueOf(policy.maxRequests()));
        response.setHeader("X-RateLimit-Remaining", String.valueOf(result.remaining()));

        if (!result.allowed()) {
            response.setStatus(HttpStatus.TOO_MANY_REQUESTS.value());
            response.setHeader("Retry-After", String.valueOf(result.retryAfterSeconds()));
            response.setCharacterEncoding(StandardCharsets.UTF_8.name());
            response.setContentType(MediaType.APPLICATION_JSON_VALUE);

            Locale locale = resolveLocale(request);
            String defaultMessage = "en".equals(locale.getLanguage())
                    ? "Too many requests. Please try again later!"
                    : "Quá nhiều yêu cầu, vui lòng thử lại sau!";
            String localizedMessage = messageSource.getMessage(
                    "rate_limit.too_many_requests",
                    null,
                    defaultMessage,
                    locale);

            ApiResponse body = ApiResponse.builder()
                    .success(false)
                    .message(localizedMessage)
                    .build();
            response.getWriter().write(objectMapper.writeValueAsString(body));
            return;
        }

        filterChain.doFilter(request, response);
    }

    static Locale resolveLocale(HttpServletRequest request) {
        String acceptLanguage = request != null ? request.getHeader("Accept-Language") : null;
        if (acceptLanguage != null && !acceptLanguage.isBlank()) {
            String primary = acceptLanguage.split(",")[0].trim().toLowerCase(Locale.ROOT);
            if (primary.startsWith("en")) {
                return Locale.forLanguageTag("en");
            }
            if (primary.startsWith("vi")) {
                return Locale.forLanguageTag("vi");
            }
        }
        return Locale.forLanguageTag("vi");
    }

    private Policy resolvePolicy(String method, String path) {
        if (method == null || path == null) {
            return null;
        }
        if ("POST".equalsIgnoreCase(method)) {
            if ("/auth/login".equals(path) || "/auth/login/google".equals(path)) {
                return new Policy("auth_login", loginMaxRequests, loginWindowSeconds);
            }
            if ("/auth/send-otp-register".equals(path) || "/auth/send-otp-forgot-password".equals(path)) {
                return new Policy("auth_otp_send", otpSendMaxRequests, otpSendWindowSeconds);
            }
            if ("/auth/verify-otp-register".equals(path) || "/auth/reset-password".equals(path)) {
                return new Policy("auth_otp_verify", otpVerifyMaxRequests, otpVerifyWindowSeconds);
            }
            if ("/reports".equals(path) || "/chat-messages".equals(path) || "/calls".equals(path)) {
                return new Policy("write_" + path.substring(1), writeApiMaxRequests, writeApiWindowSeconds);
            }
        }
        if ("GET".equalsIgnoreCase(method) && "/media/signature".equals(path)) {
            return new Policy("media_signature", writeApiMaxRequests, writeApiWindowSeconds);
        }
        return null;
    }

    static String resolveClientIp(HttpServletRequest request) {
        String remote = request.getRemoteAddr();
        if (isTrustedProxy(remote)) {
            String forwarded = request.getHeader("X-Forwarded-For");
            if (forwarded != null && !forwarded.isBlank()) {
                // Use the rightmost entry appended by our trusted reverse proxy (Caddy), preventing client spoofing
                String[] parts = forwarded.split(",");
                for (int i = parts.length - 1; i >= 0; i--) {
                    String candidate = parts[i].trim();
                    if (!candidate.isEmpty() && !isTrustedProxy(candidate)) {
                        return candidate;
                    }
                }
                String first = parts[0].trim();
                if (!first.isEmpty()) {
                    return first;
                }
            }
            String realIp = request.getHeader("X-Real-IP");
            if (realIp != null && !realIp.isBlank()) {
                return realIp.trim();
            }
        }
        return (remote != null && !remote.isBlank()) ? remote : "unknown";
    }

    private static boolean isTrustedProxy(String ip) {
        if (ip == null || ip.isBlank()) {
            return false;
        }
        if ("127.0.0.1".equals(ip) || "::1".equals(ip) || "0:0:0:0:0:0:0:1".equals(ip)) {
            return true;
        }
        if (ip.startsWith("10.") || ip.startsWith("192.168.")) {
            return true;
        }
        if (ip.startsWith("172.")) {
            String[] octets = ip.split("\\.");
            if (octets.length == 4) {
                try {
                    int second = Integer.parseInt(octets[1]);
                    return second >= 16 && second <= 31;
                } catch (NumberFormatException ignored) {
                    return false;
                }
            }
        }
        return false;
    }
}
