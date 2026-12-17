package com.vn.smart_space.service.user;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.argThat;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import java.util.Date;
import java.util.Optional;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;
import org.springframework.security.crypto.password.PasswordEncoder;

import com.vn.smart_space.consts.ERegistrationStatus;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.consts.EUserStatus;
import com.vn.smart_space.dto.TokenPayload;
import com.vn.smart_space.dto.request.auth.RegisterRequest;
import com.vn.smart_space.dto.request.auth.ResetPasswordRequest;
import com.vn.smart_space.dto.response.auth.LoginResponse;
import com.vn.smart_space.dto.response.user.UserResponse;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.mapper.UserMapper;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.ActivityHistoryRepository;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.service.auth.IAuthenticationService;
import com.vn.smart_space.service.jwt.IJwtService;

@ExtendWith(MockitoExtension.class)
class UserServiceOtpAndResetPasswordTest {

    private static final String EMAIL = "resident@example.com";

    @Mock
    IAuthenticationService authenticationService;
    @Mock
    IJwtService jwtService;
    @Mock
    UserRepository userRepository;
    @Mock
    ActivityHistoryRepository activityHistoryRepository;
    @Mock
    PasswordEncoder passwordEncoder;
    @Mock
    StringRedisTemplate stringRedisTemplate;
    @Mock
    UserMapper userMapper;
    @Mock
    ValueOperations<String, String> valueOperations;

    @InjectMocks
    UserService userService;

    private RegisterRequest buildRegisterRequest(String password, String confirmPassword) {
        RegisterRequest req = new RegisterRequest();
        req.setEmail(EMAIL);
        req.setRole(ERole.client);
        req.setPassword(password);
        req.setConfirmPassword(confirmPassword);
        req.setDeviceId("device-reg-1");
        req.setDeviceName("Pixel 8");
        req.setPlatform("android");
        req.setIpAddress("127.0.0.1");
        req.setRememberMe(false);
        return req;
    }

    // Test Case ID: SMP-383
    // Description: Từ chối createUser khi email chưa có cờ otp_verified trong Redis và không lưu user hay cấp token.
    @Test
    @DisplayName("createUser khi email chưa xác thực OTP -> ném auth.email.unverified")
    void createUser_unverifiedEmail_throwsWithoutSaving() {
        RegisterRequest req = buildRegisterRequest("Secret123!", "Secret123!");
        when(userRepository.existsByEmailAndRole(EMAIL, ERole.client)).thenReturn(false);
        when(stringRedisTemplate.opsForValue()).thenReturn(valueOperations);
        when(valueOperations.get("otp_verified:register:" + EMAIL + ":client")).thenReturn(null);

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> userService.createUser(req));

        assertEquals("auth.email.unverified", ex.getMessage());
        verify(userRepository, never()).save(any());
        verifyNoInteractions(jwtService);
    }

    // Test Case ID: SMP-384
    // Description: Từ chối createUser khi password và confirmPassword không khớp trước khi đọc cờ OTP từ Redis.
    @Test
    @DisplayName("createUser khi mật khẩu không khớp -> ném user.password.not_match trước khi kiểm Redis")
    void createUser_passwordMismatch_throwsBeforeCheckingRedis() {
        RegisterRequest req = buildRegisterRequest("Secret123!", "Different123!");
        when(userRepository.existsByEmailAndRole(EMAIL, ERole.client)).thenReturn(false);

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> userService.createUser(req));

        assertEquals("user.password.not_match", ex.getMessage());
        verifyNoInteractions(stringRedisTemplate, jwtService);
    }

    // Test Case ID: SMP-385
    // Description: Hoàn tất createUser khi email đã xác thực OTP: xóa cờ verified, lưu User active, ghi ActivityHistory, lưu phiên Redis và trả về LoginResponse.
    @Test
    @DisplayName("createUser khi đã xác thực OTP -> lưu User, lưu Redis session và cấp token")
    void createUser_verifiedClient_savesUserActivityAndReturnsTokens() {
        RegisterRequest req = buildRegisterRequest("Secret123!", "Secret123!");
        String verifiedKey = "otp_verified:register:" + EMAIL + ":client";
        when(userRepository.existsByEmailAndRole(EMAIL, ERole.client)).thenReturn(false);
        when(stringRedisTemplate.opsForValue()).thenReturn(valueOperations);
        when(valueOperations.get(verifiedKey)).thenReturn("true");
        when(passwordEncoder.encode("Secret123!")).thenReturn("encoded-pass");
        when(userRepository.save(any(User.class))).thenAnswer(inv -> {
            User u = inv.getArgument(0);
            u.setId("u-new");
            return u;
        });

        TokenPayload accessPayload = TokenPayload.builder()
                .token("access-jwt")
                .expiryTime(new Date(System.currentTimeMillis() + 60_000))
                .build();
        TokenPayload refreshPayload = TokenPayload.builder()
                .token("refresh-jwt")
                .expiryTime(new Date(System.currentTimeMillis() + 3600_000))
                .build();
        when(jwtService.generateAccessToken(any(User.class), eq("device-reg-1"))).thenReturn(accessPayload);
        when(jwtService.generateRefreshToken(any(User.class), eq(false))).thenReturn(refreshPayload);
        when(userMapper.toUserResponse(any(User.class))).thenReturn(UserResponse.builder().id("u-new").email(EMAIL).build());

        LoginResponse response = userService.createUser(req);

        verify(stringRedisTemplate).delete(verifiedKey);
        verify(userRepository).save(argThat(u ->
                u.getStatus() == EUserStatus.active
                        && u.getRole() == ERole.client
                        && "vi".equals(u.getLanguage())
                        && "encoded-pass".equals(u.getPassword())));
        verify(activityHistoryRepository).save(any());
        verify(authenticationService).saveRefreshTokenToRedis(
                "u-new", refreshPayload, "device-reg-1", "Pixel 8", "android", "127.0.0.1");
        assertNotNull(response);
        assertEquals("access-jwt", response.getAccessToken());
        assertEquals("refresh-jwt", response.getRefreshToken());
        assertEquals(ERegistrationStatus.incomplete, response.getRegistrationStatus());
    }

    // Test Case ID: SMP-386
    // Description: Thực hiện resetPassword thành công khi OTP hợp lệ: xác thực OTP quên mật khẩu, mã hóa mật khẩu mới và lưu User.
    @Test
    @DisplayName("resetPassword với OTP hợp lệ -> xác thực OTP, mã hóa mật khẩu mới và lưu User")
    void resetPassword_validOtp_encodesAndSavesNewPassword() {
        User existing = User.builder().email(EMAIL).role(ERole.client).password("old-hash").build();
        existing.setId("u-1");
        ResetPasswordRequest req = new ResetPasswordRequest();
        req.setEmail(EMAIL);
        req.setRole(ERole.client);
        req.setOtp("654321");
        req.setNewPassword("NewPass123!");
        req.setConfirmPassword("NewPass123!");

        when(userRepository.findByEmailAndRole(EMAIL, ERole.client)).thenReturn(Optional.of(existing));
        when(passwordEncoder.encode("NewPass123!")).thenReturn("new-hash");

        userService.resetPassword(req);

        verify(authenticationService).verifyOtpForgotPassword("otp:forgot_password:" + EMAIL, "654321");
        assertEquals("new-hash", existing.getPassword());
        verify(userRepository).save(existing);
    }

    // Test Case ID: SMP-387
    // Description: Từ chối resetPassword khi newPassword và confirmPassword không khớp trước khi truy vấn DB hoặc xác thực OTP.
    @Test
    @DisplayName("resetPassword khi mật khẩu không khớp -> ném user.password.not_match")
    void resetPassword_passwordMismatch_throwsWithoutQueryingUserOrOtp() {
        ResetPasswordRequest req = new ResetPasswordRequest();
        req.setEmail(EMAIL);
        req.setRole(ERole.client);
        req.setOtp("654321");
        req.setNewPassword("NewPass123!");
        req.setConfirmPassword("OtherPass123!");

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> userService.resetPassword(req));

        assertEquals("user.password.not_match", ex.getMessage());
        verifyNoInteractions(userRepository, authenticationService);
    }

    // Test Case ID: SMP-388
    // Description: Từ chối resetPassword khi không tìm thấy tài khoản theo email và role mà không gọi xác thực OTP.
    @Test
    @DisplayName("resetPassword khi tài khoản không tồn tại -> ném user.not_found")
    void resetPassword_userNotFound_throwsWithoutVerifyingOtp() {
        ResetPasswordRequest req = new ResetPasswordRequest();
        req.setEmail(EMAIL);
        req.setRole(ERole.client);
        req.setOtp("654321");
        req.setNewPassword("NewPass123!");
        req.setConfirmPassword("NewPass123!");
        when(userRepository.findByEmailAndRole(EMAIL, ERole.client)).thenReturn(Optional.empty());

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> userService.resetPassword(req));

        assertEquals("user.not_found", ex.getMessage());
        verifyNoInteractions(authenticationService);
        verify(userRepository, never()).save(any());
    }
}
