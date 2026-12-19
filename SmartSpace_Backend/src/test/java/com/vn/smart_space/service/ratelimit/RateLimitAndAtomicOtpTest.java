package com.vn.smart_space.service.ratelimit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.Optional;
import java.util.concurrent.Callable;
import java.util.concurrent.CountDownLatch;
import java.util.concurrent.ExecutorService;
import java.util.concurrent.Executors;
import java.util.concurrent.Future;
import java.util.concurrent.atomic.AtomicBoolean;
import java.util.concurrent.atomic.AtomicInteger;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.Test;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.MessageSource;
import org.springframework.context.support.ResourceBundleMessageSource;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;
import org.springframework.data.redis.core.script.RedisScript;
import org.springframework.http.HttpStatus;
import org.springframework.mock.web.MockFilterChain;
import org.springframework.mock.web.MockHttpServletRequest;
import org.springframework.mock.web.MockHttpServletResponse;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.vn.smart_space.configuration.ratelimit.ApiRateLimitFilter;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.dto.TokenPayload;
import com.vn.smart_space.dto.request.auth.LoginRequest;
import com.vn.smart_space.dto.request.auth.RegisterRequest;
import com.vn.smart_space.dto.response.user.UserResponse;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.exception.TooManyRequestsException;
import com.vn.smart_space.mapper.UserMapper;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.ActivityHistoryRepository;
import com.vn.smart_space.repository.DeviceTokenRepository;
import com.vn.smart_space.repository.InvalidatedTokenRepository;
import com.vn.smart_space.repository.RefreshTokenSessionRepository;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.service.auth.AuthenticationService;
import com.vn.smart_space.service.auth.IAuthenticationService;
import com.vn.smart_space.service.jwt.IJwtService;
import com.vn.smart_space.service.mail.IMailService;
import com.vn.smart_space.service.user.UserService;

class RateLimitAndAtomicOtpTest {

    @AfterEach
    void tearDown() {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.clearSynchronization();
        }
    }

    private static MessageSource createRealMessageSource() {
        ResourceBundleMessageSource ms = new ResourceBundleMessageSource();
        ms.setBasenames("i18n/messages");
        ms.setDefaultEncoding("UTF-8");
        ms.setFallbackToSystemLocale(false);
        return ms;
    }

    @Test
    void rateLimitFilter_returns429WithLocalizedViAndEnMessagesWhenLimitExceeded() throws Exception {
        StringRedisTemplate redis = mock(StringRedisTemplate.class);
        when(redis.execute(any(RedisScript.class), anyList(), any(Object[].class)))
                .thenThrow(new RuntimeException("redis unavailable in unit test"));

        ApiRateLimitService service = new ApiRateLimitService(redis, true);
        MessageSource messageSource = createRealMessageSource();

        ApiRateLimitFilter filter = new ApiRateLimitFilter(
                service, messageSource, new ObjectMapper(),
                3, 60,  // login max=3
                2, 60,  // otp-send max=2
                5, 60,  // otp-verify max=5
                5, 60   // write-api max=5
        );

        // 3 allowed login calls, 4th (no Accept-Language) returns localized VI message, never raw key
        for (int i = 1; i <= 4; i++) {
            MockHttpServletRequest req = new MockHttpServletRequest("POST", "/auth/login");
            req.setServletPath("/auth/login");
            req.setRemoteAddr("203.0.113.10");
            MockHttpServletResponse res = new MockHttpServletResponse();
            filter.doFilter(req, res, new MockFilterChain());

            if (i <= 3) {
                assertEquals(HttpStatus.OK.value(), res.getStatus());
            } else {
                assertEquals(HttpStatus.TOO_MANY_REQUESTS.value(), res.getStatus());
                assertNotNull(res.getHeader("Retry-After"));
                String body = res.getContentAsString();
                assertTrue(body.contains("Quá nhiều yêu cầu"), "Expected localized VI message, got: " + body);
                assertFalse(body.contains("rate_limit.too_many_requests"), "Must not expose raw i18n key");
            }
        }

        // 5th call with Accept-Language: en-US returns localized EN message
        MockHttpServletRequest enReq = new MockHttpServletRequest("POST", "/auth/login");
        enReq.setServletPath("/auth/login");
        enReq.setRemoteAddr("203.0.113.10");
        enReq.addHeader("Accept-Language", "en-US,en;q=0.9");
        MockHttpServletResponse enRes = new MockHttpServletResponse();
        filter.doFilter(enReq, enRes, new MockFilterChain());
        assertEquals(HttpStatus.TOO_MANY_REQUESTS.value(), enRes.getStatus());
        assertTrue(enRes.getContentAsString().contains("Too many requests"));
        assertFalse(enRes.getContentAsString().contains("rate_limit.too_many_requests"));

        // 2 allowed OTP sends from same IP, 3rd returns 429
        for (int i = 1; i <= 3; i++) {
            MockHttpServletRequest req = new MockHttpServletRequest("POST", "/auth/send-otp-forgot-password");
            req.setServletPath("/auth/send-otp-forgot-password");
            req.setRemoteAddr("203.0.113.20");
            MockHttpServletResponse res = new MockHttpServletResponse();
            filter.doFilter(req, res, new MockFilterChain());

            assertEquals(i <= 2 ? HttpStatus.OK.value() : HttpStatus.TOO_MANY_REQUESTS.value(), res.getStatus());
        }
    }

    @Test
    void rateLimitFilter_ignoresSpoofedXForwardedForFromUntrustedRemoteAddr() throws Exception {
        StringRedisTemplate redis = mock(StringRedisTemplate.class);
        when(redis.execute(any(RedisScript.class), anyList(), any(Object[].class)))
                .thenThrow(new RuntimeException("use local fallback"));

        ApiRateLimitService service = new ApiRateLimitService(redis, true);
        MessageSource messageSource = createRealMessageSource();

        ApiRateLimitFilter filter = new ApiRateLimitFilter(
                service, messageSource, new ObjectMapper(),
                2, 60, 2, 60, 5, 60, 5, 60);

        for (int i = 1; i <= 3; i++) {
            MockHttpServletRequest req = new MockHttpServletRequest("POST", "/auth/login");
            req.setServletPath("/auth/login");
            req.setRemoteAddr("198.51.100.77"); // untrusted public peer
            req.addHeader("X-Forwarded-For", "1.2.3." + i); // attacker rotating header
            MockHttpServletResponse res = new MockHttpServletResponse();
            filter.doFilter(req, res, new MockFilterChain());

            assertEquals(i <= 2 ? HttpStatus.OK.value() : HttpStatus.TOO_MANY_REQUESTS.value(), res.getStatus());
        }
    }

    @Test
    void loginBasic_throws429WhenAccountExceedsFailedLoginThreshold() {
        UserRepository userRepo = mock(UserRepository.class);
        StringRedisTemplate redis = mock(StringRedisTemplate.class);
        @SuppressWarnings("unchecked")
        ValueOperations<String, String> valOps = mock(ValueOperations.class);
        when(redis.opsForValue()).thenReturn(valOps);
        when(valOps.get("rate_limit:login_fail:acct:victim@example.com:client")).thenReturn("10");
        when(redis.getExpire("rate_limit:login_fail:acct:victim@example.com:client")).thenReturn(600L);

        AuthenticationService authService = new AuthenticationService(
                userRepo,
                mock(InvalidatedTokenRepository.class),
                mock(RefreshTokenSessionRepository.class),
                mock(DeviceTokenRepository.class),
                mock(ApplicationEventPublisher.class),
                mock(IJwtService.class),
                mock(IMailService.class),
                mock(PasswordEncoder.class),
                redis,
                mock(UserMapper.class));

        LoginRequest req = new LoginRequest();
        req.setEmail("victim@example.com");
        req.setRole(ERole.client);
        req.setPassword("wrong");
        req.setIpAddress("203.0.113.5");

        TooManyRequestsException ex = assertThrows(TooManyRequestsException.class, () -> authService.loginBasic(req));
        assertEquals("auth.login.too_many_attempts", ex.getMessage());
        assertEquals(600L, ex.getRetryAfterSeconds());
        verify(userRepo, never()).findByEmailAndRole(any(), any());
    }

    @Test
    void verifyOtp_10ParallelWrongAttempts_atMost5IncrementsAndImmediateLock() throws Exception {
        StringRedisTemplate redis = mock(StringRedisTemplate.class);

        // Simulate Redis single-threaded Lua execution atomically
        Object redisLock = new Object();
        AtomicBoolean keyExists = new AtomicBoolean(true);
        AtomicInteger attempts = new AtomicInteger(0);

        when(redis.execute(any(RedisScript.class), anyList(), any(Object[].class))).thenAnswer(inv -> {
            String suppliedOtp = inv.getArgument(2, String.class);
            int maxAttempts = Integer.parseInt(inv.getArgument(3, String.class));
            synchronized (redisLock) {
                if (!keyExists.get()) {
                    return "NOT_FOUND";
                }
                if (attempts.get() >= maxAttempts) {
                    keyExists.set(false);
                    return "LIMIT_EXCEEDED";
                }
                if ("123456".equals(suppliedOtp)) {
                    keyExists.set(false);
                    return "OK";
                }
                int next = attempts.incrementAndGet();
                if (next >= maxAttempts) {
                    keyExists.set(false);
                    return "LIMIT_EXCEEDED";
                }
                return "INCORRECT";
            }
        });

        AuthenticationService authService = new AuthenticationService(
                mock(UserRepository.class),
                mock(InvalidatedTokenRepository.class),
                mock(RefreshTokenSessionRepository.class),
                mock(DeviceTokenRepository.class),
                mock(ApplicationEventPublisher.class),
                mock(IJwtService.class),
                mock(IMailService.class),
                mock(PasswordEncoder.class),
                redis,
                mock(UserMapper.class));

        ExecutorService pool = Executors.newFixedThreadPool(10);
        CountDownLatch ready = new CountDownLatch(10);
        CountDownLatch start = new CountDownLatch(1);
        List<Future<String>> futures = new ArrayList<>();

        for (int i = 0; i < 10; i++) {
            final String wrongCode = String.format("%06d", 900000 + i);
            futures.add(pool.submit((Callable<String>) () -> {
                ready.countDown();
                start.await();
                try {
                    authService.verifyOtpRegister("user@example.com", wrongCode, ERole.client);
                    return "OK";
                } catch (BadRequestException e) {
                    return e.getMessage();
                }
            }));
        }

        ready.await();
        start.countDown();

        int incorrectCount = 0;
        int limitExceededCount = 0;
        int invalidCount = 0;
        for (Future<String> f : futures) {
            String msg = f.get();
            switch (msg) {
                case "auth.otp.incorrect" -> incorrectCount++;
                case "auth.otp.limit_exceeded" -> limitExceededCount++;
                case "auth.otp.invalid" -> invalidCount++;
                default -> throw new AssertionError("Unexpected error message: " + msg);
            }
        }
        pool.shutdownNow();

        assertEquals(5, attempts.get(), "Atomic Lua script must never allow more than 5 increments");
        assertEquals(4, incorrectCount);
        assertEquals(1, limitExceededCount);
        assertEquals(5, invalidCount);
    }

    @Test
    void createUser_defersVerifiedKeyDeletionUntilAfterCommit() {
        IAuthenticationService authService = mock(IAuthenticationService.class);
        IJwtService jwtService = mock(IJwtService.class);
        UserRepository userRepo = mock(UserRepository.class);
        ActivityHistoryRepository activityRepo = mock(ActivityHistoryRepository.class);
        PasswordEncoder encoder = mock(PasswordEncoder.class);
        StringRedisTemplate redis = mock(StringRedisTemplate.class);
        UserMapper mapper = mock(UserMapper.class);
        @SuppressWarnings("unchecked")
        ValueOperations<String, String> valOps = mock(ValueOperations.class);

        String verifiedKey = "otp_verified:register:new@example.com:client";
        when(userRepo.existsByEmailAndRole("new@example.com", ERole.client)).thenReturn(false);
        when(redis.opsForValue()).thenReturn(valOps);
        when(valOps.get(verifiedKey)).thenReturn("true");
        when(encoder.encode("Pass123!")).thenReturn("encoded");
        when(userRepo.save(any(User.class))).thenAnswer(inv -> {
            User u = inv.getArgument(0);
            u.setId("u-100");
            return u;
        });
        when(jwtService.generateAccessToken(any(), any())).thenReturn(
                TokenPayload.builder().token("at").expiryTime(new Date(System.currentTimeMillis() + 60_000)).build());
        when(jwtService.generateRefreshToken(any(), eq(false))).thenReturn(
                TokenPayload.builder().token("rt").expiryTime(new Date(System.currentTimeMillis() + 3600_000)).build());
        when(mapper.toUserResponse(any())).thenReturn(UserResponse.builder().id("u-100").build());

        UserService userService = new UserService(authService, jwtService, userRepo, activityRepo, encoder, redis, mapper);
        RegisterRequest req = new RegisterRequest();
        req.setEmail("new@example.com");
        req.setRole(ERole.client);
        req.setPassword("Pass123!");
        req.setConfirmPassword("Pass123!");
        req.setDeviceId("dev-1");
        req.setRememberMe(false);

        TransactionSynchronizationManager.initSynchronization();
        userService.createUser(req);

        // Must NOT be deleted before DB commit
        verify(redis, never()).delete(verifiedKey);

        // Deleted once DB transaction commits
        for (TransactionSynchronization sync : TransactionSynchronizationManager.getSynchronizations()) {
            sync.afterCommit();
        }
        verify(redis).delete(verifiedKey);
    }
}
