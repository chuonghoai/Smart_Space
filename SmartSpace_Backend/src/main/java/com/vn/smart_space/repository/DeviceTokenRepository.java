package com.vn.smart_space.repository;

import java.util.Collection;
import java.util.List;
import java.util.Optional;

import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import com.vn.smart_space.model.DeviceToken;

@Repository
public interface DeviceTokenRepository extends JpaRepository<DeviceToken, String> {

    // Get all device token's user
    List<DeviceToken> findAllByUserId(String userId);

    // Find token
    Optional<DeviceToken> findByUserIdAndFcmToken(String userId, String fcmToken);

    // Delete when Logout (scoped strictly to caller's userId)
    @Modifying
    @Query("DELETE FROM DeviceToken dt WHERE dt.user.id = :userId AND dt.fcmToken = :fcmToken")
    void deleteByUserIdAndFcmToken(@Param("userId") String userId, @Param("fcmToken") String fcmToken);

    // Reassign shared device token cleanly across account switches on the same device
    @Modifying
    @Query("DELETE FROM DeviceToken dt WHERE dt.fcmToken = :fcmToken AND dt.user.id <> :userId")
    void deleteByFcmTokenAndUserIdNot(@Param("fcmToken") String fcmToken, @Param("userId") String userId);

    // Get fcmToken strings for multicast
    @Query("SELECT dt.fcmToken FROM DeviceToken dt WHERE dt.user.id = :userId")
    List<String> findFcmTokensByUserId(@Param("userId") String userId);

    // Thiết bị bị đăng xuất (tự đăng xuất hoặc bị đăng xuất từ xa) → không nhận push nữa
    @Modifying
    @Query("DELETE FROM DeviceToken dt WHERE dt.user.id = :userId AND dt.deviceId IN :deviceIds")
    int deleteByUserIdAndDeviceIdIn(@Param("userId") String userId,
            @Param("deviceIds") Collection<String> deviceIds);
}

