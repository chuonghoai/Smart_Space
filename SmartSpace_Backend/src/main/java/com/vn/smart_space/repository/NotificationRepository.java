package com.vn.smart_space.repository;

import java.util.List;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import com.vn.smart_space.model.Notification;

public interface NotificationRepository extends JpaRepository<Notification, String> {

    @Query("SELECT COUNT(n) FROM Notification n WHERE n.user.id = :userId AND n.isRead = false")
    long countUnreadPersonalNotifications(@Param("userId") String userId);

    @Query("SELECT COUNT(n) FROM Notification n WHERE n.user IS NULL")
    long countTotalBroadcastNotifications();

    @Query("SELECT n FROM Notification n WHERE n.user.id = :userId OR n.user IS NULL ORDER BY n.createdAt DESC")
    Page<Notification> findByUserIdOrUserIsNullOrderByCreatedAtDesc(@Param("userId") String userId, Pageable pageable);

    // Bộ lọc "Chưa đọc": chỉ thông báo cá nhân — trạng thái đọc của broadcast (user null) không theo từng
    // người nên không lọc được; khớp với cách đếm badge ở countUnreadPersonalNotifications.
    @Query(value = "SELECT n FROM Notification n WHERE n.user.id = :userId AND n.isRead = false " +
            "ORDER BY n.createdAt DESC, n.id DESC",
            countQuery = "SELECT COUNT(n) FROM Notification n WHERE n.user.id = :userId AND n.isRead = false")
    Page<Notification> findUnreadPersonalByUserId(@Param("userId") String userId,
            Pageable pageable);

    List<Notification> findByUserIdAndIsReadFalse(String userId);
}
