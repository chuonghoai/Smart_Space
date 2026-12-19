package com.vn.smart_space.configuration.auth;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.when;

import java.nio.charset.StandardCharsets;
import java.util.Date;
import java.util.UUID;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.security.oauth2.jwt.JwtException;
import org.springframework.test.util.ReflectionTestUtils;

import com.nimbusds.jose.JWSAlgorithm;
import com.nimbusds.jose.JWSHeader;
import com.nimbusds.jose.crypto.MACSigner;
import com.nimbusds.jwt.JWTClaimsSet;
import com.nimbusds.jwt.SignedJWT;
import com.vn.smart_space.dto.response.IntrospectResponse;
import com.vn.smart_space.service.auth.AuthenticationService;

@ExtendWith(MockitoExtension.class)
class CustomJwtDecoderTest {

    private static final String SIGNER_KEY =
            "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef";

    @Mock
    private AuthenticationService authenticationService;

    private CustomJwtDecoder customJwtDecoder;

    @BeforeEach
    void setUp() {
        customJwtDecoder = new CustomJwtDecoder(authenticationService);
        ReflectionTestUtils.setField(customJwtDecoder, "signerKey", SIGNER_KEY);
    }

    private String signToken(String tokenType) throws Exception {
        JWTClaimsSet claims = new JWTClaimsSet.Builder()
                .subject("user@test.local")
                .issuer("smartspace.vn")
                .issueTime(new Date())
                .expirationTime(new Date(System.currentTimeMillis() + 300_000))
                .jwtID(UUID.randomUUID().toString())
                .claim("userId", "u-1")
                .claim("tokenType", tokenType)
                .build();
        SignedJWT jwt = new SignedJWT(new JWSHeader(JWSAlgorithm.HS512), claims);
        jwt.sign(new MACSigner(SIGNER_KEY.getBytes(StandardCharsets.UTF_8)));
        return jwt.serialize();
    }

    // Test Case ID: SMP-658
    // Description: CustomJwtDecoder ném lỗi khi introspect trả về token không hợp lệ (I-SMP-003).
    @Test
    void decodeThrowsWhenIntrospectInvalid() {
        when(authenticationService.introspect(any()))
                .thenReturn(IntrospectResponse.builder().valid(false).build());

        JwtException ex = assertThrows(JwtException.class, () -> customJwtDecoder.decode("invalid.jwt.token"));
        assertEquals("auth.token.invalid", ex.getMessage());
    }

    // Test Case ID: SMP-659
    // Description: CustomJwtDecoder từ chối refresh token dùng thay access token (I-SMP-003).
    @Test
    void decodeRejectsRefreshTokenUsedAsAccessToken() throws Exception {
        String refreshToken = signToken("refresh");
        when(authenticationService.introspect(any()))
                .thenReturn(IntrospectResponse.builder().valid(true).build());

        JwtException ex = assertThrows(JwtException.class, () -> customJwtDecoder.decode(refreshToken));
        assertEquals("auth.token.invalid", ex.getMessage());
    }

    // Test Case ID: SMP-660
    // Description: CustomJwtDecoder từ chối chuỗi không phải JWT dù introspect hợp lệ (I-SMP-003).
    @Test
    void decodeRejectsMalformedTokenWhenIntrospectPasses() {
        when(authenticationService.introspect(any()))
                .thenReturn(IntrospectResponse.builder().valid(true).build());

        JwtException ex = assertThrows(JwtException.class, () -> customJwtDecoder.decode("not-a-jwt"));
        assertEquals("auth.token.invalid", ex.getMessage());
    }

    // Test Case ID: SMP-661
    // Description: CustomJwtDecoder giải mã thành công access token hợp lệ (I-SMP-003).
    @Test
    void decodeSucceedsForValidAccessToken() throws Exception {
        String accessToken = signToken("access");
        when(authenticationService.introspect(any()))
                .thenReturn(IntrospectResponse.builder().valid(true).build());

        Jwt decoded = customJwtDecoder.decode(accessToken);

        assertEquals("user@test.local", decoded.getSubject());
        assertEquals("u-1", decoded.getClaimAsString("userId"));
        assertEquals("access", decoded.getClaimAsString("tokenType"));
    }
}
