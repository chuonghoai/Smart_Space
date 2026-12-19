package com.vn.smart_space.service.device;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import java.lang.reflect.Method;
import java.util.Optional;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InOrder;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.transaction.annotation.Transactional;

import com.vn.smart_space.dto.request.device.RegisterFcmTokenRequest;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.model.DeviceToken;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.DeviceTokenRepository;
import com.vn.smart_space.repository.UserRepository;

@ExtendWith(MockitoExtension.class)
class DeviceServiceTest {

    @Mock
    private UserRepository userRepository;
    @Mock
    private DeviceTokenRepository deviceTokenRepository;

    @InjectMocks
    private DeviceService deviceService;

    private User makeUser(String id) {
        User user = new User();
        user.setId(id);
        return user;
    }

    // Test Case ID: SMP-680
    // Description: Đăng ký FCM token xóa ánh xạ của người dùng khác trước khi lưu cho người dùng hiện tại (I-SMP-007).
    @Test
    void registerFcmTokenRemovesOtherUsersMappingsBeforeSavingForCurrentUser() {
        User userB = makeUser("user-b");
        RegisterFcmTokenRequest request = new RegisterFcmTokenRequest("shared-fcm-token", "android", "Pixel 8");

        when(userRepository.findById("user-b")).thenReturn(Optional.of(userB));
        when(deviceTokenRepository.findByUserIdAndFcmToken("user-b", "shared-fcm-token"))
                .thenReturn(Optional.empty());

        deviceService.registerFcmToken("user-b", "dev-b", request);

        InOrder inOrder = inOrder(deviceTokenRepository);
        inOrder.verify(deviceTokenRepository).deleteByFcmTokenAndUserIdNot("shared-fcm-token", "user-b");
        inOrder.verify(deviceTokenRepository).findByUserIdAndFcmToken("user-b", "shared-fcm-token");
        inOrder.verify(deviceTokenRepository).save(any(DeviceToken.class));
    }

    // Test Case ID: SMP-681
    // Description: Đăng ký lại FCM token đã có cập nhật thông tin thiết bị (I-SMP-007).
    @Test
    void registerFcmTokenUpdatesExistingTokenMetadata() {
        User userA = makeUser("user-a");
        DeviceToken existing = DeviceToken.builder()
                .user(userA)
                .fcmToken("tok-1")
                .platform("android")
                .deviceName("Old Phone")
                .deviceId("old-dev")
                .build();
        RegisterFcmTokenRequest request = new RegisterFcmTokenRequest("tok-1", "ios", "iPhone 15");

        when(userRepository.findById("user-a")).thenReturn(Optional.of(userA));
        when(deviceTokenRepository.findByUserIdAndFcmToken("user-a", "tok-1")).thenReturn(Optional.of(existing));

        deviceService.registerFcmToken("user-a", "new-dev", request);

        assertEquals("ios", existing.getPlatform());
        assertEquals("iPhone 15", existing.getDeviceName());
        assertEquals("new-dev", existing.getDeviceId());
        assertNotNull(existing.getLastUsedAt());
        verify(deviceTokenRepository).save(existing);
    }

    // Test Case ID: SMP-682
    // Description: Đăng ký FCM token với người dùng không tồn tại ném lỗi và không đụng bảng token (I-SMP-007).
    @Test
    void registerFcmTokenThrowsWhenUserMissingWithoutDeletingOrSavingTokens() {
        RegisterFcmTokenRequest request = new RegisterFcmTokenRequest("tok-1", "web", "Chrome");
        when(userRepository.findById("missing-user")).thenReturn(Optional.empty());

        assertThrows(BadRequestException.class,
                () -> deviceService.registerFcmToken("missing-user", "dev-1", request));

        verifyNoInteractions(deviceTokenRepository);
    }

    // Test Case ID: SMP-683
    // Description: Xóa FCM token chỉ xóa đúng token của người dùng đang gọi (I-SMP-007).
    @Test
    void clearFcmTokenDeletesStrictlyForCallingUserId() {
        deviceService.clearFcmToken("user-a", "tok-1");

        verify(deviceTokenRepository).deleteByUserIdAndFcmToken("user-a", "tok-1");
        verifyNoMoreInteractions(deviceTokenRepository);
    }

    // Test Case ID: SMP-684
    // Description: Phương thức đăng ký và xóa FCM token có @Transactional (I-SMP-007).
    @Test
    void registerAndClearMethodsAreTransactional() throws NoSuchMethodException {
        Method registerMethod = DeviceService.class.getMethod(
                "registerFcmToken", String.class, String.class, RegisterFcmTokenRequest.class);
        Method clearMethod = DeviceService.class.getMethod("clearFcmToken", String.class, String.class);

        assertNotNull(registerMethod.getAnnotation(Transactional.class));
        assertNotNull(clearMethod.getAnnotation(Transactional.class));
    }
}
