package com.vn.smart_space.service.auth;

import com.vn.smart_space.consts.ERole;

import java.io.IOException;
import java.security.GeneralSecurityException;
import java.text.ParseException;
import java.time.Duration;
import java.util.Collections;
import java.util.Date;
import java.util.Map;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.script.DefaultRedisScript;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.transaction.annotation.Transactional;

import com.google.api.client.googleapis.auth.oauth2.GoogleIdToken;
import com.google.api.client.googleapis.auth.oauth2.GoogleIdTokenVerifier;
import com.google.api.client.http.javanet.NetHttpTransport;
import com.google.api.client.json.gson.GsonFactory;
import com.nimbusds.jwt.SignedJWT;
import com.vn.smart_space.consts.ERegistrationStatus;
import com.vn.smart_space.consts.EUserStatus;
import com.vn.smart_space.dto.TokenPayload;
import com.vn.smart_space.dto.request.auth.GoogleLoginRequest;
import com.vn.smart_space.dto.request.auth.IntrospectRequest;
import com.vn.smart_space.dto.request.auth.LoginRequest;
import com.vn.smart_space.dto.request.auth.RefreshTokenRequest;
import com.vn.smart_space.dto.response.IntrospectResponse;
import com.vn.smart_space.dto.response.auth.LoginResponse;
import com.vn.smart_space.dto.response.auth.SessionResponse;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.exception.TooManyRequestsException;
import com.vn.smart_space.exception.UnauthorizedException;
import com.vn.smart_space.mapper.UserMapper;
import com.vn.smart_space.model.InvalidatedToken;
import com.vn.smart_space.model.RefreshTokenSession;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.DeviceTokenRepository;
import com.vn.smart_space.repository.InvalidatedTokenRepository;
import com.vn.smart_space.repository.RefreshTokenSessionRepository;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.service.jwt.IJwtService;
import com.vn.smart_space.service.jwt.JwtService;
import com.vn.smart_space.service.mail.IMailService;
import com.vn.smart_space.utils.OtpGenerator;

import lombok.RequiredArgsConstructor;
import java.util.List;

@Service
@RequiredArgsConstructor
public class AuthenticationService implements IAuthenticationService {

    private final UserRepository userRepository;
    private final InvalidatedTokenRepository invalidatedTokenRepository;
    private final RefreshTokenSessionRepository sessionRepository;
    private final DeviceTokenRepository deviceTokenRepository;
    private final ApplicationEventPublisher eventPublisher;

    private final IJwtService jwtService;
    private final IMailService mailService;

    private final PasswordEncoder passwordEncoder;

    private final StringRedisTemplate stringRedisTemplate;

    private final UserMapper userMapper;

    @Value("${google.client-id}")
    private String googleClientId;

    private static final String BLOCKED_USER_KEY_PREFIX = "blocked_user:";
    private static final Duration BLOCKED_USER_MARKER_TTL = Duration.ofMinutes(JwtService.ACCESS_TOKEN_TTL_MINUTES + 1);

    // Introspect Token
    @Override
    public IntrospectResponse introspect(IntrospectRequest request) {
        var token = request.getToken();
        boolean isValid = true;
        try {
            var signedJWT = jwtService.verifyToken(token);

            // Check blacklist
            String jwtId = signedJWT.getJWTClaimsSet().getJWTID();
            if (invalidatedTokenRepository.existsById(jwtId)) {
                isValid = false;
            }

            // Check tài khoản vừa bị khóa )
            Object userId = signedJWT.getJWTClaimsSet().getClaim("userId");
            if (isValid && userId != null && isUserAccessRevoked(userId.toString())) {
                isValid = false;
            }

            // Phiên của thiết bị đã bị thu hồi (đăng xuất / đăng xuất từ xa) → access token
            // của thiết bị đó hết hiệu lực ngay, không đợi tới khi hết hạn 30 phút.
            // Refresh token luôn sống lâu hơn access token (≥ 1 ngày) nên phiên hợp lệ
            // luôn còn trong Redis suốt vòng đời access token.
            Object deviceId = signedJWT.getJWTClaimsSet().getClaim("deviceId");
            Object tokenType = signedJWT.getJWTClaimsSet().getClaim("tokenType");
            if (isValid && "access".equals(tokenType) && userId != null && deviceId != null
                    && !sessionRepository.existsById(sessionKey(userId.toString(), deviceId.toString()))) {
                isValid = false;
            }
        } catch (Exception e) {
            isValid = false;
        }
        return IntrospectResponse.builder()
                .valid(isValid)
                .build();

    }

    private static final int MAX_OTP_ATTEMPTS = 5;
    private static final int MAX_LOGIN_FAIL_PER_IP_ACCOUNT = 5;
    private static final int MAX_LOGIN_FAIL_PER_ACCOUNT = 10;
    private static final long LOGIN_FAIL_WINDOW_SECONDS = 900L;
    private static final String LOGIN_FAIL_IP_ACCOUNT_PREFIX = "rate_limit:login_fail:ip_acct:";
    private static final String LOGIN_FAIL_ACCOUNT_PREFIX = "rate_limit:login_fail:acct:";

    private static final DefaultRedisScript<String> VERIFY_OTP_SCRIPT;
    @SuppressWarnings("rawtypes")
    private static final DefaultRedisScript<List> INCREMENT_FAIL_WINDOW_SCRIPT;

    static {
        VERIFY_OTP_SCRIPT = new DefaultRedisScript<>();
        VERIFY_OTP_SCRIPT.setScriptText(
                "if redis.call('EXISTS', KEYS[1]) == 0 then return 'NOT_FOUND' end " +
                "local savedOtp = redis.call('HGET', KEYS[1], 'otp') " +
                "local savedAttempts = redis.call('HGET', KEYS[1], 'attempts') " +
                "if not savedOtp or not savedAttempts then " +
                "  redis.call('DEL', KEYS[1]) " +
                "  return 'INVALID_DATA' " +
                "end " +
                "local attempts = tonumber(savedAttempts) " +
                "local maxAttempts = tonumber(ARGV[2]) " +
                "if not attempts or attempts >= maxAttempts then " +
                "  redis.call('DEL', KEYS[1]) " +
                "  return 'LIMIT_EXCEEDED' " +
                "end " +
                "if savedOtp == ARGV[1] then " +
                "  redis.call('DEL', KEYS[1]) " +
                "  return 'OK' " +
                "end " +
                "local newAttempts = redis.call('HINCRBY', KEYS[1], 'attempts', 1) " +
                "if newAttempts >= maxAttempts then " +
                "  redis.call('DEL', KEYS[1]) " +
                "  return 'LIMIT_EXCEEDED' " +
                "end " +
                "return 'INCORRECT'");
        VERIFY_OTP_SCRIPT.setResultType(String.class);

        INCREMENT_FAIL_WINDOW_SCRIPT = new DefaultRedisScript<>();
        INCREMENT_FAIL_WINDOW_SCRIPT.setScriptText(
                "local current = redis.call('INCR', KEYS[1]) " +
                "if current == 1 then " +
                "  redis.call('EXPIRE', KEYS[1], tonumber(ARGV[1])) " +
                "end " +
                "local ttl = redis.call('TTL', KEYS[1]) " +
                "if ttl < 0 then ttl = tonumber(ARGV[1]) end " +
                "return {current, ttl}");
        INCREMENT_FAIL_WINDOW_SCRIPT.setResultType(List.class);
    }

    // Login Basic
    @Override
    public LoginResponse loginBasic(LoginRequest request) {
        String acctFailKey = buildAccountLoginFailKey(request.getEmail(), request.getRole());
        String ipAcctFailKey = buildIpAccountLoginFailKey(
                request.getIpAddress(), request.getEmail(), request.getRole());
        if (ipAcctFailKey != null) {
            assertNotLoginRateLimited(ipAcctFailKey, MAX_LOGIN_FAIL_PER_IP_ACCOUNT);
        }
        assertNotLoginRateLimited(acctFailKey, MAX_LOGIN_FAIL_PER_ACCOUNT);

        User user = userRepository.findByEmailAndRole(request.getEmail(), request.getRole())
                .orElse(null);

        if (user == null || !passwordEncoder.matches(request.getPassword(), user.getPassword())) {
            Long retryAfter = null;
            if (ipAcctFailKey != null) {
                retryAfter = recordFailedLoginAttempt(ipAcctFailKey, MAX_LOGIN_FAIL_PER_IP_ACCOUNT);
            }
            Long acctRetryAfter = recordFailedLoginAttempt(acctFailKey, MAX_LOGIN_FAIL_PER_ACCOUNT);
            if (acctRetryAfter != null && (retryAfter == null || acctRetryAfter > retryAfter)) {
                retryAfter = acctRetryAfter;
            }
            if (retryAfter != null) {
                throw new TooManyRequestsException("auth.login.too_many_attempts", retryAfter);
            }
            throw new BadRequestException("auth.invalid_credentials");
        }

        assertNotBlocked(user);
        if (ipAcctFailKey != null) {
            clearLoginFailKey(ipAcctFailKey);
        }
        clearLoginFailKey(acctFailKey);

        if (request.getLanguage() != null && !request.getLanguage().isBlank()) {
            user.setLanguage(request.getLanguage());
            userRepository.save(user);
        }

        // Generate Access Token
        TokenPayload accessToken = jwtService.generateAccessToken(user, request.getDeviceId());

        // Generate Refresh Token
        boolean rememberMe = Boolean.TRUE.equals(request.getRememberMe());
        TokenPayload refreshToken = jwtService.generateRefreshToken(user, rememberMe);

        saveRefreshTokenToRedis(
                user.getId(), refreshToken,
                request.getDeviceId(),
                request.getDeviceName(),
                request.getPlatform(),
                request.getIpAddress());

        return LoginResponse.builder()
                .accessToken(accessToken.getToken())
                .refreshToken(refreshToken.getToken())
                .registrationStatus(determineRegistrationStatus(user))
                .user(userMapper.toUserResponse(user))
                .build();
    }

    // Login Google
    @Override
    @Transactional
    public LoginResponse loginGoogle(GoogleLoginRequest request) {
        // Verify Google ID Token & extract info user
        GoogleIdToken.Payload payload = verifyGoogleIdToken(request.getIdToken());
        String email = payload.getEmail();
        String fullName = (String) payload.get("name");

        // Find or create User
        User user = userRepository.findByEmailAndRole(email, request.getRole())
                .map(existingUser -> {
                    assertNotBlocked(existingUser);
                    if (request.getLanguage() != null && !request.getLanguage().isBlank()) {
                        existingUser.setLanguage(request.getLanguage());
                        return userRepository.save(existingUser);
                    }
                    return existingUser;
                })
                .orElseGet(() -> {
                    // Chỉ client được tự tạo tài khoản; admin/staff phải do quản trị viên cấp
                    if (!request.getRole().isSelfRegistrable()) {
                        throw new BadRequestException("auth.account.not_provisioned");
                    }
                    User newUser = User.builder()
                            .email(email)
                            .fullName(fullName != null ? fullName : email.split("@")[0])
                            .role(request.getRole())
                            .status(EUserStatus.active)
                            .language(request.getLanguage() != null ? request.getLanguage() : "vi")
                            .build();
                    return userRepository.save(newUser);
                });

        // Generate JWT tokens
        TokenPayload accessToken = jwtService.generateAccessToken(user, request.getDeviceId());
        TokenPayload refreshToken = jwtService.generateRefreshToken(user, true);

        saveRefreshTokenToRedis(
                user.getId(), refreshToken,
                request.getDeviceId(),
                request.getDeviceName(),
                request.getPlatform(),
                request.getIpAddress());

        return LoginResponse.builder()
                .accessToken(accessToken.getToken())
                .refreshToken(refreshToken.getToken())
                .registrationStatus(determineRegistrationStatus(user))
                .user(userMapper.toUserResponse(user))
                .build();
    }

    // Logout
    @Override
    @Transactional
    public void logout(String token) {
        // Chấp nhận access token đã hết hạn (chỉ cần đúng chữ ký): người dùng bấm đăng
        // xuất sau 30 phút không hoạt động vẫn phải xoá được phiên của thiết bị, nếu không
        // thiết bị sẽ còn mãi trong "Quản lý thiết bị".
        SignedJWT signedJWT = jwtService.verifySignature(token);
        try {
            var claims = signedJWT.getJWTClaimsSet();
            if (!"access".equals(claims.getClaim("tokenType"))) {
                throw new UnauthorizedException("auth.token.invalid");
            }

            Date expiryTime = claims.getExpirationTime();
            if (expiryTime != null && expiryTime.after(new Date()) && claims.getJWTID() != null) {
                long ttlSeconds = (expiryTime.getTime() - System.currentTimeMillis()) / 1000;
                invalidatedTokenRepository.save(InvalidatedToken.builder()
                        .id(claims.getJWTID())
                        .ttl(ttlSeconds)
                        .build());
            }

            String userId = (String) claims.getClaim("userId");
            String deviceId = (String) claims.getClaim("deviceId");
            if (userId != null && deviceId != null) {
                // Tự đăng xuất: không cần báo WS cho chính thiết bị này
                removeDeviceSessions(userId, List.of(deviceId));
            }
        } catch (ParseException e) {
            throw new UnauthorizedException("auth.token.invalid");
        }
    }

    // Refresh Token
    @Override
    @Transactional
    public LoginResponse refreshToken(RefreshTokenRequest request) {
        String refreshToken = request.getRefreshToken();

        SignedJWT signedJWT = jwtService.verifyToken(refreshToken);
        try {
            // Check refresh Token
            String tokenType = (String) signedJWT.getJWTClaimsSet()
                    .getClaim("tokenType");

            if (!"refresh".equals(tokenType)) {
                throw new UnauthorizedException("auth.token.invalid");
            }

            String userId = (String) signedJWT.getJWTClaimsSet().getClaim("userId");
            User user = userRepository.findById(userId)
                    .orElseThrow(() -> new UnauthorizedException(
                            "user.not_found"));

            List<RefreshTokenSession> sessions = sessionRepository.findByUserId(user.getId());

            // Tài khoản bị khóa
            if (user.getStatus() == EUserStatus.blocked) {
                sessionRepository.deleteAll(sessions);
                throw new UnauthorizedException("auth.account.blocked");
            }

            RefreshTokenSession currentSession = sessions.stream()
                    .filter(s -> s.getRefreshToken().equals(refreshToken))
                    .findFirst()
                    .orElseThrow(() -> new UnauthorizedException("auth.token.invalid"));

            TokenPayload newAccessToken = jwtService
                    .generateAccessToken(user, currentSession.getDeviceId());

            Boolean rememberMe = (Boolean) signedJWT.getJWTClaimsSet().getClaim("rememberMe");
            boolean isRememberMe = Boolean.TRUE.equals(rememberMe);
            TokenPayload newRefreshToken = jwtService
                    .generateRefreshToken(user, isRememberMe);

            saveRefreshTokenToRedis(
                    user.getId(), newRefreshToken,
                    currentSession.getDeviceId(),
                    currentSession.getDeviceName(),
                    currentSession.getPlatform(),
                    currentSession.getIpAddress());

            return LoginResponse.builder()
                    .accessToken(newAccessToken.getToken())
                    .refreshToken(newRefreshToken.getToken())
                    .registrationStatus(determineRegistrationStatus(user))
                    .user(userMapper.toUserResponse(user))
                    .build();
        } catch (ParseException e) {
            throw new UnauthorizedException("auth.token.invalid");
        }
    }

    @Override
    public List<SessionResponse> getActiveSessions(String userId, String currentDeviceId) {
        List<RefreshTokenSession> sessions = sessionRepository.findByUserId(userId);
        return sessions.stream().map(s -> SessionResponse.builder()
                .sessionId(s.getDeviceId())
                .deviceName(s.getDeviceName())
                .platform(s.getPlatform())
                .ipAddress(s.getIpAddress())
                .currentDevice(s.getDeviceId().equals(currentDeviceId))
                .lastActiveAt(s.getLastActiveAt())
                .build()).toList();
    }

    @Override
    @Transactional
    public void revokeSession(String userId, String deviceId) {
        if (deviceId == null || deviceId.isBlank()) {
            return;
        }
        removeDeviceSessions(userId, List.of(deviceId));
        eventPublisher.publishEvent(new SessionRevokedEvent(userId, List.of(deviceId)));
    }

    /** Xoá phiên (refresh token) + FCM token của các thiết bị → access token hết hiệu lực ngay. */
    private void removeDeviceSessions(String userId, List<String> deviceIds) {
        if (deviceIds.isEmpty()) {
            return;
        }
        sessionRepository.deleteAllById(deviceIds.stream().map(id -> sessionKey(userId, id)).toList());
        deviceTokenRepository.deleteByUserIdAndDeviceIdIn(userId, deviceIds);
    }

    private static String sessionKey(String userId, String deviceId) {
        return userId + ":" + deviceId;
    }

    @Override
    public void revokeUserAccess(String userId) {
        sessionRepository.deleteAll(sessionRepository.findByUserId(userId));
        stringRedisTemplate.opsForValue().set(BLOCKED_USER_KEY_PREFIX + userId, "1", BLOCKED_USER_MARKER_TTL);
    }

    @Override
    public void restoreUserAccess(String userId) {
        stringRedisTemplate.delete(BLOCKED_USER_KEY_PREFIX + userId);
    }

    @Override
    public void assertSelfRegistrableRole(ERole role) {
        if (role == null || !role.isSelfRegistrable()) {
            throw new BadRequestException("auth.role.invalid");
        }
    }

    /** Xác thực Google ID token. */
    GoogleIdToken.Payload verifyGoogleIdToken(String rawIdToken) {
        GoogleIdTokenVerifier verifier = new GoogleIdTokenVerifier.Builder(new NetHttpTransport(),
                GsonFactory.getDefaultInstance())
                .setAudience(Collections.singletonList(googleClientId))
                .build();

        GoogleIdToken idToken;
        try {
            idToken = verifier.verify(rawIdToken);
        } catch (GeneralSecurityException | IOException e) {
            throw new BadRequestException("auth.google_token.invalid");
        }

        if (idToken == null) {
            throw new BadRequestException("auth.google_token.expired");
        }
        return idToken.getPayload();
    }

    private boolean isUserAccessRevoked(String userId) {
        return Boolean.TRUE.equals(stringRedisTemplate.hasKey(BLOCKED_USER_KEY_PREFIX + userId));
    }

    private void assertNotBlocked(User user) {
        if (user.getStatus() == EUserStatus.blocked) {
            throw new BadRequestException("auth.account.blocked");
        }
    }

    @Override
    @Transactional
    public void revokeAllOtherSessions(String userId, String currentDeviceId) {
        List<String> otherDeviceIds = sessionRepository.findByUserId(userId).stream()
                .map(RefreshTokenSession::getDeviceId)
                .filter(id -> id != null && !id.equals(currentDeviceId))
                .toList();
        if (otherDeviceIds.isEmpty()) {
            return;
        }
        removeDeviceSessions(userId, otherDeviceIds);
        eventPublisher.publishEvent(new SessionRevokedEvent(userId, otherDeviceIds));
    }

    // SEND OTP FOR REGISTRATION
    @Override
    @Transactional
    public void sendOtpRegister(String email, ERole role) {
        // Chặn trước khi gửi mail để không tốn quota OTP cho role không được tự đăng ký
        assertSelfRegistrableRole(role);
        if (userRepository.existsByEmailAndRole(email, role)) {
            throw new BadRequestException("auth.email.exists");
        }
        sendOtp(email, email + ":" + role.name(), "otp:register:", "cooldown:otp:");
    }

    // Send OTP Forgot password
    @Override
    public void sendOtpForgotPassword(String email) {
        // Here we just send OTP for the email, ignoring role since we will ask for it
        // in reset password
        sendOtp(email, email, "otp:forgot_password:", "cooldown:otp_forgot:");
    }

    @Override
    @Transactional
    public void verifyOtpRegister(String email, String otp, ERole role) {
        assertSelfRegistrableRole(role);

        String otpKey = "otp:register:" + email + ":" + role.name();
        verifyOtp(otpKey, otp);

        String verifiedKey = "otp_verified:register:" + email + ":" + role.name();
        stringRedisTemplate.opsForValue().set(verifiedKey, "true", Duration.ofMinutes(10));

    }

    @Override
    public void verifyOtpForgotPassword(String otpKey, String otp) {
        verifyOtp(otpKey, otp);
    }

    @Override
    public void saveRefreshTokenToRedis(
            String userId, TokenPayload refreshToken,
            String deviceId, String deviceName,
            String platform, String ipAddress) {

        long ttlSeconds = (refreshToken.getExpiryTime().getTime()
                - System.currentTimeMillis()) / 1000;

        String key = userId + ":" + deviceId;

        sessionRepository.save(RefreshTokenSession.builder()
                .id(key)
                .userId(userId)
                .deviceId(deviceId)
                .refreshToken(refreshToken.getToken())
                .deviceName(deviceName)
                .platform(platform)
                .ipAddress(ipAddress)
                .lastActiveAt(System.currentTimeMillis())
                .ttl(ttlSeconds)
                .build());
    }

    @Override
    public ERegistrationStatus determineRegistrationStatus(User user) {
        if (user.getPhone() != null && !user.getPhone().isBlank()
                && user.getFullName() != null && !user.getFullName().isBlank()) {
            return ERegistrationStatus.complete;
        }
        return ERegistrationStatus.incomplete;
    }

    private void sendOtp(String toEmail, String keySuffix, String otpKeyPrefix, String cooldownKeyPrefix) {
        String cooldownKey = cooldownKeyPrefix + keySuffix;
        if (Boolean.TRUE.equals(stringRedisTemplate.hasKey(cooldownKey))) {
            throw new BadRequestException("auth.otp.wait");
        }

        String otp = OtpGenerator.generateOtp();
        // Save OTP to Redis
        String otpKey = otpKeyPrefix + keySuffix;
        Map<String, String> otpData = Map.of(
                "otp", otp,
                "attempts", "0");
        stringRedisTemplate.opsForHash().putAll(otpKey, otpData);
        stringRedisTemplate.expire(otpKey, Duration.ofMinutes(5));
        // Set cooldown 60s
        stringRedisTemplate.opsForValue().set(cooldownKey, "1", Duration.ofSeconds(60));
        // Send OTP email
        mailService.sendOtpEmail(toEmail, otp);
    }

    private void verifyOtp(String otpKey, String otp) {
        String outcome = stringRedisTemplate.execute(
                VERIFY_OTP_SCRIPT,
                Collections.singletonList(otpKey),
                otp != null ? otp : "",
                String.valueOf(MAX_OTP_ATTEMPTS));

        if ("OK".equals(outcome)) {
            return;
        }
        if ("NOT_FOUND".equals(outcome) || outcome == null) {
            throw new BadRequestException("auth.otp.invalid");
        }
        if ("INVALID_DATA".equals(outcome)) {
            throw new BadRequestException("auth.otp.invalid_data");
        }
        if ("LIMIT_EXCEEDED".equals(outcome)) {
            throw new BadRequestException("auth.otp.limit_exceeded");
        }
        throw new BadRequestException("auth.otp.incorrect");
    }

    private String buildAccountLoginFailKey(String email, ERole role) {
        String normalizedEmail = email != null ? email.trim().toLowerCase() : "unknown";
        String roleName = role != null ? role.name() : "unknown";
        return LOGIN_FAIL_ACCOUNT_PREFIX + normalizedEmail + ":" + roleName;
    }

    private String buildIpAccountLoginFailKey(String ipAddress, String email, ERole role) {
        if (ipAddress == null || ipAddress.isBlank()) {
            return null;
        }
        String normalizedEmail = email != null ? email.trim().toLowerCase() : "unknown";
        String roleName = role != null ? role.name() : "unknown";
        return LOGIN_FAIL_IP_ACCOUNT_PREFIX + ipAddress.trim() + ":" + normalizedEmail + ":" + roleName;
    }

    private void assertNotLoginRateLimited(String key, int maxAttempts) {
        try {
            var ops = stringRedisTemplate.opsForValue();
            if (ops == null) {
                return;
            }
            String rawCount = ops.get(key);
            if (rawCount != null && Long.parseLong(rawCount) >= maxAttempts) {
                Long ttl = stringRedisTemplate.getExpire(key);
                long retryAfter = (ttl != null && ttl > 0) ? ttl : LOGIN_FAIL_WINDOW_SECONDS;
                throw new TooManyRequestsException("auth.login.too_many_attempts", retryAfter);
            }
        } catch (TooManyRequestsException e) {
            throw e;
        } catch (Exception ignored) {
        }
    }

    private Long recordFailedLoginAttempt(String key, int maxAttempts) {
        try {
            @SuppressWarnings("unchecked")
            List<Object> res = stringRedisTemplate.execute(
                    INCREMENT_FAIL_WINDOW_SCRIPT,
                    Collections.singletonList(key),
                    String.valueOf(LOGIN_FAIL_WINDOW_SECONDS));
            if (res != null && res.size() >= 2 && res.get(0) instanceof Number count) {
                if (count.longValue() >= maxAttempts) {
                    return res.get(1) instanceof Number n && n.longValue() > 0
                            ? n.longValue()
                            : LOGIN_FAIL_WINDOW_SECONDS;
                }
            }
        } catch (Exception ignored) {
        }
        return null;
    }

    private void clearLoginFailKey(String key) {
        try {
            stringRedisTemplate.delete(key);
        } catch (Exception ignored) {
        }
    }

}
