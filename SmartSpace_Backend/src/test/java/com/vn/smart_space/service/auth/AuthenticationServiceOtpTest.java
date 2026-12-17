package com.vn.smart_space.service.auth;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.anyMap;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import java.time.Duration;
import java.util.Map;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.data.redis.core.HashOperations;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;
import org.springframework.security.crypto.password.PasswordEncoder;

import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.mapper.UserMapper;
import com.vn.smart_space.repository.DeviceTokenRepository;
import com.vn.smart_space.repository.InvalidatedTokenRepository;
import com.vn.smart_space.repository.RefreshTokenSessionRepository;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.service.jwt.IJwtService;
import com.vn.smart_space.service.mail.IMailService;

@ExtendWith(MockitoExtension.class)
class AuthenticationServiceOtpTest {

    private static final String EMAIL = "resident@example.com";

    @Mock
    UserRepository userRepository;
    @Mock
    InvalidatedTokenRepository invalidatedTokenRepository;
    @Mock
    RefreshTokenSessionRepository sessionRepository;
    @Mock
    DeviceTokenRepository deviceTokenRepository;
    @Mock
    ApplicationEventPublisher eventPublisher;
    @Mock
    IJwtService jwtService;
    @Mock
    IMailService mailService;
    @Mock
    PasswordEncoder passwordEncoder;
    @Mock
    StringRedisTemplate stringRedisTemplate;
    @Mock
    UserMapper userMapper;
    @Mock
    ValueOperations<String, String> valueOperations;
    @Mock
    HashOperations<String, Object, Object> hashOperations;

    @InjectMocks
    AuthenticationService authenticationService;

    // Test Case ID: SMP-374
    // Description: Từ chối sendOtpRegister khi email với vai trò client đã tồn tại và không chạm Redis/Mail.
    @Test
    @DisplayName("sendOtpRegister khi email đã tồn tại -> ném auth.email.exists và không gửi mail")
    void sendOtpRegister_existingEmail_throwsAndSkipsRedisAndMail() {
        when(userRepository.existsByEmailAndRole(EMAIL, ERole.client)).thenReturn(true);

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> authenticationService.sendOtpRegister(EMAIL, ERole.client));

        assertEquals("auth.email.exists", ex.getMessage());
        verifyNoInteractions(stringRedisTemplate, mailService);
    }

    // Test Case ID: SMP-375
    // Description: Từ chối sendOtpRegister khi khóa cooldown Redis còn hiệu lực và không gửi lại email OTP.
    @Test
    @DisplayName("sendOtpRegister trong thời gian cooldown -> ném auth.otp.wait và không gửi mail")
    void sendOtpRegister_duringCooldown_throwsWaitAndSkipsMail() {
        when(userRepository.existsByEmailAndRole(EMAIL, ERole.client)).thenReturn(false);
        when(stringRedisTemplate.hasKey("cooldown:otp:" + EMAIL + ":client")).thenReturn(true);

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> authenticationService.sendOtpRegister(EMAIL, ERole.client));

        assertEquals("auth.otp.wait", ex.getMessage());
        verifyNoInteractions(mailService);
    }

    // Test Case ID: SMP-376
    // Description: Xác minh verifyOtpRegister với OTP hợp lệ xóa otpKey và lưu cờ otp_verified trong Redis (TTL 10 phút).
    @Test
    @DisplayName("verifyOtpRegister với OTP đúng -> xóa otpKey và lưu otp_verified TTL 10 phút")
    void verifyOtpRegister_validOtp_deletesOtpAndSetsVerifiedFlag() {
        String otpKey = "otp:register:" + EMAIL + ":client";
        String verifiedKey = "otp_verified:register:" + EMAIL + ":client";
        when(stringRedisTemplate.hasKey(otpKey)).thenReturn(true);
        when(stringRedisTemplate.<Object, Object>opsForHash()).thenReturn(hashOperations);
        when(hashOperations.entries(otpKey)).thenReturn(Map.of("otp", "123456", "attempts", "0"));
        when(stringRedisTemplate.opsForValue()).thenReturn(valueOperations);

        authenticationService.verifyOtpRegister(EMAIL, "123456", ERole.client);

        verify(stringRedisTemplate).delete(otpKey);
        verify(valueOperations).set(verifiedKey, "true", Duration.ofMinutes(10));
    }

    // Test Case ID: SMP-377
    // Description: Từ chối verifyOtpRegister khi mã OTP không tồn tại hoặc đã hết hạn trong Redis.
    @Test
    @DisplayName("verifyOtpRegister khi OTP không tồn tại -> ném auth.otp.invalid")
    void verifyOtpRegister_missingOtp_throwsInvalid() {
        String otpKey = "otp:register:" + EMAIL + ":client";
        when(stringRedisTemplate.hasKey(otpKey)).thenReturn(false);

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> authenticationService.verifyOtpRegister(EMAIL, "123456", ERole.client));

        assertEquals("auth.otp.invalid", ex.getMessage());
    }

    // Test Case ID: SMP-378
    // Description: Xác minh verifyOtpRegister nhập sai OTP dưới 5 lần tăng bộ đếm attempts và giữ nguyên otpKey.
    @Test
    @DisplayName("verifyOtpRegister sai OTP dưới 5 lần -> tăng attempts và ném auth.otp.incorrect")
    void verifyOtpRegister_wrongOtpUnderLimit_incrementsAttempts() {
        String otpKey = "otp:register:" + EMAIL + ":client";
        when(stringRedisTemplate.hasKey(otpKey)).thenReturn(true);
        when(stringRedisTemplate.<Object, Object>opsForHash()).thenReturn(hashOperations);
        when(hashOperations.entries(otpKey)).thenReturn(Map.of("otp", "123456", "attempts", "1"));
        when(hashOperations.increment(otpKey, "attempts", 1L)).thenReturn(2L);

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> authenticationService.verifyOtpRegister(EMAIL, "999999", ERole.client));

        assertEquals("auth.otp.incorrect", ex.getMessage());
        verify(hashOperations).increment(otpKey, "attempts", 1L);
        verify(stringRedisTemplate, never()).delete(otpKey);
    }

    // Test Case ID: SMP-379
    // Description: Xác minh verifyOtpRegister nhập sai OTP chạm ngưỡng 5 lần xóa otpKey khỏi Redis và chặn tiếp tục thử.
    @Test
    @DisplayName("verifyOtpRegister sai OTP lần thứ 5 -> xóa otpKey và ném auth.otp.limit_exceeded")
    void verifyOtpRegister_wrongOtpReachesLimit_deletesOtpKey() {
        String otpKey = "otp:register:" + EMAIL + ":client";
        when(stringRedisTemplate.hasKey(otpKey)).thenReturn(true);
        when(stringRedisTemplate.<Object, Object>opsForHash()).thenReturn(hashOperations);
        when(hashOperations.entries(otpKey)).thenReturn(Map.of("otp", "123456", "attempts", "4"));
        when(hashOperations.increment(otpKey, "attempts", 1L)).thenReturn(5L);

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> authenticationService.verifyOtpRegister(EMAIL, "999999", ERole.client));

        assertEquals("auth.otp.limit_exceeded", ex.getMessage());
        verify(stringRedisTemplate).delete(otpKey);
    }

    // Test Case ID: SMP-380
    // Description: Xác minh sendOtpForgotPassword lưu OTP kèm TTL 5 phút, đặt cooldown 60 giây và gửi email OTP.
    @Test
    @DisplayName("sendOtpForgotPassword hợp lệ -> lưu OTP 5 phút, cooldown 60s và gửi email")
    void sendOtpForgotPassword_validEmail_savesOtpWithTtlCooldownAndSendsMail() {
        String otpKey = "otp:forgot_password:" + EMAIL;
        String cooldownKey = "cooldown:otp_forgot:" + EMAIL;
        when(stringRedisTemplate.hasKey(cooldownKey)).thenReturn(false);
        when(stringRedisTemplate.<Object, Object>opsForHash()).thenReturn(hashOperations);
        when(stringRedisTemplate.opsForValue()).thenReturn(valueOperations);

        authenticationService.sendOtpForgotPassword(EMAIL);

        verify(hashOperations).putAll(eq(otpKey), anyMap());
        verify(stringRedisTemplate).expire(otpKey, Duration.ofMinutes(5));
        verify(valueOperations).set(cooldownKey, "1", Duration.ofSeconds(60));
        verify(mailService).sendOtpEmail(eq(EMAIL), anyString());
    }

    // Test Case ID: SMP-585
    // Description: Gửi OTP đăng ký cho email client chưa tồn tại lưu OTP với TTL 5 phút, đặt cooldown gửi lại 60 giây và gửi email OTP.
    @Test
    @DisplayName("sendOtpRegister hợp lệ -> lưu OTP 5 phút, cooldown 60s và gửi email")
    void sendOtpRegister_newEmail_savesOtpWithTtlCooldownAndSendsMail() {
        String otpKey = "otp:register:" + EMAIL + ":client";
        String cooldownKey = "cooldown:otp:" + EMAIL + ":client";
        when(userRepository.existsByEmailAndRole(EMAIL, ERole.client)).thenReturn(false);
        when(stringRedisTemplate.hasKey(cooldownKey)).thenReturn(false);
        when(stringRedisTemplate.<Object, Object>opsForHash()).thenReturn(hashOperations);
        when(stringRedisTemplate.opsForValue()).thenReturn(valueOperations);

        authenticationService.sendOtpRegister(EMAIL, ERole.client);

        verify(hashOperations).putAll(eq(otpKey), anyMap());
        verify(stringRedisTemplate).expire(otpKey, Duration.ofMinutes(5));
        verify(valueOperations).set(cooldownKey, "1", Duration.ofSeconds(60));
        verify(mailService).sendOtpEmail(eq(EMAIL), anyString());
    }

    // Test Case ID: SMP-381
    // Description: Từ chối sendOtpForgotPassword khi khóa cooldown Redis còn hiệu lực và không gửi email OTP.
    @Test
    @DisplayName("sendOtpForgotPassword đang cooldown -> ném auth.otp.wait và không gửi mail")
    void sendOtpForgotPassword_duringCooldown_throwsWaitAndSkipsMail() {
        when(stringRedisTemplate.hasKey("cooldown:otp_forgot:" + EMAIL)).thenReturn(true);

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> authenticationService.sendOtpForgotPassword(EMAIL));

        assertEquals("auth.otp.wait", ex.getMessage());
        verifyNoInteractions(mailService);
    }

    // Test Case ID: SMP-382
    // Description: Xác minh verifyOtpForgotPassword với OTP khớp xóa khóa otp:forgot_password khỏi Redis.
    @Test
    @DisplayName("verifyOtpForgotPassword với OTP đúng -> xóa otpKey khỏi Redis")
    void verifyOtpForgotPassword_validOtp_deletesOtpKey() {
        String otpKey = "otp:forgot_password:" + EMAIL;
        when(stringRedisTemplate.hasKey(otpKey)).thenReturn(true);
        when(stringRedisTemplate.<Object, Object>opsForHash()).thenReturn(hashOperations);
        when(hashOperations.entries(otpKey)).thenReturn(Map.of("otp", "654321", "attempts", "0"));

        authenticationService.verifyOtpForgotPassword(otpKey, "654321");

        verify(stringRedisTemplate).delete(otpKey);
    }
}
