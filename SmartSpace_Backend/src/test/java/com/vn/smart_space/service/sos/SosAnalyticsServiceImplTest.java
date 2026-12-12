package com.vn.smart_space.service.sos;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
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

import com.vn.smart_space.consts.EAccountLockRequestStatus;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.consts.ESosStatus;
import com.vn.smart_space.consts.ESosVerificationStatus;
import com.vn.smart_space.consts.EUserStatus;
import com.vn.smart_space.dto.request.sos.DirectLockSosOffenderRequest;
import com.vn.smart_space.dto.request.sos.WarnSosOffenderRequest;
import com.vn.smart_space.dto.response.sos.SosOffenderDetailResponse;
import com.vn.smart_space.dto.response.sos.SosStatisticsResponse;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.model.AccountLockRequest;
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

    @Test
    void getStatisticsAggregatesCountsWorkloadsOffendersAndRealUsers() {
        User admin1 = user("admin-1", "Admin One", ERole.admin, EUserStatus.active);
        User offender = user("client-1", "False User", ERole.client, EUserStatus.active);
        User realUser = user("client-2", "Real User", ERole.client, EUserStatus.active);

        LocalDateTime now = LocalDateTime.now();
        SosAlert falseBeforeWarning = alert("sos-1", offender, admin1, ESosVerificationStatus.FALSE_ALARM,
                now.minusDays(5));
        SosAlert falseAfterWarning = alert("sos-2", offender, admin1, ESosVerificationStatus.FALSE_ALARM,
                now.minusDays(1));
        SosAlert realAlert = alert("sos-3", realUser, admin1, ESosVerificationStatus.REAL_SOS, now.minusDays(2));
        SosAlert unverifiedAlert = alert("sos-4", realUser, null, ESosVerificationStatus.UNVERIFIED, now.minusHours(2));

        SosFalseAlarmWarning warning = SosFalseAlarmWarning.builder()
                .user(offender)
                .sentBy(admin1)
                .falseAlarmCountAtWarning(1)
                .sentAt(now.minusDays(3))
                .build();
        warning.setId("warn-1");

        when(sosRepository.findInTimeframe(any(), any()))
                .thenReturn(List.of(unverifiedAlert, falseAfterWarning, realAlert, falseBeforeWarning));
        when(warningRepository.findAllWithUserOrderBySentAtAsc()).thenReturn(List.of(warning));
        when(sosRepository.findFalseAlarmsOfWarnedUsers(ESosVerificationStatus.FALSE_ALARM))
                .thenReturn(List.of(falseBeforeWarning, falseAfterWarning));

        SosStatisticsResponse stats = service.getStatistics("1M", null, null);

        assertEquals("1M", stats.getTimeframe());
        assertEquals(4, stats.getTotalCount());
        assertEquals(1, stats.getRealSosCount());
        assertEquals(2, stats.getFalseAlarmCount());
        assertEquals(1, stats.getUnverifiedCount());
        assertEquals(4, stats.getPoints().size());

        assertEquals(1, stats.getAdminWorkloads().size());
        assertEquals(3, stats.getAdminWorkloads().get(0).getHandledCount());
        assertEquals(1, stats.getAdminWorkloads().get(0).getRealSosCount());
        assertEquals(2, stats.getAdminWorkloads().get(0).getFalseAlarmCount());

        assertEquals(1, stats.getRepeatOffendersAfterWarning().size());
        SosStatisticsResponse.OffenderSummary repeat = stats.getRepeatOffendersAfterWarning().get(0);
        assertEquals("client-1", repeat.getUser().getId());
        assertTrue(repeat.isRepeatOffender());
        assertTrue(repeat.isCanDirectLock());
        assertEquals(1, repeat.getFalseAlarmsAfterWarning());

        assertEquals(1, stats.getFrequentRealSosUsers().size());
        assertEquals("client-2", stats.getFrequentRealSosUsers().get(0).getUser().getId());
        assertEquals(1, stats.getFrequentRealSosUsers().get(0).getRealSosCount());
    }

    @Test
    void customTimeframeRejectsInvalidRange() {
        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> service.getStatistics("CUSTOM", LocalDate.of(2026, 5, 10), LocalDate.of(2026, 5, 1)));
        assertEquals("sos.invalid_date_range", ex.getMessage());
    }

    @Test
    void warnOffenderSavesWarningAndDispatchesNotificationAndEmail() {
        User admin = user("admin-1", "Admin One", ERole.admin, EUserStatus.active);
        User offender = user("client-1", "Offender", ERole.client, EUserStatus.active);

        when(userRepository.findByIdForUpdate("client-1")).thenReturn(Optional.of(offender));
        when(sosRepository.countByUserIdAndVerificationStatus("client-1", ESosVerificationStatus.FALSE_ALARM))
                .thenReturn(2L);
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

    @Test
    void directLockBypassesBoardCancelsPendingRequestAndRevokesAccess() {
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

        service.directLockOffender("admin-1", "client-1",
                DirectLockSosOffenderRequest.builder().reason("Repeated false SOS alerts after warning").build());

        assertEquals(EUserStatus.blocked, offender.getStatus());
        assertEquals(EAccountLockRequestStatus.cancelled, pending.getStatus());
        verify(userRepository).save(offender);
        verify(lockRequestRepository).save(pending);
        verify(authenticationService).revokeUserAccess("client-1");
        verify(notifier).notifyAccountDirectlyLocked(offender, "Repeated false SOS alerts after warning");
    }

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

    private static User user(String id, String name, ERole role, EUserStatus status) {
        User u = User.builder().fullName(name).email(id + "@test.vn").role(role).status(status).build();
        u.setId(id);
        return u;
    }

    private static SosAlert alert(String id, User sender, User verifier, ESosVerificationStatus verdict,
            LocalDateTime createdAt) {
        SosAlert a = SosAlert.builder()
                .user(sender)
                .status(ESosStatus.RESOLVED)
                .verificationStatus(verdict)
                .verifiedBy(verifier)
                .latitude(10.77)
                .longitude(106.70)
                .lastLocationAt(createdAt)
                .build();
        a.setId(id);
        a.setCreatedAt(createdAt);
        return a;
    }
}
