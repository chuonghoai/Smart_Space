package com.vn.smart_space.service.user;

import com.vn.smart_space.repository.ActivityHistoryRepository;

import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import com.vn.smart_space.consts.ERegistrationStatus;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.consts.EUserStatus;
import com.vn.smart_space.dto.TokenPayload;
import com.vn.smart_space.dto.request.auth.DevCreateAccountRequest;
import com.vn.smart_space.dto.request.auth.RegisterRequest;
import com.vn.smart_space.dto.request.auth.ResetPasswordRequest;
import com.vn.smart_space.dto.request.user.ChangePasswordRequest;
import com.vn.smart_space.dto.request.user.UpdateProfileRequest;
import com.vn.smart_space.dto.response.auth.LoginResponse;
import com.vn.smart_space.dto.response.user.UserResponse;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.mapper.UserMapper;
import com.vn.smart_space.model.ActivityHistory;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.service.auth.IAuthenticationService;
import com.vn.smart_space.service.jwt.IJwtService;

import lombok.RequiredArgsConstructor;

@Service
@RequiredArgsConstructor
public class UserService implements IUserService {

    private final IAuthenticationService authenticationService;
    private final IJwtService jwtService;

    private final UserRepository userRepository;
    private final ActivityHistoryRepository activityHistoryRepository;
    private final PasswordEncoder passwordEncoder;

    private final StringRedisTemplate stringRedisTemplate;

    private final UserMapper userMapper;

    // Create New User
    @Override
    @Transactional
    public LoginResponse createUser(RegisterRequest request) {

        // Luồng đăng ký public chỉ dành cho client; admin/staff do quản trị viên cấp
        authenticationService.assertSelfRegistrableRole(request.getRole());

        if (userRepository.existsByEmailAndRole(request.getEmail(), request.getRole())) {
            throw new BadRequestException("auth.email.exists");
        }

        if (!request.getPassword().equals(request.getConfirmPassword())) {
            throw new BadRequestException("user.password.not_match");
        }

        // Check OTP is verified (defer deletion until DB transaction commits so rollback doesn't lose verification)
        String verifiedKey = "otp_verified:register:" + request.getEmail() + ":" + request.getRole().name();
        String verified = stringRedisTemplate.opsForValue().get(verifiedKey);
        if (!"true".equals(verified)) {
            throw new BadRequestException("auth.email.unverified");
        }

        // Create Default Avatar
        String emailPrefix = request.getEmail().split("@")[0];

        String nameAvatar = emailPrefix.length() >= 2
                ? emailPrefix.substring(0, 2).toUpperCase()
                : emailPrefix.toUpperCase();
        String defaultAvatar = "https://ui-avatars.com/api/?name=" + nameAvatar
                + "&background=6366f1&color=fff&size=200&bold=true&font-size=0.4";

        User user = User.builder()
                .email(request.getEmail())
                .password(passwordEncoder.encode(request.getPassword()))
                .role(request.getRole())
                .status(EUserStatus.active)
                .fullName(emailPrefix)
                .avatarUrl(defaultAvatar)
                .language(request.getLanguage() != null ? request.getLanguage() : "vi")
                .build();

        user = userRepository.save(user);
        
        String actorName = (user.getFullName() != null && !user.getFullName().trim().isEmpty())
                ? user.getFullName().trim()
                : (user.getEmail() != null && !user.getEmail().trim().isEmpty() ? user.getEmail().trim() : "Người dùng");
        String i18nKey = "activity.user.registered|" + actorName;

        ActivityHistory activity = ActivityHistory.builder()
            .actor(user)
            .i18nKey(i18nKey)
            .targetId(user.getId())
            .build();
        activityHistoryRepository.save(activity);
        deleteRedisKeyAfterCommit(verifiedKey);

        // Login
        TokenPayload accessToken = jwtService.generateAccessToken(user, request.getDeviceId());

        boolean rememberMe = Boolean.TRUE.equals(request.getRememberMe());
        TokenPayload refreshToken = jwtService.generateRefreshToken(user, rememberMe);

        authenticationService.saveRefreshTokenToRedis(
                user.getId(), refreshToken,
                request.getDeviceId(),
                request.getDeviceName(),
                request.getPlatform(),
                request.getIpAddress());

        return LoginResponse.builder()
                .accessToken(accessToken.getToken())
                .refreshToken(refreshToken.getToken())
                .registrationStatus(ERegistrationStatus.incomplete)
                .user(userMapper.toUserResponse(user))
                .build();

    }

    @Override
    public User findUserById(String id) {
        return userRepository.findById(id).orElseThrow(() -> new BadRequestException("user.not_found"));
    }

    @Override
    public User findUserByEmailAndRole(String email, ERole role) {
        return userRepository.findByEmailAndRole(email, role)
                .orElseThrow(() -> new BadRequestException("user.not_found"));
    }

    @Override
    public UserResponse getMe(String userId) {
        User user = findUserById(userId);
        return userMapper.toUserResponse(user);
    }

    @Override
    @Transactional
    public void resetPassword(ResetPasswordRequest request) {

        if (!request.getNewPassword().equals(request.getConfirmPassword())) {
            throw new BadRequestException("user.password.not_match");
        }

        User user = findUserByEmailAndRole(request.getEmail(), request.getRole());

        String otpKey = "otp:forgot_password:" + request.getEmail();
        authenticationService.verifyOtpForgotPassword(otpKey, request.getOtp());

        user.setPassword(passwordEncoder.encode(request.getNewPassword()));
        userRepository.save(user);

    }

    // Update Profile
    @Override
    @Transactional
    public UserResponse updateProfile(String userId, UpdateProfileRequest request) {
        User user = findUserById(userId);

        user.setFullName(request.getFullName());
        user.setPhone(request.getPhone());
        if (request.getAvatarUrl() != null) {
            user.setAvatarUrl(request.getAvatarUrl());
        }
        if (request.getDateOfBirth() != null) {
            user.setDateOfBirth(request.getDateOfBirth());
        }
        if (request.getGender() != null) {
            user.setGender(request.getGender());
        }

        userRepository.save(user);
        return userMapper.toUserResponse(user);
    }

    // Dev API: Create user directly
    @Override
    @Transactional
    public void devCreateAccount(DevCreateAccountRequest request) {
        ERole role;
        try {
            role = ERole.valueOf(request.getRole().toLowerCase());
        } catch (IllegalArgumentException e) {
            throw new BadRequestException("auth.role.invalid");
        }

        if (userRepository.existsByEmailAndRole(request.getEmail(), role)) {
            throw new BadRequestException("auth.email.exists");
        }

        String emailPrefix = request.getEmail().split("@")[0];

        String nameAvatar = emailPrefix.length() >= 2
                ? emailPrefix.substring(0, 2).toUpperCase()
                : emailPrefix.toUpperCase();
        String defaultAvatar = "https://ui-avatars.com/api/?name=" + nameAvatar
                + "&background=6366f1&color=fff&size=200&bold=true&font-size=0.4";

        User user = User.builder()
                .email(request.getEmail())
                .password(passwordEncoder.encode(request.getPassword()))
                .role(role)
                .status(EUserStatus.active)
                .fullName(emailPrefix)
                .avatarUrl(defaultAvatar)
                .build();

        userRepository.save(user);
    }

    @Override
    public void changePassword(String userId, ChangePasswordRequest request) {

        User user = findUserById(userId);
        if (!passwordEncoder.matches(request.currentPassword(), user.getPassword())) {
            throw new BadRequestException("user.password.invalid");
        }

        if (!request.newPassword().equals(request.confirmPassword())) {
            throw new BadRequestException("user.password.not_match");
        }

        user.setPassword(passwordEncoder.encode(request.newPassword()));
        userRepository.save(user);

    }

    @Override
    @Transactional
    public void updateLanguage(String userId, String language) {
        User user = findUserById(userId);
        if (language != null && !language.isBlank()) {
            user.setLanguage(language);
            userRepository.save(user);
            // Cập nhật lại cache trong Redis
            String redisKey = "user_language:" + userId;
            stringRedisTemplate.opsForValue().set(redisKey, language);
        }
    }

    private void deleteRedisKeyAfterCommit(String key) {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    stringRedisTemplate.delete(key);
                }
            });
        } else {
            stringRedisTemplate.delete(key);
        }
    }

}
