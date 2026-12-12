package com.vn.smart_space.repository;

import java.time.LocalDateTime;
import java.util.Collection;
import java.util.List;
import java.util.Optional;

import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.EntityGraph;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import com.vn.smart_space.consts.ESosStatus;
import com.vn.smart_space.consts.ESosVerificationStatus;
import com.vn.smart_space.consts.EUserStatus;
import com.vn.smart_space.model.SosAlert;

import jakarta.persistence.LockModeType;

@Repository
public interface SosAlertRepository extends JpaRepository<SosAlert, String> {

    @Query("SELECT s FROM SosAlert s JOIN FETCH s.user "
            + "LEFT JOIN FETCH s.acknowledgedBy LEFT JOIN FETCH s.resolvedBy LEFT JOIN FETCH s.verifiedBy "
            + "WHERE s.user.id = :userId AND s.status IN :statuses ORDER BY s.createdAt DESC")
    List<SosAlert> findByUserAndStatuses(@Param("userId") String userId,
            @Param("statuses") Collection<ESosStatus> statuses);

    @Query("SELECT s FROM SosAlert s JOIN FETCH s.user "
            + "LEFT JOIN FETCH s.acknowledgedBy LEFT JOIN FETCH s.resolvedBy LEFT JOIN FETCH s.verifiedBy "
            + "WHERE s.id = :id")
    Optional<SosAlert> findDetail(@Param("id") String id);

    @EntityGraph(attributePaths = { "user", "acknowledgedBy", "resolvedBy", "verifiedBy" })
    Page<SosAlert> findByStatusIn(Collection<ESosStatus> statuses, Pageable pageable);

    @EntityGraph(attributePaths = { "user", "acknowledgedBy", "resolvedBy", "verifiedBy" })
    Page<SosAlert> findByUserIdAndStatusIn(String userId, Collection<ESosStatus> statuses, Pageable pageable);

    @EntityGraph(attributePaths = { "user", "acknowledgedBy", "resolvedBy", "verifiedBy" })
    @Query("SELECT s FROM SosAlert s WHERE s.status = :status "
            + "AND (s.verificationStatus = :verificationStatus OR s.verificationStatus IS NULL)")
    Page<SosAlert> findUnverifiedByStatus(@Param("status") ESosStatus status,
            @Param("verificationStatus") ESosVerificationStatus verificationStatus,
            Pageable pageable);

    long countByStatusIn(Collection<ESosStatus> statuses);

    @Query("SELECT COUNT(s) FROM SosAlert s WHERE s.status = :status "
            + "AND (s.verificationStatus = :verificationStatus OR s.verificationStatus IS NULL)")
    long countUnverifiedByStatus(@Param("status") ESosStatus status,
            @Param("verificationStatus") ESosVerificationStatus verificationStatus);

    @Lock(LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT s FROM SosAlert s WHERE s.id = :id")
    Optional<SosAlert> lockById(@Param("id") String id);

    @EntityGraph(attributePaths = { "resolvedBy" })
    List<SosAlert> findByVerificationStatusIsNull();

    // Analytics & Offenders

    @EntityGraph(attributePaths = { "user", "acknowledgedBy", "resolvedBy", "verifiedBy" })
    @Query("SELECT s FROM SosAlert s WHERE s.createdAt >= :start AND s.createdAt < :end ORDER BY s.createdAt DESC")
    List<SosAlert> findInTimeframe(@Param("start") LocalDateTime start, @Param("end") LocalDateTime end);

    @EntityGraph(attributePaths = { "user", "acknowledgedBy", "resolvedBy", "verifiedBy" })
    List<SosAlert> findByUserIdAndVerificationStatusOrderByCreatedAtDesc(
            String userId, ESosVerificationStatus verificationStatus, Pageable pageable);

    long countByUserIdAndVerificationStatus(String userId, ESosVerificationStatus verificationStatus);

    long countByUserIdAndVerificationStatusAndCreatedAtAfter(
            String userId, ESosVerificationStatus verificationStatus, LocalDateTime after);

    /**
     * Đếm số cư dân đang hoạt động (chưa bị khóa) đã từng nhận cảnh báo báo động nhầm
     * và vẫn có ít nhất 1 SOS báo động nhầm mới tạo SAU lần cảnh báo đầu tiên.
     */
    @Query("SELECT COUNT(DISTINCT s.user.id) FROM SosAlert s "
            + "WHERE s.verificationStatus = :falseAlarm "
            + "AND s.user.status = :activeStatus "
            + "AND EXISTS (SELECT 1 FROM SosFalseAlarmWarning w "
            + "WHERE w.user = s.user AND s.createdAt > w.sentAt)")
    long countActiveRepeatOffenders(
            @Param("falseAlarm") ESosVerificationStatus falseAlarm,
            @Param("activeStatus") EUserStatus activeStatus);

    /**
     * Tất cả SOS báo động nhầm của các cư dân từng bị cảnh báo (tải kèm user để tổng hợp không N+1).
     */
    @EntityGraph(attributePaths = { "user" })
    @Query("SELECT s FROM SosAlert s "
            + "WHERE s.verificationStatus = :falseAlarm "
            + "AND EXISTS (SELECT 1 FROM SosFalseAlarmWarning w WHERE w.user = s.user)")
    List<SosAlert> findFalseAlarmsOfWarnedUsers(@Param("falseAlarm") ESosVerificationStatus falseAlarm);
}
