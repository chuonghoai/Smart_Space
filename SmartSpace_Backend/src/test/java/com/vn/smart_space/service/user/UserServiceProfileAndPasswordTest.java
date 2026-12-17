package com.vn.smart_space.service.user;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.time.LocalDate;
import java.util.Optional;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;

import com.vn.smart_space.consts.EGender;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.consts.EUserStatus;
import com.vn.smart_space.dto.request.user.ChangePasswordRequest;
import com.vn.smart_space.dto.request.user.UpdateProfileRequest;
import com.vn.smart_space.dto.response.user.UserResponse;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.mapper.UserMapper;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.ActivityHistoryRepository;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.service.auth.IAuthenticationService;
import com.vn.smart_space.service.jwt.IJwtService;

@ExtendWith(MockitoExtension.class)
class UserServiceProfileAndPasswordTest {

    private static final String USER_ID = "u-client";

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

    @InjectMocks
    UserService userService;

    private User user() {
        User user = User.builder()
                .email("resident@example.com")
                .password("hashed-old")
                .fullName("Nguyen Van A")
                .phone("0900000001")
                .avatarUrl("https://cdn.test/old.png")
                .role(ERole.client)
                .status(EUserStatus.active)
                .build();
        user.setId(USER_ID);
        return user;
    }

    // Test Case ID: SMP-410
    // Description: Cập nhật hồ sơ lưu họ tên, số điện thoại, ngày sinh, giới tính và giữ nguyên ảnh đại diện khi không gửi avatarUrl.
    @Test
    @DisplayName("updateProfile lưu thông tin mới và giữ ảnh đại diện cũ khi avatarUrl bỏ trống")
    void updateProfileSavesNewFieldsAndKeepsAvatarWhenOmitted() {
        User user = user();
        UserResponse mapped = new UserResponse();
        when(userRepository.findById(USER_ID)).thenReturn(Optional.of(user));
        when(userMapper.toUserResponse(user)).thenReturn(mapped);

        UpdateProfileRequest req = new UpdateProfileRequest();
        req.setFullName("Tran Thi B");
        req.setPhone("0911222333");
        req.setDateOfBirth(LocalDate.of(1995, 5, 20));
        req.setGender(EGender.values()[0]);

        UserResponse res = userService.updateProfile(USER_ID, req);

        assertSame(mapped, res);
        assertEquals("Tran Thi B", user.getFullName());
        assertEquals("0911222333", user.getPhone());
        assertEquals(LocalDate.of(1995, 5, 20), user.getDateOfBirth());
        assertEquals(EGender.values()[0], user.getGender());
        assertEquals("https://cdn.test/old.png", user.getAvatarUrl());
        verify(userRepository).save(user);
    }

    // Test Case ID: SMP-411
    // Description: Đổi mật khẩu bị từ chối khi mật khẩu hiện tại sai hoặc mật khẩu xác nhận không khớp, không lưu thay đổi.
    @Test
    @DisplayName("changePassword từ chối mật khẩu hiện tại sai và mật khẩu xác nhận không khớp")
    void changePasswordRejectsWrongCurrentOrMismatchedConfirmation() {
        User user = user();
        when(userRepository.findById(USER_ID)).thenReturn(Optional.of(user));
        when(passwordEncoder.matches("WrongPass1!", "hashed-old")).thenReturn(false);
        when(passwordEncoder.matches("OldPass1!", "hashed-old")).thenReturn(true);

        BadRequestException wrong = assertThrows(BadRequestException.class, () -> userService.changePassword(USER_ID,
                new ChangePasswordRequest("WrongPass1!", "NewPass1!", "NewPass1!")));
        assertEquals("user.password.invalid", wrong.getMessage());

        BadRequestException mismatch = assertThrows(BadRequestException.class, () -> userService.changePassword(USER_ID,
                new ChangePasswordRequest("OldPass1!", "NewPass1!", "Other1!")));
        assertEquals("user.password.not_match", mismatch.getMessage());

        assertEquals("hashed-old", user.getPassword());
        verify(userRepository, never()).save(any());
    }

    // Test Case ID: SMP-412
    // Description: Đổi mật khẩu thành công khi mật khẩu hiện tại đúng: mật khẩu mới được băm rồi lưu.
    @Test
    @DisplayName("changePassword thành công băm mật khẩu mới và lưu người dùng")
    void changePasswordEncodesAndSavesNewPassword() {
        User user = user();
        when(userRepository.findById(USER_ID)).thenReturn(Optional.of(user));
        when(passwordEncoder.matches("OldPass1!", "hashed-old")).thenReturn(true);
        when(passwordEncoder.encode("NewPass1!")).thenReturn("hashed-new");

        userService.changePassword(USER_ID, new ChangePasswordRequest("OldPass1!", "NewPass1!", "NewPass1!"));

        assertEquals("hashed-new", user.getPassword());
        verify(userRepository).save(user);
    }
}
