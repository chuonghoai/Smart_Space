package com.vn.smart_space.service.ratelimit;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyBoolean;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.util.ArrayList;
import java.util.Date;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.concurrent.Callable;
import java.util.concurrent.ConcurrentHashMap;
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
import com.vn.smart_space.configuration.ratelimit.ClientIpResolver;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.consts.EUserStatus;
import com.vn.smart_space.dto.TokenPayload;
import com.vn.smart_space.dto.request.auth.LoginRequest;
import com.vn.smart_space.dto.request.auth.RegisterRequest;
import com.vn.smart_space.dto.response.auth.LoginResponse;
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

    // Test Case ID: SMP-725
    // Description: Bộ lọc giới hạn tần suất trả về 429 kèm thông điệp tiếng Việt và tiếng Anh (I-SMP-016).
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

    // Test Case ID: SMP-726
    // Description: Bộ lọc giới hạn tần suất bỏ qua X-Forwarded-For giả từ địa chỉ không tin cậy (I-SMP-016).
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

    // Test Case ID: SMP-727
    // Description: Đăng nhập trả 429 khi tài khoản vượt ngưỡng đăng nhập sai (I-SMP-016).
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

    // Test Case ID: SMP-728
    // Description: 25 lần đăng nhập sai từ cùng IP không khóa các tài khoản khác (I-SMP-016).
    @Test
    void loginBasic_25FailedAttemptsFromSameIp_doesNotLockOtherAccounts() {
        Map<String, Long> redisCounts = new ConcurrentHashMap<>();
        AuthenticationService authService = createAuthServiceWithSimulatedLoginRedis(redisCounts);

        // Simulate 25 failed login attempts from the same IP (e.g. localhost/proxy/building NAT) across different emails
        for (int i = 1; i <= 25; i++) {
            LoginRequest wrongReq = buildLoginRequest("wrong" + i + "@example.com", ERole.client, "badpass", "127.0.0.1");
            assertThrows(BadRequestException.class, () -> authService.loginBasic(wrongReq));
        }

        // Another valid account from the exact same IP MUST still log in without 15-minute lockout
        LoginRequest validAdminReq = buildLoginRequest("admin@example.com", ERole.admin, "CorrectPass123!", "127.0.0.1");
        LoginResponse response = authService.loginBasic(validAdminReq);
        assertNotNull(response);
        assertEquals("at", response.getAccessToken());
    }

    // Test Case ID: SMP-729
    // Description: 5 lần sai của một tài khoản từ cùng IP chỉ khóa cặp IP – tài khoản đó (I-SMP-016).
    @Test
    void loginBasic_5FailedAttemptsForAccountFromSameIp_locksOnlyThatIpAndAccount() {
        Map<String, Long> redisCounts = new ConcurrentHashMap<>();
        AuthenticationService authService = createAuthServiceWithSimulatedLoginRedis(redisCounts);

        // 4 failed attempts return BadRequestException, 5th hits per-(IP + account) lockout
        for (int i = 1; i <= 4; i++) {
            LoginRequest wrongReq = buildLoginRequest("victim@example.com", ERole.client, "badpass", "203.0.113.10");
            assertThrows(BadRequestException.class, () -> authService.loginBasic(wrongReq));
        }
        LoginRequest fifthWrong = buildLoginRequest("victim@example.com", ERole.client, "badpass", "203.0.113.10");
        assertThrows(TooManyRequestsException.class, () -> authService.loginBasic(fifthWrong));

        // Same IP + same victim account is now locked even with right password
        LoginRequest lockedAttempt = buildLoginRequest("victim@example.com", ERole.client, "CorrectPass123!", "203.0.113.10");
        assertThrows(TooManyRequestsException.class, () -> authService.loginBasic(lockedAttempt));

        // Different account on the SAME IP MUST NOT be locked
        LoginRequest otherUserSameIp = buildLoginRequest("admin@example.com", ERole.admin, "CorrectPass123!", "203.0.113.10");
        assertNotNull(authService.loginBasic(otherUserSameIp));

        // Same victim account from a DIFFERENT IP (e.g. switched to 4G) MUST still succeed and clear counters
        LoginRequest victimOtherIp = buildLoginRequest("victim@example.com", ERole.client, "CorrectPass123!", "198.51.100.42");
        assertNotNull(authService.loginBasic(victimOtherIp));
        assertFalse(redisCounts.containsKey("rate_limit:login_fail:acct:victim@example.com:client"));
    }

    // Test Case ID: SMP-730
    // Description: 10 lần sai từ nhiều IP chỉ khóa tài khoản mục tiêu (I-SMP-016).
    @Test
    void loginBasic_10FailedAttemptsAcrossMultipleIps_locksOnlyTargetAccountAndNotOthers() {
        Map<String, Long> redisCounts = new ConcurrentHashMap<>();
        AuthenticationService authService = createAuthServiceWithSimulatedLoginRedis(redisCounts);

        // Distributed brute-force: 10 different IPs guessing victim@example.com
        for (int i = 1; i <= 9; i++) {
            LoginRequest wrongReq = buildLoginRequest("victim@example.com", ERole.client, "badpass", "203.0.113." + i);
            assertThrows(BadRequestException.class, () -> authService.loginBasic(wrongReq));
        }
        LoginRequest tenthWrong = buildLoginRequest("victim@example.com", ERole.client, "badpass", "203.0.113.10");
        assertThrows(TooManyRequestsException.class, () -> authService.loginBasic(tenthWrong));

        // Target account is locked even from a fresh IP
        LoginRequest freshIpVictim = buildLoginRequest("victim@example.com", ERole.client, "CorrectPass123!", "203.0.113.99");
        assertThrows(TooManyRequestsException.class, () -> authService.loginBasic(freshIpVictim));

        // Other accounts remain completely unaffected
        LoginRequest validAdmin = buildLoginRequest("admin@example.com", ERole.admin, "CorrectPass123!", "203.0.113.99");
        assertNotNull(authService.loginBasic(validAdmin));
    }

    // Test Case ID: SMP-731
    // Description: Đăng nhập thành công xóa cả bộ đếm sai theo IP – tài khoản và theo tài khoản (I-SMP-016).
    @Test
    void loginBasic_successfulLogin_clearsBothIpAccountAndAccountFailKeys() {
        Map<String, Long> redisCounts = new ConcurrentHashMap<>();
        AuthenticationService authService = createAuthServiceWithSimulatedLoginRedis(redisCounts);

        for (int i = 1; i <= 3; i++) {
            LoginRequest wrongReq = buildLoginRequest("victim@example.com", ERole.client, "badpass", "203.0.113.5");
            assertThrows(BadRequestException.class, () -> authService.loginBasic(wrongReq));
        }
        assertEquals(3L, redisCounts.get("rate_limit:login_fail:ip_acct:203.0.113.5:victim@example.com:client"));
        assertEquals(3L, redisCounts.get("rate_limit:login_fail:acct:victim@example.com:client"));

        LoginRequest okReq = buildLoginRequest("victim@example.com", ERole.client, "CorrectPass123!", "203.0.113.5");
        assertNotNull(authService.loginBasic(okReq));

        assertFalse(redisCounts.containsKey("rate_limit:login_fail:ip_acct:203.0.113.5:victim@example.com:client"));
        assertFalse(redisCounts.containsKey("rate_limit:login_fail:acct:victim@example.com:client"));
    }

    // Test Case ID: SMP-732
    // Description: ClientIpResolver lấy IP client ngoài cùng bên phải sau proxy tin cậy và bỏ qua header không tin cậy (I-SMP-016).
    @Test
    void clientIpResolver_picksRightmostClientIpBehindTrustedProxyAndIgnoresUntrustedHeaders() {
        MockHttpServletRequest directPublic = new MockHttpServletRequest();
        directPublic.setRemoteAddr("198.51.100.5");
        directPublic.addHeader("X-Forwarded-For", "1.2.3.4");
        assertEquals("198.51.100.5", ClientIpResolver.resolve(directPublic));

        MockHttpServletRequest behindCaddyWithSpoofedLeft = new MockHttpServletRequest();
        behindCaddyWithSpoofedLeft.setRemoteAddr("172.18.0.3");
        behindCaddyWithSpoofedLeft.addHeader("X-Forwarded-For", "1.1.1.1, 203.0.113.9");
        assertEquals("203.0.113.9", ClientIpResolver.resolve(behindCaddyWithSpoofedLeft));

        MockHttpServletRequest behindChainedPrivateProxies = new MockHttpServletRequest();
        behindChainedPrivateProxies.setRemoteAddr("172.18.0.3");
        behindChainedPrivateProxies.addHeader("X-Forwarded-For", "1.1.1.1, 203.0.113.9, 10.0.0.5");
        assertEquals("203.0.113.9", ClientIpResolver.resolve(behindChainedPrivateProxies));
    }

    private static LoginRequest buildLoginRequest(String email, ERole role, String password, String ipAddress) {
        LoginRequest req = new LoginRequest();
        req.setEmail(email);
        req.setRole(role);
        req.setPassword(password);
        req.setDeviceId("dev-1");
        req.setDeviceName("Test Device");
        req.setPlatform("android");
        req.setIpAddress(ipAddress);
        req.setRememberMe(false);
        return req;
    }

    @SuppressWarnings("unchecked")
    private static AuthenticationService createAuthServiceWithSimulatedLoginRedis(Map<String, Long> redisCounts) {
        UserRepository userRepo = mock(UserRepository.class);
        User adminUser = User.builder()
                .email("admin@example.com")
                .password("encoded-pass")
                .role(ERole.admin)
                .status(EUserStatus.active)
                .build();
        adminUser.setId("u-admin");
        User victimUser = User.builder()
                .email("victim@example.com")
                .password("encoded-pass")
                .role(ERole.client)
                .status(EUserStatus.active)
                .build();
        victimUser.setId("u-victim");

        when(userRepo.findByEmailAndRole(any(), any())).thenReturn(Optional.empty());
        when(userRepo.findByEmailAndRole("admin@example.com", ERole.admin)).thenReturn(Optional.of(adminUser));
        when(userRepo.findByEmailAndRole("victim@example.com", ERole.client)).thenReturn(Optional.of(victimUser));

        PasswordEncoder passwordEncoder = mock(PasswordEncoder.class);
        when(passwordEncoder.matches(any(), any())).thenAnswer(
                inv -> "CorrectPass123!".equals(inv.getArgument(0)) && "encoded-pass".equals(inv.getArgument(1)));

        StringRedisTemplate redis = mock(StringRedisTemplate.class);
        ValueOperations<String, String> valOps = mock(ValueOperations.class);
        when(redis.opsForValue()).thenReturn(valOps);
        when(valOps.get(any())).thenAnswer(inv -> {
            Long count = redisCounts.get(inv.getArgument(0, String.class));
            return count != null ? String.valueOf(count) : null;
        });
        when(redis.getExpire(any())).thenReturn(900L);
        when(redis.delete(any(String.class))).thenAnswer(inv -> redisCounts.remove(inv.getArgument(0, String.class)) != null);
        when(redis.execute(any(RedisScript.class), anyList(), any(Object[].class))).thenAnswer(inv -> {
            List<String> keys = inv.getArgument(1);
            String key = keys.get(0);
            long next = redisCounts.merge(key, 1L, Long::sum);
            return List.of(next, 900L);
        });

        IJwtService jwtService = mock(IJwtService.class);
        when(jwtService.generateAccessToken(any(), any())).thenReturn(
                TokenPayload.builder().token("at").expiryTime(new Date(System.currentTimeMillis() + 60_000)).build());
        when(jwtService.generateRefreshToken(any(), anyBoolean())).thenReturn(
                TokenPayload.builder().token("rt").expiryTime(new Date(System.currentTimeMillis() + 3600_000)).build());

        UserMapper userMapper = mock(UserMapper.class);
        when(userMapper.toUserResponse(any())).thenAnswer(inv -> {
            User u = inv.getArgument(0);
            return UserResponse.builder().id(u.getId()).email(u.getEmail()).build();
        });

        return new AuthenticationService(
                userRepo,
                mock(InvalidatedTokenRepository.class),
                mock(RefreshTokenSessionRepository.class),
                mock(DeviceTokenRepository.class),
                mock(ApplicationEventPublisher.class),
                jwtService,
                mock(IMailService.class),
                passwordEncoder,
                redis,
                userMapper);
    }

    // Test Case ID: SMP-733
    // Description: 10 lần xác minh OTP sai song song tăng bộ đếm tối đa 5 lần và khóa ngay (I-SMP-016).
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

    // Test Case ID: SMP-734
    // Description: Tạo tài khoản chỉ xóa khóa đã xác minh OTP sau khi commit (I-SMP-016).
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
