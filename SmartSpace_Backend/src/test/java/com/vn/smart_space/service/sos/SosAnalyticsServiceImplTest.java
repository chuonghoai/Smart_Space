package com.vn.smart_space.service.sos;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyCollection;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.PageRequest;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import com.vn.smart_space.consts.EAccountLockRequestStatus;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.consts.ESosResolution;
import com.vn.smart_space.consts.ESosStatus;
import com.vn.smart_space.consts.ESosVerificationStatus;
import com.vn.smart_space.consts.EUserStatus;
import com.vn.smart_space.dto.request.sos.CloseSosRequest;
import com.vn.smart_space.dto.request.sos.DirectLockSosOffenderRequest;
import com.vn.smart_space.dto.request.sos.WarnSosOffenderRequest;
import com.vn.smart_space.dto.response.sos.SosOffenderDetailResponse;
import com.vn.smart_space.dto.response.sos.SosStatisticsResponse;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.model.AccountLockRequest;
import com.vn.smart_space.model.ActivityHistory;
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

import jakarta.validation.ConstraintViolation;
import jakarta.validation.Validation;
import jakarta.validation.Validator;

@ExtendWith(MockitoExtension.class)
class SosAnalyticsServiceImplTest {

    @Mock
    SosAlertRepository sosRepository;
    @Mock
    SosFalseAlarmWarningRepository warningRepository;
    @Mock
    UserRepository userRepository;
    @Mock
    AccountLockRequestRepository lockRequestRepository;
    @Mock
    ActivityHistoryRepository activityHistoryRepository;
    @Mock
    IAuthenticationService authenticationService;
    @Mock
    SosNotifier notifier;

    @InjectMocks
    SosAnalyticsServiceImpl service;

    // Test Case ID: SMP-511
    // Description: Thống kê SOS tổng hợp số lượng, khối lượng xử lý, người vi phạm; kỳ vọng: Các chỉ số tổng hợp đúng.
    @Test
    void getStatisticsAggregatesCountsWorkloadsOffendersAndRealUsers() {
        User admin1 = user("admin-1", "Admin One", ERole.admin, EUserStatus.active);
        User offender = user("client-1", "False User", ERole.client, EUserStatus.active);
        User realUser = user("client-2", "Real User", ERole.client, EUserStatus.active);

        LocalDateTime now = LocalDateTime.now();
        when(sosRepository.summarizeInTimeframe(any(), any()))
                .thenReturn(summary(4L, 1L, 2L));
        when(sosRepository.findMapPointsInTimeframe(any(), any(),
                eq(PageRequest.of(0, SosAnalyticsServiceImpl.MAX_MAP_POINTS))))
                .thenReturn(List.of(
                        point("sos-4", ESosVerificationStatus.UNVERIFIED, ESosStatus.RESOLVED, null,
                                now.minusHours(2)),
                        point("sos-2", ESosVerificationStatus.FALSE_ALARM, ESosStatus.RESOLVED,
                                ESosResolution.FALSE_ALARM, now.minusDays(1)),
                        point("sos-3", ESosVerificationStatus.REAL_SOS, ESosStatus.RESOLVED,
                                ESosResolution.RESOLVED_BY_ADMIN, now.minusDays(2)),
                        point("sos-1", ESosVerificationStatus.FALSE_ALARM, ESosStatus.RESOLVED,
                                ESosResolution.FALSE_ALARM, now.minusDays(5))));
        when(sosRepository.aggregateAdminWorkloadInTimeframe(any(), any()))
                .thenReturn(List.of(workload("admin-1", null, null, null, 3L, 1L, 2L)));
        // In 1W timeframe offender had 1 false alarm, while all-time has 3 total & 2 after warning:
        // false_alarm_count must remain >= false_alarms_after_warning across both offender lists.
        when(sosRepository.findTopFalseAlarmOffendersInTimeframe(any(), any(),
                eq(PageRequest.of(0, SosAnalyticsServiceImpl.MAX_USER_STATS_LIMIT))))
                .thenReturn(List.of(userCount("client-1", 1L)));
        when(sosRepository.findTopRepeatOffenderUserIds(
                eq(PageRequest.of(0, SosAnalyticsServiceImpl.MAX_USER_STATS_LIMIT))))
                .thenReturn(List.of(userCount("client-1", 2L)));
        when(sosRepository.findTopFrequentRealSosUsersInTimeframe(any(), any(),
                eq(PageRequest.of(0, SosAnalyticsServiceImpl.MAX_USER_STATS_LIMIT))))
                .thenReturn(List.of(realUserStats("client-2", 1L, 2L, now.minusDays(2))));

        when(warningRepository.aggregateStatsByUserIds(anyCollection()))
                .thenReturn(List.of(warningStats("client-1", 1L, now.minusDays(3), now.minusDays(3))));
        when(sosRepository.countAllTimeFalseAlarmsByUserIds(anyCollection()))
                .thenReturn(List.of(userCount("client-1", 3L)));
        when(sosRepository.countFalseAlarmsAfterWarningByUserIds(anyCollection()))
                .thenReturn(List.of(userCount("client-1", 2L)));
        when(userRepository.findAllById(anyCollection()))
                .thenReturn(List.of(admin1, offender, realUser));

        SosStatisticsResponse stats = service.getStatistics("1W", null, null);

        assertEquals("1W", stats.getTimeframe());
        assertEquals(4, stats.getTotalCount());
        assertEquals(1, stats.getRealSosCount());
        assertEquals(2, stats.getFalseAlarmCount());
        assertEquals(1, stats.getUnverifiedCount());
        assertEquals(4, stats.getPoints().size());
        verify(sosRepository).findMapPointsInTimeframe(any(), any(),
                eq(PageRequest.of(0, SosAnalyticsServiceImpl.MAX_MAP_POINTS)));

        assertEquals(1, stats.getAdminWorkloads().size());
        assertEquals(3, stats.getAdminWorkloads().get(0).getHandledCount());
        assertEquals(1, stats.getAdminWorkloads().get(0).getRealSosCount());
        assertEquals(2, stats.getAdminWorkloads().get(0).getFalseAlarmCount());

        assertEquals(1, stats.getFalseAlarmOffenders().size());
        SosStatisticsResponse.OffenderSummary timeframeOffender = stats.getFalseAlarmOffenders().get(0);
        assertEquals(3, timeframeOffender.getFalseAlarmCount());
        assertEquals(2, timeframeOffender.getFalseAlarmsAfterWarning());
        assertTrue(timeframeOffender.getFalseAlarmCount() >= timeframeOffender.getFalseAlarmsAfterWarning());

        assertEquals(1, stats.getRepeatOffendersAfterWarning().size());
        SosStatisticsResponse.OffenderSummary repeat = stats.getRepeatOffendersAfterWarning().get(0);
        assertEquals("client-1", repeat.getUser().getId());
        assertTrue(repeat.isRepeatOffender());
        assertTrue(repeat.isCanDirectLock());
        assertEquals(3, repeat.getFalseAlarmCount());
        assertEquals(2, repeat.getFalseAlarmsAfterWarning());

        assertEquals(1, stats.getFrequentRealSosUsers().size());
        assertEquals("client-2", stats.getFrequentRealSosUsers().get(0).getUser().getId());
        assertEquals(1, stats.getFrequentRealSosUsers().get(0).getRealSosCount());
        assertEquals(2, stats.getFrequentRealSosUsers().get(0).getTotalSosCount());
    }

    // Test Case ID: SMP-512
    // Description: Khung thời gian tùy chọn từ chối khoảng không hợp lệ; kỳ vọng: Ném BadRequestException.
    @Test
    void customTimeframeRejectsInvalidRange() {
        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> service.getStatistics("CUSTOM", LocalDate.of(2026, 5, 10), LocalDate.of(2026, 5, 1)));
        assertEquals("sos.invalid_date_range", ex.getMessage());
    }

    // Test Case ID: SMP-513
    // Description: Cảnh cáo người vi phạm lưu cảnh cáo và gửi thông báo, email; kỳ vọng: Lưu cảnh cáo; gửi thông báo và email.
    @Test
    void warnOffenderSavesWarningAndDispatchesNotificationAndEmail() {
        User admin = user("admin-1", "Admin One", ERole.admin, EUserStatus.active);
        User offender = user("client-1", "Offender", ERole.client, EUserStatus.active);

        when(userRepository.findByIdForUpdate("client-1")).thenReturn(Optional.of(offender));
        when(sosRepository.countByUserIdAndVerificationStatus("client-1", ESosVerificationStatus.FALSE_ALARM))
                .thenReturn(2L);
        when(warningRepository.findFirstByUserIdOrderBySentAtDesc("client-1")).thenReturn(Optional.empty());
        when(userRepository.findById("admin-1")).thenReturn(Optional.of(admin));
        when(warningRepository.save(any(SosFalseAlarmWarning.class))).thenAnswer(inv -> {
            SosFalseAlarmWarning w = inv.getArgument(0);
            w.setId("warn-1");
            return w;
        });

        SosOffenderDetailResponse.WarningItem item = service.warnOffender(
                "admin-1", "client-1", WarnSosOffenderRequest.builder().note("Please stop testing SOS").build());

        assertEquals("warn-1", item.getId());
        assertEquals(2, item.getFalseAlarmCountAtWarning());
        assertEquals("Please stop testing SOS", item.getNote());
        verify(activityHistoryRepository).save(any(ActivityHistory.class));
        verify(notifier).notifyFalseAlarmWarning(offender, 2L, "Please stop testing SOS");
    }

    // Test Case ID: SMP-514
    // Description: Từ chối cảnh cáo người đã bị khóa hoặc cảnh cáo trùng trong thời gian chờ; kỳ vọng: Ném lỗi, không lưu.
    @Test
    void warnOffenderRejectsLockedUserAndDuplicateWarningWithinCooldown() {
        User locked = user("client-locked", "Locked", ERole.client, EUserStatus.blocked);
        when(userRepository.findByIdForUpdate("client-locked")).thenReturn(Optional.of(locked));
        BadRequestException lockedEx = assertThrows(BadRequestException.class,
                () -> service.warnOffender("admin-1", "client-locked", null));
        assertEquals("sos.warning.user_locked", lockedEx.getMessage());

        User active = user("client-1", "Offender", ERole.client, EUserStatus.active);
        SosFalseAlarmWarning recentWarning = SosFalseAlarmWarning.builder()
                .user(active)
                .sentAt(LocalDateTime.now().minusSeconds(20))
                .build();
        when(userRepository.findByIdForUpdate("client-1")).thenReturn(Optional.of(active));
        when(sosRepository.countByUserIdAndVerificationStatus("client-1", ESosVerificationStatus.FALSE_ALARM))
                .thenReturn(2L);
        when(warningRepository.findFirstByUserIdOrderBySentAtDesc("client-1")).thenReturn(Optional.of(recentWarning));

        BadRequestException cooldownEx = assertThrows(BadRequestException.class,
                () -> service.warnOffender("admin-1", "client-1", null));
        assertEquals("sos.warning.cooldown", cooldownEx.getMessage());
        verify(warningRepository, never()).save(any());
    }

    // Test Case ID: SMP-515
    // Description: Khóa trực tiếp bỏ qua hội đồng, hủy yêu cầu đang chờ và thu hồi phiên sau commit; kỳ vọng: Tài khoản bị khóa; yêu cầu chờ bị hủy; thu hồi phiên sau khi commit.
    @Test
    void directLockBypassesBoardCancelsPendingRequestAndDefersRevokeToAfterCommit() {
        User admin = user("admin-1", "Admin One", ERole.admin, EUserStatus.active);
        User offender = user("client-1", "Repeat Offender", ERole.client, EUserStatus.active);
        SosFalseAlarmWarning firstWarning = SosFalseAlarmWarning.builder()
                .user(offender)
                .sentBy(admin)
                .sentAt(LocalDateTime.now().minusDays(2))
                .falseAlarmCountAtWarning(2)
                .build();
        AccountLockRequest pending = AccountLockRequest.builder()
                .target(offender)
                .proposer(admin)
                .status(EAccountLockRequestStatus.pending)
                .build();

        when(userRepository.findByIdForUpdate("client-1")).thenReturn(Optional.of(offender));
        when(warningRepository.findFirstByUserIdOrderBySentAtAsc("client-1")).thenReturn(Optional.of(firstWarning));
        when(sosRepository.countByUserIdAndVerificationStatusAndCreatedAtAfter(
                eq("client-1"), eq(ESosVerificationStatus.FALSE_ALARM), eq(firstWarning.getSentAt())))
                .thenReturn(1L);
        when(userRepository.findById("admin-1")).thenReturn(Optional.of(admin));
        when(lockRequestRepository.findFirstByTargetIdAndStatus("client-1", EAccountLockRequestStatus.pending))
                .thenReturn(Optional.of(pending));

        TransactionSynchronizationManager.initSynchronization();
        try {
            service.directLockOffender("admin-1", "client-1",
                    DirectLockSosOffenderRequest.builder().reason("Repeated false SOS alerts after warning").build());

            assertEquals(EUserStatus.blocked, offender.getStatus());
            assertEquals(EAccountLockRequestStatus.cancelled, pending.getStatus());
            verify(userRepository).save(offender);
            verify(lockRequestRepository).save(pending);
            verify(notifier).notifyAccountDirectlyLocked(offender, "Repeated false SOS alerts after warning");
            verify(authenticationService, never()).revokeUserAccess("client-1");

            for (TransactionSynchronization sync : TransactionSynchronizationManager.getSynchronizations()) {
                sync.afterCommit();
            }
            verify(authenticationService).revokeUserAccess("client-1");
        } finally {
            TransactionSynchronizationManager.clearSynchronization();
        }
    }

    // Test Case ID: SMP-516
    // Description: Khóa trực tiếp từ chối lý do quá ngắn hoặc rỗng; kỳ vọng: Ném lỗi.
    @Test
    void directLockRejectsShortTrimmedReasonAndBlankReason() {
        BadRequestException shortEx = assertThrows(BadRequestException.class,
                () -> service.directLockOffender("admin-1", "client-1",
                        DirectLockSosOffenderRequest.builder().reason("   short   ").build()));
        assertEquals("sos.direct_lock.reason.length", shortEx.getMessage());

        BadRequestException blankEx = assertThrows(BadRequestException.class,
                () -> service.directLockOffender("admin-1", "client-1",
                        DirectLockSosOffenderRequest.builder().reason("     ").build()));
        assertEquals("sos.direct_lock.reason.required", blankEx.getMessage());
    }

    // Test Case ID: SMP-517
    // Description: Khóa trực tiếp bị từ chối khi chưa cảnh cáo hoặc chưa tái phạm; kỳ vọng: Ném lỗi.
    @Test
    void directLockRejectedWhenUserNeverWarnedOrDidNotReoffend() {
        User offender = user("client-1", "First Timer", ERole.client, EUserStatus.active);
        when(userRepository.findByIdForUpdate("client-1")).thenReturn(Optional.of(offender));
        when(warningRepository.findFirstByUserIdOrderBySentAtAsc("client-1")).thenReturn(Optional.empty());

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> service.directLockOffender("admin-1", "client-1",
                        DirectLockSosOffenderRequest.builder().reason("Trying to lock without warning").build()));
        assertEquals("sos.direct_lock.not_eligible", ex.getMessage());
        assertFalse(offender.getStatus() == EUserStatus.blocked);
    }

    // Test Case ID: SMP-518
    // Description: Thông báo lỗi validate dùng khóa i18n trong dấu ngoặc nhọn; kỳ vọng: Mọi message dùng dạng {key}.
    @Test
    void requestValidationTemplatesUseBracedI18nKeys() {
        Validator validator = Validation.buildDefaultValidatorFactory().getValidator();

        var closeViolations = validator.validate(CloseSosRequest.builder().reasonNote("x".repeat(501)).build());
        assertEquals("{sos.note.too_long}",
                closeViolations.stream().findFirst().map(ConstraintViolation::getMessageTemplate).orElse(null));

        var warnViolations = validator.validate(WarnSosOffenderRequest.builder().note("x".repeat(1001)).build());
        assertEquals("{sos.warning.note.too_long}",
                warnViolations.stream().findFirst().map(ConstraintViolation::getMessageTemplate).orElse(null));

        var lockBlankViolations = validator.validate(DirectLockSosOffenderRequest.builder().reason("   ").build());
        assertTrue(lockBlankViolations.stream()
                .anyMatch(v -> "{sos.direct_lock.reason.required}".equals(v.getMessageTemplate())));

        var lockShortViolations = validator.validate(DirectLockSosOffenderRequest.builder().reason("too short").build());
        assertTrue(lockShortViolations.stream()
                .anyMatch(v -> "{sos.direct_lock.reason.length}".equals(v.getMessageTemplate())));
    }

    private static User user(String id, String name, ERole role, EUserStatus status) {
        User u = User.builder().fullName(name).email(id + "@test.vn").role(role).status(status).build();
        u.setId(id);
        return u;
    }

    private static TimeframeSummaryProjection summary(long total, long real, long falseAlarm) {
        return new TimeframeSummaryProjection() {
            @Override
            public Long getTotalCount() {
                return total;
            }

            @Override
            public Long getRealSosCount() {
                return real;
            }

            @Override
            public Long getFalseAlarmCount() {
                return falseAlarm;
            }
        };
    }

    private static MapPointProjection point(String id, ESosVerificationStatus verificationStatus, ESosStatus status,
            ESosResolution resolution, LocalDateTime createdAt) {
        return new MapPointProjection() {
            @Override
            public String getId() {
                return id;
            }

            @Override
            public Double getLatitude() {
                return 10.77;
            }

            @Override
            public Double getLongitude() {
                return 106.70;
            }

            @Override
            public ESosVerificationStatus getVerificationStatus() {
                return verificationStatus;
            }

            @Override
            public ESosStatus getStatus() {
                return status;
            }

            @Override
            public ESosResolution getResolution() {
                return resolution;
            }

            @Override
            public LocalDateTime getCreatedAt() {
                return createdAt;
            }
        };
    }

    private static AdminWorkloadProjection workload(String verifiedById, String acknowledgedById,
            String resolvedById, ERole resolvedByRole, long handled, long real, long falseAlarm) {
        return new AdminWorkloadProjection() {
            @Override
            public String getVerifiedById() {
                return verifiedById;
            }

            @Override
            public String getAcknowledgedById() {
                return acknowledgedById;
            }

            @Override
            public String getResolvedById() {
                return resolvedById;
            }

            @Override
            public ERole getResolvedByRole() {
                return resolvedByRole;
            }

            @Override
            public Long getHandledCount() {
                return handled;
            }

            @Override
            public Long getRealSosCount() {
                return real;
            }

            @Override
            public Long getFalseAlarmCount() {
                return falseAlarm;
            }
        };
    }

    private static UserCountProjection userCount(String userId, long count) {
        return new UserCountProjection() {
            @Override
            public String getUserId() {
                return userId;
            }

            @Override
            public Long getCount() {
                return count;
            }
        };
    }

    private static WarningStatsProjection warningStats(String userId, long count, LocalDateTime first,
            LocalDateTime last) {
        return new WarningStatsProjection() {
            @Override
            public String getUserId() {
                return userId;
            }

            @Override
            public Long getWarningCount() {
                return count;
            }

            @Override
            public LocalDateTime getFirstWarnedAt() {
                return first;
            }

            @Override
            public LocalDateTime getLastWarnedAt() {
                return last;
            }
        };
    }

    private static RealUserStatsProjection realUserStats(String userId, long real, long total,
            LocalDateTime lastSosAt) {
        return new RealUserStatsProjection() {
            @Override
            public String getUserId() {
                return userId;
            }

            @Override
            public Long getRealSosCount() {
                return real;
            }

            @Override
            public Long getTotalSosCount() {
                return total;
            }

            @Override
            public LocalDateTime getLastSosAt() {
                return lastSosAt;
            }
        };
    }
}
