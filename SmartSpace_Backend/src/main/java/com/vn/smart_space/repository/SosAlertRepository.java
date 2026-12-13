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
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.consts.ESosResolution;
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

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("UPDATE SosAlert s SET s.verificationStatus = :targetStatus, "
            + "s.verifiedBy = s.resolvedBy, "
            + "s.verifiedAt = s.resolvedAt, "
            + "s.verificationNote = s.resolutionNote "
            + "WHERE s.verificationStatus IS NULL "
            + "AND s.status = :resolvedStatus "
            + "AND s.resolution = :resolution")
    int backfillVerificationForResolved(
            @Param("targetStatus") ESosVerificationStatus targetStatus,
            @Param("resolvedStatus") ESosStatus resolvedStatus,
            @Param("resolution") ESosResolution resolution);

    @Modifying(clearAutomatically = true, flushAutomatically = true)
    @Query("UPDATE SosAlert s SET s.verificationStatus = :unverifiedStatus "
            + "WHERE s.verificationStatus IS NULL")
    int backfillRemainingUnverified(@Param("unverifiedStatus") ESosVerificationStatus unverifiedStatus);

    // Analytics & Offenders

    String IS_REAL_SOS_EXPR = "(s.verificationStatus = com.vn.smart_space.consts.ESosVerificationStatus.REAL_SOS "
            + "OR (s.verificationStatus IS NULL AND s.status = com.vn.smart_space.consts.ESosStatus.RESOLVED "
            + "AND s.resolution = com.vn.smart_space.consts.ESosResolution.RESOLVED_BY_ADMIN))";

    String IS_FALSE_ALARM_EXPR = "(s.verificationStatus = com.vn.smart_space.consts.ESosVerificationStatus.FALSE_ALARM "
            + "OR (s.verificationStatus IS NULL AND s.status = com.vn.smart_space.consts.ESosStatus.RESOLVED "
            + "AND s.resolution = com.vn.smart_space.consts.ESosResolution.FALSE_ALARM))";

    interface TimeframeSummaryProjection {
        Long getTotalCount();

        Long getRealSosCount();

        Long getFalseAlarmCount();
    }

    interface MapPointProjection {
        String getId();

        Double getLatitude();

        Double getLongitude();

        ESosVerificationStatus getVerificationStatus();

        ESosStatus getStatus();

        ESosResolution getResolution();

        LocalDateTime getCreatedAt();
    }

    interface AdminWorkloadProjection {
        String getVerifiedById();

        String getAcknowledgedById();

        String getResolvedById();

        ERole getResolvedByRole();

        Long getHandledCount();

        Long getRealSosCount();

        Long getFalseAlarmCount();
    }

    interface UserCountProjection {
        String getUserId();

        Long getCount();
    }

    interface RealUserStatsProjection {
        String getUserId();

        Long getRealSosCount();

        Long getTotalSosCount();

        LocalDateTime getLastSosAt();
    }

    @Query("SELECT COUNT(s) AS totalCount, "
            + "COALESCE(SUM(CASE WHEN " + IS_REAL_SOS_EXPR + " THEN 1L ELSE 0L END), 0L) AS realSosCount, "
            + "COALESCE(SUM(CASE WHEN " + IS_FALSE_ALARM_EXPR + " THEN 1L ELSE 0L END), 0L) AS falseAlarmCount "
            + "FROM SosAlert s WHERE s.createdAt >= :start AND s.createdAt < :end")
    TimeframeSummaryProjection summarizeInTimeframe(
            @Param("start") LocalDateTime start,
            @Param("end") LocalDateTime end);

    @Query("SELECT s.id AS id, s.latitude AS latitude, s.longitude AS longitude, "
            + "s.verificationStatus AS verificationStatus, s.status AS status, "
            + "s.resolution AS resolution, s.createdAt AS createdAt "
            + "FROM SosAlert s "
            + "WHERE s.createdAt >= :start AND s.createdAt < :end "
            + "AND s.latitude IS NOT NULL AND s.longitude IS NOT NULL "
            + "ORDER BY s.createdAt DESC")
    List<MapPointProjection> findMapPointsInTimeframe(
            @Param("start") LocalDateTime start,
            @Param("end") LocalDateTime end,
            Pageable pageable);

    @Query("SELECT v.id AS verifiedById, a.id AS acknowledgedById, r.id AS resolvedById, r.role AS resolvedByRole, "
            + "COUNT(s) AS handledCount, "
            + "COALESCE(SUM(CASE WHEN " + IS_REAL_SOS_EXPR + " THEN 1L ELSE 0L END), 0L) AS realSosCount, "
            + "COALESCE(SUM(CASE WHEN " + IS_FALSE_ALARM_EXPR + " THEN 1L ELSE 0L END), 0L) AS falseAlarmCount "
            + "FROM SosAlert s "
            + "LEFT JOIN s.verifiedBy v "
            + "LEFT JOIN s.acknowledgedBy a "
            + "LEFT JOIN s.resolvedBy r "
            + "WHERE s.createdAt >= :start AND s.createdAt < :end "
            + "AND (v.id IS NOT NULL OR a.id IS NOT NULL OR (r.id IS NOT NULL AND r.role = com.vn.smart_space.consts.ERole.admin)) "
            + "GROUP BY v.id, a.id, r.id, r.role")
    List<AdminWorkloadProjection> aggregateAdminWorkloadInTimeframe(
            @Param("start") LocalDateTime start,
            @Param("end") LocalDateTime end);

    @Query("SELECT s.user.id AS userId, COUNT(s) AS count "
            + "FROM SosAlert s "
            + "WHERE s.createdAt >= :start AND s.createdAt < :end "
            + "AND " + IS_FALSE_ALARM_EXPR + " "
            + "GROUP BY s.user.id "
            + "ORDER BY COUNT(s) DESC, s.user.id ASC")
    List<UserCountProjection> findTopFalseAlarmOffendersInTimeframe(
            @Param("start") LocalDateTime start,
            @Param("end") LocalDateTime end,
            Pageable pageable);

    @Query("SELECT s.user.id AS userId, COUNT(s) AS count "
            + "FROM SosAlert s "
            + "WHERE " + IS_FALSE_ALARM_EXPR + " "
            + "AND EXISTS (SELECT 1 FROM SosFalseAlarmWarning w WHERE w.user = s.user AND s.createdAt > w.sentAt) "
            + "GROUP BY s.user.id, s.user.status "
            + "ORDER BY CASE WHEN s.user.status = com.vn.smart_space.consts.EUserStatus.active THEN 0 ELSE 1 END ASC, "
            + "COUNT(s) DESC, s.user.id ASC")
    List<UserCountProjection> findTopRepeatOffenderUserIds(Pageable pageable);

    @Query("SELECT s.user.id AS userId, COUNT(s) AS count "
            + "FROM SosAlert s "
            + "WHERE s.user.id IN :userIds AND " + IS_FALSE_ALARM_EXPR + " "
            + "GROUP BY s.user.id")
    List<UserCountProjection> countAllTimeFalseAlarmsByUserIds(@Param("userIds") Collection<String> userIds);

    @Query("SELECT s.user.id AS userId, COUNT(s) AS count "
            + "FROM SosAlert s "
            + "WHERE s.user.id IN :userIds AND " + IS_FALSE_ALARM_EXPR + " "
            + "AND EXISTS (SELECT 1 FROM SosFalseAlarmWarning w WHERE w.user = s.user AND s.createdAt > w.sentAt) "
            + "GROUP BY s.user.id")
    List<UserCountProjection> countFalseAlarmsAfterWarningByUserIds(@Param("userIds") Collection<String> userIds);

    @Query("SELECT s.user.id AS userId, "
            + "COALESCE(SUM(CASE WHEN " + IS_REAL_SOS_EXPR + " THEN 1L ELSE 0L END), 0L) AS realSosCount, "
            + "COUNT(s) AS totalSosCount, "
            + "MAX(CASE WHEN " + IS_REAL_SOS_EXPR + " THEN s.createdAt ELSE NULL END) AS lastSosAt "
            + "FROM SosAlert s "
            + "WHERE s.createdAt >= :start AND s.createdAt < :end "
            + "GROUP BY s.user.id "
            + "HAVING COALESCE(SUM(CASE WHEN " + IS_REAL_SOS_EXPR + " THEN 1L ELSE 0L END), 0L) > 0 "
            + "ORDER BY realSosCount DESC, lastSosAt DESC")
    List<RealUserStatsProjection> findTopFrequentRealSosUsersInTimeframe(
            @Param("start") LocalDateTime start,
            @Param("end") LocalDateTime end,
            Pageable pageable);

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
}
