package com.vn.smart_space.service.jwt;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.time.Duration;
import java.util.Set;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;

import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.dto.TokenPayload;
import com.vn.smart_space.dto.request.auth.LoginRequest;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.InvalidatedTokenRepository;

import jakarta.validation.ConstraintViolation;
import jakarta.validation.Validation;
import jakarta.validation.Validator;

@ExtendWith(MockitoExtension.class)
class JwtServiceTokenTtlTest {

    private static final String SIGNER_KEY = "unit-test-signer-key-0123456789abcdef0123456789abcdef0123456789abcdef";

    @Mock
    InvalidatedTokenRepository invalidatedTokenRepository;

    JwtService jwtService;

    @BeforeEach
    void setUp() {
        jwtService = new JwtService(invalidatedTokenRepository);
        ReflectionTestUtils.setField(jwtService, "signerKey", SIGNER_KEY);
    }

    private User client() {
        User user = User.builder().email("resident@example.com").role(ERole.client).build();
        user.setId("u-client");
        return user;
    }

    private static long lifetimeSeconds(JWTClaimsSet claims) {
        return Duration.between(claims.getIssueTime().toInstant(), claims.getExpirationTime().toInstant()).toSeconds();
    }

    // Test Case ID: SMP-405
    // Description: Access token có hiệu lực đúng 30 phút và mang đủ claim userId, deviceId, scope, tokenType.
    @Test
    @DisplayName("generateAccessToken cấp token hiệu lực 30 phút kèm claim userId, deviceId, scope")
    void accessTokenLivesThirtyMinutesWithIdentityClaims() throws Exception {
        TokenPayload payload = jwtService.generateAccessToken(client(), "device-1");

        JWTClaimsSet claims = SignedJWT.parse(payload.getToken()).getJWTClaimsSet();
        assertEquals(30 * 60, lifetimeSeconds(claims));
        assertEquals("u-client", claims.getStringClaim("userId"));
        assertEquals("device-1", claims.getStringClaim("deviceId"));
        assertEquals("ROLE_client", claims.getStringClaim("scope"));
        assertEquals("access", claims.getStringClaim("tokenType"));
        // JWT lưu exp theo giây nên so sánh ở độ chính xác giây
        assertEquals(claims.getExpirationTime().getTime() / 1000, payload.getExpiryTime().getTime() / 1000);
        assertEquals(claims.getSubject(), jwtService.verifyToken(payload.getToken()).getJWTClaimsSet().getSubject());
    }

    // Test Case ID: SMP-406
    // Description: Refresh token sống 1 ngày khi không ghi nhớ đăng nhập và 30 ngày khi rememberMe=true.
    @Test
    @DisplayName("generateRefreshToken sống 1 ngày (rememberMe=false) và 30 ngày (rememberMe=true)")
    void refreshTokenLifetimeDependsOnRememberMe() throws Exception {
        JWTClaimsSet shortLived = SignedJWT.parse(jwtService.generateRefreshToken(client(), false).getToken())
                .getJWTClaimsSet();
        JWTClaimsSet longLived = SignedJWT.parse(jwtService.generateRefreshToken(client(), true).getToken())
                .getJWTClaimsSet();

        assertEquals(Duration.ofDays(1).toSeconds(), lifetimeSeconds(shortLived));
        assertEquals(Duration.ofDays(30).toSeconds(), lifetimeSeconds(longLived));
        assertEquals("refresh", shortLived.getStringClaim("tokenType"));
        assertEquals(Boolean.TRUE, longLived.getBooleanClaim("rememberMe"));
    }

    // Test Case ID: SMP-407
    // Description: LoginRequest chỉ chấp nhận mật khẩu dài 6–50 ký tự (biên 5, 6, 50, 51).
    @Test
    @DisplayName("LoginRequest validate độ dài mật khẩu 6–50 ký tự tại các giá trị biên")
    void loginRequestPasswordLengthBoundaries() {
        Validator validator = Validation.buildDefaultValidatorFactory().getValidator();

        assertTrue(passwordViolations(validator, "a".repeat(5)));
        assertFalse(passwordViolations(validator, "a".repeat(6)));
        assertFalse(passwordViolations(validator, "a".repeat(50)));
        assertTrue(passwordViolations(validator, "a".repeat(51)));
    }

    private static boolean passwordViolations(Validator validator, String password) {
        LoginRequest req = new LoginRequest();
        req.setEmail("resident@example.com");
        req.setPassword(password);
        req.setDeviceId("device-1");
        req.setPlatform("android");
        Set<ConstraintViolation<LoginRequest>> violations = validator.validate(req);
        return violations.stream().anyMatch(v -> v.getPropertyPath().toString().equals("password"));
    }
}
