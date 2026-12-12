package com.vn.smart_space.service.sos;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.List;
import java.util.Map;
import java.util.Optional;
import java.util.stream.Collectors;

import org.springframework.data.domain.PageRequest;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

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
import com.vn.smart_space.repository.SosFalseAlarmWarningRepository;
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

        List<SosAlert> alerts = sosRepository.findInTimeframe(startAt, endExclusive);

        long realCount = 0;
        long falseCount = 0;
        long unverifiedCount = 0;

        List<SosStatisticsResponse.Point> points = new ArrayList<>(Math.min(alerts.size(), MAX_MAP_POINTS));
        Map<String, AdminStatsAcc> adminMap = new HashMap<>();
        Map<String, FalseOffenderAcc> falseOffenderMap = new HashMap<>();
        Map<String, RealUserAcc> realUserMap = new HashMap<>();
        Map<String, Long> totalByUser = new HashMap<>();

        for (SosAlert alert : alerts) {
            ESosVerificationStatus verdict = SosServiceImpl.effectiveVerification(alert);
            switch (verdict) {
                case REAL_SOS -> realCount++;
                case FALSE_ALARM -> falseCount++;
                case UNVERIFIED -> unverifiedCount++;
            }

            if (points.size() < MAX_MAP_POINTS && alert.getLatitude() != null && alert.getLongitude() != null) {
                points.add(SosStatisticsResponse.Point.builder()
                        .id(alert.getId())
                        .latitude(alert.getLatitude())
                        .longitude(alert.getLongitude())
                        .verificationStatus(verdict.name())
                        .status(alert.getStatus().name())
                        .createdAt(alert.getCreatedAt())
                        .build());
            }

            User handler = resolveHandlingAdmin(alert);
            if (handler != null) {
                AdminStatsAcc acc = adminMap.computeIfAbsent(handler.getId(), k -> new AdminStatsAcc(handler));
                acc.handled++;
                if (verdict == ESosVerificationStatus.REAL_SOS) {
                    acc.real++;
                } else if (verdict == ESosVerificationStatus.FALSE_ALARM) {
                    acc.falseAlarm++;
                }
            }

            User sender = alert.getUser();
            if (sender != null) {
                totalByUser.merge(sender.getId(), 1L, Long::sum);
                if (verdict == ESosVerificationStatus.FALSE_ALARM) {
                    FalseOffenderAcc acc = falseOffenderMap.computeIfAbsent(sender.getId(),
                            k -> new FalseOffenderAcc(sender));
                    acc.count++;
                } else if (verdict == ESosVerificationStatus.REAL_SOS) {
                    RealUserAcc acc = realUserMap.computeIfAbsent(sender.getId(), k -> new RealUserAcc(sender));
                    acc.realCount++;
                    if (alert.getCreatedAt() != null
                            && (acc.lastSosAt == null || alert.getCreatedAt().isAfter(acc.lastSosAt))) {
                        acc.lastSosAt = alert.getCreatedAt();
                    }
                }
            }
        }

        // Batch-load tất cả cảnh báo & SOS báo nhầm của các cư dân đã từng bị cảnh báo (0 N+1)
        List<SosFalseAlarmWarning> allWarnings = warningRepository.findAllWithUserOrderBySentAtAsc();
        Map<String, List<SosFalseAlarmWarning>> warningsByUser = allWarnings.stream()
                .collect(Collectors.groupingBy(w -> w.getUser().getId()));
        List<SosAlert> warnedUsersFalseAlarms = allWarnings.isEmpty()
                ? List.of()
                : sosRepository.findFalseAlarmsOfWarnedUsers(ESosVerificationStatus.FALSE_ALARM);
        Map<String, List<SosAlert>> allTimeFalseAlarmsByWarnedUser = warnedUsersFalseAlarms.stream()
                .collect(Collectors.groupingBy(a -> a.getUser().getId()));

        List<SosStatisticsResponse.AdminWorkload> adminWorkloads = adminMap.values().stream()
                .sorted(Comparator.comparingLong((AdminStatsAcc a) -> a.handled).reversed()
                        .thenComparing(a -> SosNotifier.displayName(a.admin)))
                .map(a -> SosStatisticsResponse.AdminWorkload.builder()
                        .admin(SosServiceImpl.toUser(a.admin))
                        .handledCount(a.handled)
                        .realSosCount(a.real)
                        .falseAlarmCount(a.falseAlarm)
                        .build())
                .toList();

        List<SosStatisticsResponse.OffenderSummary> falseAlarmOffenders = falseOffenderMap.values().stream()
                .sorted(Comparator.comparingLong((FalseOffenderAcc a) -> a.count).reversed()
                        .thenComparing(a -> SosNotifier.displayName(a.user)))
                .limit(MAX_USER_STATS_LIMIT)
                .map(a -> toOffenderSummary(
                        a.user,
                        a.count,
                        warningsByUser.getOrDefault(a.user.getId(), List.of()),
                        allTimeFalseAlarmsByWarnedUser.getOrDefault(a.user.getId(), List.of())))
                .toList();

        List<SosStatisticsResponse.OffenderSummary> repeatOffenders = buildRepeatOffenders(
                warningsByUser, allTimeFalseAlarmsByWarnedUser);

        List<SosStatisticsResponse.RealUserSummary> frequentRealUsers = realUserMap.values().stream()
                .sorted(Comparator.comparingLong((RealUserAcc a) -> a.realCount).reversed()
                        .thenComparing(a -> a.lastSosAt, Comparator.nullsLast(Comparator.reverseOrder())))
                .limit(MAX_USER_STATS_LIMIT)
                .map(a -> SosStatisticsResponse.RealUserSummary.builder()
                        .user(SosServiceImpl.toUser(a.user))
                        .email(a.user.getEmail())
                        .realSosCount(a.realCount)
                        .totalSosCount(totalByUser.getOrDefault(a.user.getId(), a.realCount))
                        .lastSosAt(a.lastSosAt)
                        .build())
                .toList();

        return SosStatisticsResponse.builder()
                .timeframe(window.timeframe())
                .startDate(window.start())
                .endDate(window.end())
                .totalCount(alerts.size())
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

        long totalFalseAlarms = sosRepository.countByUserIdAndVerificationStatus(
                userId, ESosVerificationStatus.FALSE_ALARM);
        if (totalFalseAlarms <= 0) {
            throw new BadRequestException("sos.warning.not_eligible");
        }

        User admin = requireActiveAdmin(adminId);
        String cleanNote = request != null ? SosServiceImpl.trimToNull(request.getNote()) : null;
        SosFalseAlarmWarning saved = warningRepository.save(SosFalseAlarmWarning.builder()
                .user(target)
                .sentBy(admin)
                .note(cleanNote)
                .falseAlarmCountAtWarning((int) totalFalseAlarms)
                .sentAt(LocalDateTime.now())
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
        String reason = request.getReason().trim();

        target.setStatus(EUserStatus.blocked);
        userRepository.save(target);

        // Hủy đề xuất khóa đang chờ biểu quyết (nếu có) để không để treo hàng chờ Hội đồng quản trị
        lockRequestRepository.findFirstByTargetIdAndStatus(userId, EAccountLockRequestStatus.pending)
                .ifPresent(pendingReq -> {
                    pendingReq.setStatus(EAccountLockRequestStatus.cancelled);
                    pendingReq.setResolvedAt(LocalDateTime.now());
                    lockRequestRepository.save(pendingReq);
                });

        authenticationService.revokeUserAccess(target.getId());

        activityHistoryRepository.save(ActivityHistory.builder()
                .actor(admin)
                .i18nKey(activityKey("activity.sos.direct_locked",
                        SosNotifier.displayName(admin), SosNotifier.displayName(target)))
                .targetId(target.getId())
                .build());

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

    private List<SosStatisticsResponse.OffenderSummary> buildRepeatOffenders(
            Map<String, List<SosFalseAlarmWarning>> warningsByUser,
            Map<String, List<SosAlert>> allTimeFalseAlarmsByWarnedUser) {
        List<SosStatisticsResponse.OffenderSummary> list = new ArrayList<>();
        for (Map.Entry<String, List<SosFalseAlarmWarning>> entry : warningsByUser.entrySet()) {
            List<SosFalseAlarmWarning> warnings = entry.getValue();
            if (warnings.isEmpty()) {
                continue;
            }
            User user = warnings.get(0).getUser();
            List<SosAlert> userFalseAlarms = allTimeFalseAlarmsByWarnedUser.getOrDefault(user.getId(), List.of());
            SosStatisticsResponse.OffenderSummary summary = toOffenderSummary(
                    user, userFalseAlarms.size(), warnings, userFalseAlarms);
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
            long falseAlarmCount,
            List<SosFalseAlarmWarning> warningsAsc,
            List<SosAlert> allTimeFalseAlarms) {
        LocalDateTime firstWarnedAt = warningsAsc.isEmpty() ? null : warningsAsc.get(0).getSentAt();
        LocalDateTime lastWarnedAt = warningsAsc.isEmpty() ? null : warningsAsc.get(warningsAsc.size() - 1).getSentAt();
        long afterWarning = firstWarnedAt == null
                ? 0L
                : allTimeFalseAlarms.stream()
                        .filter(a -> a.getCreatedAt() != null && a.getCreatedAt().isAfter(firstWarnedAt))
                        .count();
        boolean repeat = firstWarnedAt != null && afterWarning > 0;
        boolean canDirectLock = repeat && user.getStatus() == EUserStatus.active;
        return SosStatisticsResponse.OffenderSummary.builder()
                .user(SosServiceImpl.toUser(user))
                .email(user.getEmail())
                .userStatus(user.getStatus() != null ? user.getStatus().name() : null)
                .falseAlarmCount(falseAlarmCount)
                .warningCount(warningsAsc.size())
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

    private static User resolveHandlingAdmin(SosAlert alert) {
        if (alert.getVerifiedBy() != null) {
            return alert.getVerifiedBy();
        }
        if (alert.getAcknowledgedBy() != null) {
            return alert.getAcknowledgedBy();
        }
        if (alert.getResolvedBy() != null && alert.getResolvedBy().getRole() == ERole.admin) {
            return alert.getResolvedBy();
        }
        return null;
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
        final User admin;
        long handled;
        long real;
        long falseAlarm;

        AdminStatsAcc(User admin) {
            this.admin = admin;
        }
    }

    private static final class FalseOffenderAcc {
        final User user;
        long count;

        FalseOffenderAcc(User user) {
            this.user = user;
        }
    }

    private static final class RealUserAcc {
        final User user;
        long realCount;
        LocalDateTime lastSosAt;

        RealUserAcc(User user) {
            this.user = user;
        }
    }
}
