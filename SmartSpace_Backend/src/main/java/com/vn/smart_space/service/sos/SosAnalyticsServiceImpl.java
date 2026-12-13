package com.vn.smart_space.service.sos;

import java.time.Duration;
import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.LinkedHashSet;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.Set;
import java.util.function.Function;
import java.util.stream.Collectors;

import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import com.vn.smart_space.consts.EAccountLockRequestStatus;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.consts.ESosVerificationStatus;
import com.vn.smart_space.consts.EUserStatus;
import com.vn.smart_space.dto.request.sos.DirectLockSosOffenderRequest;
import com.vn.smart_space.dto.request.sos.WarnSosOffenderRequest;
import com.vn.smart_space.dto.response.sos.SosAlertResponse;
import com.vn.smart_space.dto.response.sos.SosOffenderDetailResponse;
import com.vn.smart_space.dto.response.sos.SosStatisticsResponse;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.exception.ResourceNotFoundException;
import com.vn.smart_space.exception.UnauthorizedException;
import com.vn.smart_space.model.ActivityHistory;
import com.vn.smart_space.model.SosAlert;
import com.vn.smart_space.model.SosFalseAlarmWarning;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.AccountLockRequestRepository;
import com.vn.smart_space.repository.ActivityHistoryRepository;
import com.vn.smart_space.repository.SosAlertRepository;
import com.vn.smart_space.repository.SosAlertRepository.AdminWorkloadProjection;
import com.vn.smart_space.repository.SosAlertRepository.MapPointProjection;
import com.vn.smart_space.repository.SosAlertRepository.RealUserStatsProjection;
import com.vn.smart_space.repository.SosAlertRepository.TimeframeSummaryProjection;
import com.vn.smart_space.repository.SosAlertRepository.UserCountProjection;
import com.vn.smart_space.repository.SosFalseAlarmWarningRepository;
import com.vn.smart_space.repository.SosFalseAlarmWarningRepository.WarningStatsProjection;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.service.auth.IAuthenticationService;

import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;

/**
 * Thống kê SOS (R18), quản lý cư dân báo động nhầm / cảnh báo / khóa trực tiếp (R19),
 * và thống kê cư dân thường xuyên gửi SOS thật (R20).
 */
@Service
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class SosAnalyticsServiceImpl implements ISosAnalyticsService {

    static final int MAX_MAP_POINTS = 2000;
    static final int MAX_USER_STATS_LIMIT = 50;
    static final int MAX_CUSTOM_RANGE_YEARS = 5;
    static final int MAX_ACTIVITY_KEY_LENGTH = 255;
    static final int MIN_DIRECT_LOCK_REASON_LENGTH = 10;
    static final int MAX_DIRECT_LOCK_REASON_LENGTH = 2000;
    static final Duration WARNING_COOLDOWN = Duration.ofSeconds(60);

    SosAlertRepository sosRepository;
    SosFalseAlarmWarningRepository warningRepository;
    UserRepository userRepository;
    AccountLockRequestRepository lockRequestRepository;
    ActivityHistoryRepository activityHistoryRepository;
    IAuthenticationService authenticationService;
    SosNotifier notifier;

    @Override
    @Transactional(readOnly = true)
    public SosStatisticsResponse getStatistics(String timeframe, LocalDate startDate, LocalDate endDate) {
        DateWindow window = resolveWindow(timeframe, startDate, endDate);
        LocalDateTime startAt = window.start().atStartOfDay();
        LocalDateTime endExclusive = window.end().plusDays(1).atStartOfDay();

        TimeframeSummaryProjection summary = sosRepository.summarizeInTimeframe(startAt, endExclusive);
        long totalCount = summary != null ? longOrZero(summary.getTotalCount()) : 0L;
        long realCount = summary != null ? longOrZero(summary.getRealSosCount()) : 0L;
        long falseCount = summary != null ? longOrZero(summary.getFalseAlarmCount()) : 0L;
        long unverifiedCount = Math.max(0L, totalCount - realCount - falseCount);

        List<SosStatisticsResponse.Point> points = sosRepository
                .findMapPointsInTimeframe(startAt, endExclusive, PageRequest.of(0, MAX_MAP_POINTS))
                .stream()
                .map(p -> SosStatisticsResponse.Point.builder()
                        .id(p.getId())
                        .latitude(p.getLatitude())
                        .longitude(p.getLongitude())
                        .verificationStatus(SosServiceImpl.effectiveVerification(
                                p.getVerificationStatus(), p.getStatus(), p.getResolution()).name())
                        .status(p.getStatus().name())
                        .createdAt(p.getCreatedAt())
                        .build())
                .toList();

        Map<String, AdminStatsAcc> adminMap = new HashMap<>();
        for (AdminWorkloadProjection row : sosRepository.aggregateAdminWorkloadInTimeframe(startAt, endExclusive)) {
            String adminId = resolveHandlingAdminId(row);
            if (adminId == null) {
                continue;
            }
            AdminStatsAcc acc = adminMap.computeIfAbsent(adminId, AdminStatsAcc::new);
            acc.handled += longOrZero(row.getHandledCount());
            acc.real += longOrZero(row.getRealSosCount());
            acc.falseAlarm += longOrZero(row.getFalseAlarmCount());
        }

        List<UserCountProjection> topFalseOffenders = sosRepository.findTopFalseAlarmOffendersInTimeframe(
                startAt, endExclusive, PageRequest.of(0, MAX_USER_STATS_LIMIT));
        List<UserCountProjection> topRepeatOffenders = sosRepository.findTopRepeatOffenderUserIds(
                PageRequest.of(0, MAX_USER_STATS_LIMIT));
        List<RealUserStatsProjection> topRealUsers = sosRepository.findTopFrequentRealSosUsersInTimeframe(
                startAt, endExclusive, PageRequest.of(0, MAX_USER_STATS_LIMIT));

        Set<String> offenderUserIds = new LinkedHashSet<>();
        topFalseOffenders.forEach(p -> offenderUserIds.add(p.getUserId()));
        topRepeatOffenders.forEach(p -> offenderUserIds.add(p.getUserId()));

        Map<String, WarningStatsProjection> warningStatsByUser = Map.of();
        Map<String, Long> allTimeFalseByUser = Map.of();
        Map<String, Long> afterWarningFalseByUser = Map.of();
        if (!offenderUserIds.isEmpty()) {
            warningStatsByUser = warningRepository.aggregateStatsByUserIds(offenderUserIds).stream()
                    .collect(Collectors.toMap(WarningStatsProjection::getUserId, Function.identity(), (a, b) -> a));
            allTimeFalseByUser = toCountMap(sosRepository.countAllTimeFalseAlarmsByUserIds(offenderUserIds));
            afterWarningFalseByUser = toCountMap(sosRepository.countFalseAlarmsAfterWarningByUserIds(offenderUserIds));
        }

        Set<String> allUserIds = new LinkedHashSet<>();
        allUserIds.addAll(adminMap.keySet());
        allUserIds.addAll(offenderUserIds);
        topRealUsers.forEach(p -> allUserIds.add(p.getUserId()));

        Map<String, User> usersById = allUserIds.isEmpty()
                ? Map.of()
                : userRepository.findAllById(allUserIds).stream()
                        .collect(Collectors.toMap(User::getId, Function.identity(), (a, b) -> a));

        List<SosStatisticsResponse.AdminWorkload> adminWorkloads = adminMap.values().stream()
                .filter(a -> usersById.containsKey(a.adminId))
                .sorted(Comparator.comparingLong((AdminStatsAcc a) -> a.handled).reversed()
                        .thenComparing(a -> SosNotifier.displayName(usersById.get(a.adminId))))
                .map(a -> SosStatisticsResponse.AdminWorkload.builder()
                        .admin(SosServiceImpl.toUser(usersById.get(a.adminId)))
                        .handledCount(a.handled)
                        .realSosCount(a.real)
                        .falseAlarmCount(a.falseAlarm)
                        .build())
                .toList();

        List<SosStatisticsResponse.OffenderSummary> falseAlarmOffenders = buildTimeframeOffenders(
                topFalseOffenders, usersById, warningStatsByUser, allTimeFalseByUser, afterWarningFalseByUser);

        List<SosStatisticsResponse.OffenderSummary> repeatOffenders = buildRepeatOffenders(
                topRepeatOffenders, usersById, warningStatsByUser, allTimeFalseByUser, afterWarningFalseByUser);

        List<SosStatisticsResponse.RealUserSummary> frequentRealUsers = topRealUsers.stream()
                .filter(r -> usersById.containsKey(r.getUserId()))
                .sorted(Comparator.comparingLong((RealUserStatsProjection r) -> longOrZero(r.getRealSosCount()))
                        .reversed()
                        .thenComparing(RealUserStatsProjection::getLastSosAt,
                                Comparator.nullsLast(Comparator.reverseOrder())))
                .map(r -> {
                    User u = usersById.get(r.getUserId());
                    return SosStatisticsResponse.RealUserSummary.builder()
                            .user(SosServiceImpl.toUser(u))
                            .email(u.getEmail())
                            .realSosCount(longOrZero(r.getRealSosCount()))
                            .totalSosCount(longOrZero(r.getTotalSosCount()))
                            .lastSosAt(r.getLastSosAt())
                            .build();
                })
                .toList();

        return SosStatisticsResponse.builder()
                .timeframe(window.timeframe())
                .startDate(window.start())
                .endDate(window.end())
                .totalCount(totalCount)
                .realSosCount(realCount)
                .falseAlarmCount(falseCount)
                .unverifiedCount(unverifiedCount)
                .points(points)
                .adminWorkloads(adminWorkloads)
                .falseAlarmOffenders(falseAlarmOffenders)
                .repeatOffendersAfterWarning(repeatOffenders)
                .frequentRealSosUsers(frequentRealUsers)
                .build();
    }

    @Override
    @Transactional(readOnly = true)
    public SosOffenderDetailResponse getOffenderDetail(String userId) {
        User target = userRepository.findById(userId)
                .filter(u -> u.getRole() == ERole.client)
                .orElseThrow(() -> new ResourceNotFoundException("user.not_found"));

        List<SosFalseAlarmWarning> warnings = warningRepository.findByUserIdOrderBySentAtDesc(userId);
        List<SosAlert> falseAlerts = sosRepository.findByUserIdAndVerificationStatusOrderByCreatedAtDesc(
                userId, ESosVerificationStatus.FALSE_ALARM, PageRequest.of(0, MAX_USER_STATS_LIMIT));
        long totalFalseAlarms = sosRepository.countByUserIdAndVerificationStatus(
                userId, ESosVerificationStatus.FALSE_ALARM);

        LocalDateTime firstWarnedAt = warnings.isEmpty() ? null : warnings.get(warnings.size() - 1).getSentAt();
        LocalDateTime lastWarnedAt = warnings.isEmpty() ? null : warnings.get(0).getSentAt();
        long falseAfterWarning = firstWarnedAt != null
                ? sosRepository.countByUserIdAndVerificationStatusAndCreatedAtAfter(
                        userId, ESosVerificationStatus.FALSE_ALARM, firstWarnedAt)
                : 0L;
        boolean repeatOffender = firstWarnedAt != null && falseAfterWarning > 0;
        boolean canDirectLock = repeatOffender && target.getStatus() == EUserStatus.active;

        List<SosOffenderDetailResponse.WarningItem> warningItems = warnings.stream()
                .map(SosAnalyticsServiceImpl::toWarningItem)
                .toList();
        List<SosAlertResponse> alertResponses = falseAlerts.stream()
                .map(a -> SosServiceImpl.toSummaryResponse(a, null))
                .toList();

        return SosOffenderDetailResponse.builder()
                .user(SosServiceImpl.toUser(target))
                .email(target.getEmail())
                .userStatus(target.getStatus() != null ? target.getStatus().name() : null)
                .totalFalseAlarms(totalFalseAlarms)
                .warningCount(warnings.size())
                .firstWarnedAt(firstWarnedAt)
                .lastWarnedAt(lastWarnedAt)
                .falseAlarmsAfterWarning(falseAfterWarning)
                .repeatOffender(repeatOffender)
                .canDirectLock(canDirectLock)
                .warnings(warningItems)
                .falseAlarmAlerts(alertResponses)
                .build();
    }

    @Override
    @Transactional
    public SosOffenderDetailResponse.WarningItem warnOffender(String adminId, String userId,
            WarnSosOffenderRequest request) {
        User target = userRepository.findByIdForUpdate(userId)
                .filter(u -> u.getRole() == ERole.client)
                .orElseThrow(() -> new ResourceNotFoundException("user.not_found"));

        if (target.getStatus() != EUserStatus.active) {
            throw new BadRequestException("sos.warning.user_locked");
        }

        long totalFalseAlarms = sosRepository.countByUserIdAndVerificationStatus(
                userId, ESosVerificationStatus.FALSE_ALARM);
        if (totalFalseAlarms <= 0) {
            throw new BadRequestException("sos.warning.not_eligible");
        }

        LocalDateTime now = LocalDateTime.now();
        warningRepository.findFirstByUserIdOrderBySentAtDesc(userId)
                .filter(last -> last.getSentAt() != null
                        && Duration.between(last.getSentAt(), now).compareTo(WARNING_COOLDOWN) < 0)
                .ifPresent(last -> {
                    throw new BadRequestException("sos.warning.cooldown");
                });

        User admin = requireActiveAdmin(adminId);
        String cleanNote = request != null ? SosServiceImpl.trimToNull(request.getNote()) : null;
        SosFalseAlarmWarning saved = warningRepository.save(SosFalseAlarmWarning.builder()
                .user(target)
                .sentBy(admin)
                .note(cleanNote)
                .falseAlarmCountAtWarning((int) totalFalseAlarms)
                .sentAt(now)
                .build());

        activityHistoryRepository.save(ActivityHistory.builder()
                .actor(admin)
                .i18nKey(activityKey("activity.sos.warning_sent",
                        SosNotifier.displayName(admin), SosNotifier.displayName(target)))
                .targetId(target.getId())
                .build());

        notifier.notifyFalseAlarmWarning(target, totalFalseAlarms, cleanNote);
        return toWarningItem(saved);
    }

    @Override
    @Transactional
    public void directLockOffender(String adminId, String userId, DirectLockSosOffenderRequest request) {
        String reason = request != null && request.getReason() != null ? request.getReason().trim() : "";
        if (reason.isEmpty()) {
            throw new BadRequestException("sos.direct_lock.reason.required");
        }
        if (reason.length() < MIN_DIRECT_LOCK_REASON_LENGTH || reason.length() > MAX_DIRECT_LOCK_REASON_LENGTH) {
            throw new BadRequestException("sos.direct_lock.reason.length");
        }

        User target = userRepository.findByIdForUpdate(userId)
                .filter(u -> u.getRole() == ERole.client)
                .orElseThrow(() -> new ResourceNotFoundException("user.not_found"));

        if (target.getStatus() != EUserStatus.active) {
            throw new BadRequestException("sos.direct_lock.not_eligible");
        }

        Optional<SosFalseAlarmWarning> firstWarning = warningRepository.findFirstByUserIdOrderBySentAtAsc(userId);
        long postWarningFalseAlarms = firstWarning
                .map(w -> sosRepository.countByUserIdAndVerificationStatusAndCreatedAtAfter(
                        userId, ESosVerificationStatus.FALSE_ALARM, w.getSentAt()))
                .orElse(0L);
        if (firstWarning.isEmpty() || postWarningFalseAlarms <= 0) {
            throw new BadRequestException("sos.direct_lock.not_eligible");
        }

        User admin = requireActiveAdmin(adminId);

        target.setStatus(EUserStatus.blocked);
        userRepository.save(target);

        // Hủy đề xuất khóa đang chờ biểu quyết (nếu có) để không để treo hàng chờ Hội đồng quản trị
        lockRequestRepository.findFirstByTargetIdAndStatus(userId, EAccountLockRequestStatus.pending)
                .ifPresent(pendingReq -> {
                    pendingReq.setStatus(EAccountLockRequestStatus.cancelled);
                    pendingReq.setResolvedAt(LocalDateTime.now());
                    lockRequestRepository.save(pendingReq);
                });

        activityHistoryRepository.save(ActivityHistory.builder()
                .actor(admin)
                .i18nKey(activityKey("activity.sos.direct_locked",
                        SosNotifier.displayName(admin), SosNotifier.displayName(target)))
                .targetId(target.getId())
                .build());

        String targetUserId = target.getId();
        afterCommit(() -> authenticationService.revokeUserAccess(targetUserId));
        notifier.notifyAccountDirectlyLocked(target, reason);
    }

    // Helpers

    private User requireActiveAdmin(String adminId) {
        User admin = userRepository.findById(adminId)
                .orElseThrow(() -> new UnauthorizedException("auth.unauthorized"));
        if (admin.getRole() != ERole.admin || admin.getStatus() != EUserStatus.active) {
            throw new UnauthorizedException("auth.unauthorized");
        }
        return admin;
    }

    private List<SosStatisticsResponse.OffenderSummary> buildTimeframeOffenders(
            List<UserCountProjection> topFalseOffenders,
            Map<String, User> usersById,
            Map<String, WarningStatsProjection> warningStatsByUser,
            Map<String, Long> allTimeFalseByUser,
            Map<String, Long> afterWarningFalseByUser) {
        return topFalseOffenders.stream()
                .filter(p -> usersById.containsKey(p.getUserId()))
                .sorted(Comparator.comparingLong((UserCountProjection p) -> longOrZero(p.getCount())).reversed()
                        .thenComparing(p -> SosNotifier.displayName(usersById.get(p.getUserId()))))
                .map(p -> {
                    String uid = p.getUserId();
                    long totalFalse = Math.max(allTimeFalseByUser.getOrDefault(uid, 0L), longOrZero(p.getCount()));
                    return toOffenderSummary(
                            usersById.get(uid),
                            totalFalse,
                            warningStatsByUser.get(uid),
                            afterWarningFalseByUser.getOrDefault(uid, 0L));
                })
                .toList();
    }

    private List<SosStatisticsResponse.OffenderSummary> buildRepeatOffenders(
            List<UserCountProjection> topRepeatOffenders,
            Map<String, User> usersById,
            Map<String, WarningStatsProjection> warningStatsByUser,
            Map<String, Long> allTimeFalseByUser,
            Map<String, Long> afterWarningFalseByUser) {
        List<SosStatisticsResponse.OffenderSummary> list = new ArrayList<>();
        for (UserCountProjection p : topRepeatOffenders) {
            String uid = p.getUserId();
            User user = usersById.get(uid);
            WarningStatsProjection warningStats = warningStatsByUser.get(uid);
            if (user == null || warningStats == null) {
                continue;
            }
            long afterWarning = Math.max(afterWarningFalseByUser.getOrDefault(uid, 0L), longOrZero(p.getCount()));
            long totalFalse = Math.max(allTimeFalseByUser.getOrDefault(uid, 0L), afterWarning);
            SosStatisticsResponse.OffenderSummary summary = toOffenderSummary(
                    user, totalFalse, warningStats, afterWarning);
            if (summary.isRepeatOffender()) {
                list.add(summary);
            }
        }
        list.sort(Comparator.comparing(SosStatisticsResponse.OffenderSummary::isCanDirectLock).reversed()
                .thenComparing(Comparator.comparingLong(
                        SosStatisticsResponse.OffenderSummary::getFalseAlarmsAfterWarning).reversed())
                .thenComparing(Comparator.comparingLong(
                        SosStatisticsResponse.OffenderSummary::getFalseAlarmCount).reversed()));
        return list.size() > MAX_USER_STATS_LIMIT ? list.subList(0, MAX_USER_STATS_LIMIT) : list;
    }

    private static SosStatisticsResponse.OffenderSummary toOffenderSummary(
            User user,
            long totalFalseAlarms,
            WarningStatsProjection warningStats,
            long afterWarning) {
        long warningCount = warningStats != null ? longOrZero(warningStats.getWarningCount()) : 0L;
        LocalDateTime lastWarnedAt = warningStats != null ? warningStats.getLastWarnedAt() : null;
        boolean repeat = warningCount > 0 && afterWarning > 0;
        boolean canDirectLock = repeat && user.getStatus() == EUserStatus.active;
        return SosStatisticsResponse.OffenderSummary.builder()
                .user(SosServiceImpl.toUser(user))
                .email(user.getEmail())
                .userStatus(user.getStatus() != null ? user.getStatus().name() : null)
                .falseAlarmCount(totalFalseAlarms)
                .warningCount(warningCount)
                .lastWarnedAt(lastWarnedAt)
                .falseAlarmsAfterWarning(afterWarning)
                .repeatOffender(repeat)
                .canDirectLock(canDirectLock)
                .build();
    }

    private static SosOffenderDetailResponse.WarningItem toWarningItem(SosFalseAlarmWarning warning) {
        return SosOffenderDetailResponse.WarningItem.builder()
                .id(warning.getId())
                .sentBy(SosServiceImpl.toUser(warning.getSentBy()))
                .note(warning.getNote())
                .falseAlarmCountAtWarning(warning.getFalseAlarmCountAtWarning())
                .sentAt(warning.getSentAt())
                .build();
    }

    private static String resolveHandlingAdminId(AdminWorkloadProjection row) {
        if (row.getVerifiedById() != null) {
            return row.getVerifiedById();
        }
        if (row.getAcknowledgedById() != null) {
            return row.getAcknowledgedById();
        }
        if (row.getResolvedById() != null && row.getResolvedByRole() == ERole.admin) {
            return row.getResolvedById();
        }
        return null;
    }

    private static Map<String, Long> toCountMap(List<UserCountProjection> rows) {
        if (rows == null || rows.isEmpty()) {
            return Map.of();
        }
        return rows.stream()
                .collect(Collectors.toMap(UserCountProjection::getUserId, r -> longOrZero(r.getCount()), Long::sum));
    }

    private static long longOrZero(Long value) {
        return value != null ? value : 0L;
    }

    private static void afterCommit(Runnable task) {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    task.run();
                }
            });
        } else {
            task.run();
        }
    }

    static DateWindow resolveWindow(String timeframe, LocalDate startDate, LocalDate endDate) {
        LocalDate today = LocalDate.now();
        String tf = (timeframe == null || timeframe.isBlank()) ? "1M" : timeframe.trim().toUpperCase();
        return switch (tf) {
            case "1W" -> new DateWindow("1W", today.minusDays(6), today);
            case "1M" -> new DateWindow("1M", today.minusDays(29), today);
            case "6M" -> new DateWindow("6M", today.minusMonths(6).plusDays(1), today);
            case "1Y" -> new DateWindow("1Y", today.minusYears(1).plusDays(1), today);
            case "CUSTOM" -> {
                if (startDate == null || endDate == null || endDate.isBefore(startDate)
                        || endDate.isAfter(startDate.plusYears(MAX_CUSTOM_RANGE_YEARS))) {
                    throw new BadRequestException("sos.invalid_date_range");
                }
                yield new DateWindow("CUSTOM", startDate, endDate);
            }
            default -> throw new BadRequestException("sos.invalid_timeframe");
        };
    }

    private static String activityKey(String key, String... args) {
        StringBuilder sb = new StringBuilder(key);
        for (String arg : args) {
            sb.append('|').append(arg == null ? "" : arg.replace("|", " "));
        }
        return sb.length() > MAX_ACTIVITY_KEY_LENGTH ? sb.substring(0, MAX_ACTIVITY_KEY_LENGTH) : sb.toString();
    }

    record DateWindow(String timeframe, LocalDate start, LocalDate end) {
    }

    private static final class AdminStatsAcc {
        final String adminId;
        long handled;
        long real;
        long falseAlarm;

        AdminStatsAcc(String adminId) {
            this.adminId = adminId;
        }
    }
}
