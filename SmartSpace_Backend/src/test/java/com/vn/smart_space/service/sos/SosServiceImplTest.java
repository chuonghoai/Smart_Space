package com.vn.smart_space.service.sos;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyCollection;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.security.access.AccessDeniedException;

import com.vn.smart_space.consts.EEmergencyContactConsent;
import com.vn.smart_space.consts.EEmergencyContactStatus;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.consts.ESosClientCloseReason;
import com.vn.smart_space.consts.ESosResolution;
import com.vn.smart_space.consts.ESosStatus;
import com.vn.smart_space.consts.ESosVerificationStatus;
import com.vn.smart_space.consts.EUserStatus;
import com.vn.smart_space.dto.PageResponse;
import com.vn.smart_space.dto.request.sos.CloseSosRequest;
import com.vn.smart_space.dto.request.sos.ResolveSosRequest;
import com.vn.smart_space.dto.request.sos.SosLocationRequest;
import com.vn.smart_space.dto.request.sos.StartSosRequest;
import com.vn.smart_space.dto.response.sos.SosAlertResponse;
import com.vn.smart_space.dto.response.sos.SosCountsResponse;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.exception.ConflictException;
import com.vn.smart_space.exception.UnauthorizedException;
import com.vn.smart_space.model.EmergencyContact;
import com.vn.smart_space.model.SosAlert;
import com.vn.smart_space.model.SosLocationPoint;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.EmergencyContactRepository;
import com.vn.smart_space.repository.SosAlertRepository;
import com.vn.smart_space.repository.SosLocationPointRepository;
import com.vn.smart_space.repository.UserRepository;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;

@ExtendWith(MockitoExtension.class)
class SosServiceImplTest {

    @Mock
    SosAlertRepository sosRepository;
    @Mock
    SosLocationPointRepository pointRepository;
    @Mock
    UserRepository userRepository;
    @Mock
    EmergencyContactRepository contactRepository;
    @Mock
    SosNotifier notifier;
    @Mock
    SosRateLimitService rateLimitService;

    @InjectMocks
    SosServiceImpl service;

    // Test Case ID: SMP-481
    // Description: Bắt đầu SOS báo các Admin đang hoạt động và người liên hệ dùng app, không gửi SMS; kỳ vọng: Tạo SOS mở; Admin và người liên hệ trong app được báo; không gửi SMS.
    @Test
    void startNotifiesActiveAdminsAndAppContactsWithoutSms() {
        User owner = user("owner", ERole.client, EUserStatus.active);
        User linked = user("linked", ERole.client, EUserStatus.active);
        User admin = user("admin", ERole.admin, EUserStatus.active);
        User lockedAdmin = user("admin-locked", ERole.admin, EUserStatus.blocked);
        EmergencyContact appContact = contact(owner, linked, EEmergencyContactConsent.APP, "84900000001");
        EmergencyContact phoneContact = contact(owner, null, EEmergencyContactConsent.SELF_DECLARED, "84900000002");

        when(userRepository.findByIdForUpdate("owner")).thenReturn(Optional.of(owner));
        when(sosRepository.findByUserAndStatuses(eq("owner"), anyCollection())).thenReturn(List.of());
        when(rateLimitService.getRemainingCooldownSeconds("owner")).thenReturn(0L);
        when(contactRepository.findByOwnerAndStatus("owner", EEmergencyContactStatus.ACCEPTED))
                .thenReturn(List.of(appContact, phoneContact));
        when(userRepository.findByRole(ERole.admin)).thenReturn(List.of(admin, lockedAdmin));
        when(sosRepository.saveAndFlush(any(SosAlert.class))).thenAnswer(inv -> {
            SosAlert saved = inv.getArgument(0);
            saved.setId("sos-1");
            return saved;
        });

        SosAlertResponse response = service.start("owner", startRequest());

        assertEquals("sos-1", response.getId());
        assertEquals("ACTIVE", response.getStatus());
        assertEquals(2, response.getNotifiedContacts());
        verify(pointRepository).save(any(SosLocationPoint.class));

        @SuppressWarnings("unchecked")
        ArgumentCaptor<List<User>> admins = ArgumentCaptor.forClass(List.class);
        @SuppressWarnings("unchecked")
        ArgumentCaptor<List<User>> appContacts = ArgumentCaptor.forClass(List.class);
        verify(notifier).notifyStarted(any(), eq(owner), admins.capture(), appContacts.capture());
        assertEquals(List.of(admin), admins.getValue());
        assertEquals(List.of(linked), appContacts.getValue());
    }

    // Test Case ID: SMP-482
    // Description: Gửi SOS khi đang có SOS mở trả lại SOS cũ và chỉ cập nhật vị trí; kỳ vọng: Trả SOS cũ, phát cập nhật vị trí, không báo động lại.
    @Test
    void startWhileOpenReturnsSameSosAndNotifiesLocationWithoutAlertingAgain() {
        User owner = user("owner", ERole.client, EUserStatus.active);
        User admin = user("admin", ERole.admin, EUserStatus.active);
        SosAlert open = sos("sos-1", owner, ESosStatus.ACTIVE, LocalDateTime.now().minusSeconds(30));

        when(userRepository.findByIdForUpdate("owner")).thenReturn(Optional.of(owner));
        when(sosRepository.findByUserAndStatuses(eq("owner"), anyCollection())).thenReturn(List.of(open));
        when(userRepository.findByRole(ERole.admin)).thenReturn(List.of(admin));
        when(contactRepository.findByOwnerAndStatus("owner", EEmergencyContactStatus.ACCEPTED))
                .thenReturn(List.of());

        SosAlertResponse response = service.start("owner", startRequest());

        assertEquals("sos-1", response.getId());
        assertEquals(10.5, open.getLatitude());
        verify(notifier, never()).notifyStarted(any(), any(), anyList(), anyList());
        verify(notifier).notifyLocation(any(), anyCollection());
    }

    // Test Case ID: SMP-483
    // Description: Tài khoản bị khóa không gửi được SOS; kỳ vọng: Ném lỗi Forbidden.
    @Test
    void startByLockedAccountIsForbidden() {
        when(userRepository.findByIdForUpdate("owner"))
                .thenReturn(Optional.of(user("owner", ERole.client, EUserStatus.blocked)));

        assertThrows(AccessDeniedException.class, () -> service.start("owner", startRequest()));
    }

    // Test Case ID: SMP-484
    // Description: Cập nhật vị trí gửi quá sớm bị bỏ qua; kỳ vọng: Lần thứ hai không được lưu.
    @Test
    void locationUpdateSentTooSoonIsIgnored() {
        User owner = user("owner", ERole.client, EUserStatus.active);
        SosAlert open = sos("sos-1", owner, ESosStatus.ACTIVE, LocalDateTime.now().minusSeconds(2));
        when(sosRepository.lockById("sos-1")).thenReturn(Optional.of(open));
        when(sosRepository.findDetail("sos-1")).thenReturn(Optional.of(open));

        service.updateLocation("owner", "sos-1", new SosLocationRequest(11.0, 107.0, 5.0));

        assertEquals(1.0, open.getLatitude());
        verify(pointRepository, never()).save(any());
        verify(notifier, never()).notifyLocation(any(), anyCollection());
    }

    // Test Case ID: SMP-485
    // Description: Người khác không được báo an toàn thay chủ SOS; kỳ vọng: Ném lỗi Forbidden.
    @Test
    void markSafeBySomeoneElseIsForbidden() {
        SosAlert open = sos("sos-1", user("owner", ERole.client, EUserStatus.active), ESosStatus.ACTIVE,
                LocalDateTime.now());
        when(sosRepository.lockById("sos-1")).thenReturn(Optional.of(open));
        when(sosRepository.findDetail("sos-1")).thenReturn(Optional.of(open));

        assertThrows(AccessDeniedException.class, () -> service.markSafe("stranger", "sos-1", null));
        assertTrue(open.getStatus().isOpen());
    }

    // Test Case ID: SMP-486
    // Description: Báo an toàn lưu lý do của client và để SOS ở trạng thái chưa xác minh; kỳ vọng: SOS đóng với lý do đã lưu, chờ Admin xác minh.
    @Test
    void markSafeSavesClientReasonAndRemainsUnverified() {
        User owner = user("owner", ERole.client, EUserStatus.active);
        User admin = user("admin-1", ERole.admin, EUserStatus.active);
        SosAlert open = sos("sos-1", owner, ESosStatus.ACTIVE, LocalDateTime.now());
        when(sosRepository.lockById("sos-1")).thenReturn(Optional.of(open));
        when(sosRepository.findDetail("sos-1")).thenReturn(Optional.of(open));
        when(userRepository.findByRole(ERole.admin)).thenReturn(List.of(admin));
        when(contactRepository.findByOwnerAndStatus("owner", EEmergencyContactStatus.ACCEPTED))
                .thenReturn(List.of());

        SosAlertResponse res = service.markSafe("owner", "sos-1",
                CloseSosRequest.builder().reasonType("FALSE_ALARM").reasonNote("  Pressed by mistake ").build());

        assertEquals("RESOLVED", res.getStatus());
        assertEquals(ESosResolution.SAFE_BY_USER.name(), res.getResolution());
        assertEquals(ESosClientCloseReason.FALSE_ALARM.name(), res.getClientCloseReason());
        assertEquals("Pressed by mistake", res.getClientCloseNote());
        assertEquals(ESosVerificationStatus.UNVERIFIED.name(), res.getVerificationStatus());
    }

    // Test Case ID: SMP-487
    // Description: Tiếp nhận SOS lần hai báo xung đột kèm tên Admin đã nhận; kỳ vọng: Ném Conflict kèm tên Admin đã tiếp nhận.
    @Test
    void acknowledgeTwiceThrowsConflictWithAcceptingAdminName() {
        User owner = user("owner", ERole.client, EUserStatus.active);
        User adminA = user("admin-a", ERole.admin, EUserStatus.active);
        adminA.setFullName("Admin Alpha");
        SosAlert taken = sos("sos-1", owner, ESosStatus.ACKNOWLEDGED, LocalDateTime.now());
        taken.setAcknowledgedBy(adminA);
        when(sosRepository.lockById("sos-1")).thenReturn(Optional.of(taken));
        when(sosRepository.findDetail("sos-1")).thenReturn(Optional.of(taken));

        ConflictException ex = assertThrows(ConflictException.class, () -> service.acknowledge("admin-b", "sos-1"));
        assertEquals("sos.already_acknowledged", ex.getMessage());
        assertEquals("Admin Alpha", ex.getArgs()[0]);
    }

    // Test Case ID: SMP-488
    // Description: Admin khác hoàn tất SOS đã được người khác tiếp nhận bị từ chối; kỳ vọng: Ném Conflict.
    @Test
    void resolveByDifferentAdminWhenAlreadyAcknowledgedThrowsConflict() {
        User owner = user("owner", ERole.client, EUserStatus.active);
        User adminA = user("admin-a", ERole.admin, EUserStatus.active);
        adminA.setFullName("Admin Alpha");
        SosAlert taken = sos("sos-1", owner, ESosStatus.ACKNOWLEDGED, LocalDateTime.now());
        taken.setAcknowledgedBy(adminA);
        when(sosRepository.lockById("sos-1")).thenReturn(Optional.of(taken));
        when(sosRepository.findDetail("sos-1")).thenReturn(Optional.of(taken));

        ConflictException ex = assertThrows(ConflictException.class,
                () -> service.resolve("admin-b", "sos-1", ResolveSosRequest.builder().falseAlarm(false).build()));
        assertEquals("sos.resolve.assigned_to_other", ex.getMessage());
        assertEquals("Admin Alpha", ex.getArgs()[0]);
    }

    // Test Case ID: SMP-489
    // Description: Xác minh SOS do client tự đóng ghi kết luận và phát sự kiện đã xác minh; kỳ vọng: Lưu kết luận; phát sự kiện VERIFIED.
    @Test
    void verifyClientClosedUnverifiedSosSetsVerdictAndBroadcastsVerified() {
        User owner = user("owner", ERole.client, EUserStatus.active);
        User admin = user("admin-1", ERole.admin, EUserStatus.active);
        SosAlert closed = sos("sos-1", owner, ESosStatus.RESOLVED, LocalDateTime.now());
        closed.setResolution(ESosResolution.SAFE_BY_USER);
        closed.setResolvedAt(LocalDateTime.now().minusMinutes(5));
        closed.setClientCloseReason(ESosClientCloseReason.FALSE_ALARM);
        closed.setClientCloseNote("Pocket dial");
        closed.setVerificationStatus(ESosVerificationStatus.UNVERIFIED);

        when(sosRepository.lockById("sos-1")).thenReturn(Optional.of(closed));
        when(sosRepository.findDetail("sos-1")).thenReturn(Optional.of(closed));
        when(userRepository.findById("admin-1")).thenReturn(Optional.of(admin));
        when(rateLimitService.getFalseAlarmCooldownSeconds()).thenReturn(1800L);
        when(userRepository.findByRole(ERole.admin)).thenReturn(List.of(admin));
        when(contactRepository.findByOwnerAndStatus("owner", EEmergencyContactStatus.ACCEPTED))
                .thenReturn(List.of());

        SosAlertResponse res = service.verify("admin-1", "sos-1",
                ResolveSosRequest.builder().falseAlarm(true).note("Confirmed false alarm").build());

        assertEquals(ESosVerificationStatus.FALSE_ALARM.name(), res.getVerificationStatus());
        assertEquals("admin-1", res.getVerifiedBy().getId());
        assertEquals("Confirmed false alarm", res.getVerificationNote());
        assertEquals("Pocket dial", res.getClientCloseNote());
        verify(rateLimitService).recordCooldown("owner", ESosResolution.FALSE_ALARM);
        verify(notifier).notifyVerified(any(), anyCollection());
    }

    // Test Case ID: SMP-490
    // Description: SOS cũ bị kết luận báo động giả thì không áp thời gian chờ; kỳ vọng: Không ghi cooldown mới.
    @Test
    void verifyOldSosMarkedFalseAlarmSkipsCooldown() {
        User owner = user("owner", ERole.client, EUserStatus.active);
        User admin = user("admin-1", ERole.admin, EUserStatus.active);
        SosAlert oldClosed = sos("sos-old", owner, ESosStatus.RESOLVED, LocalDateTime.now().minusHours(2));
        oldClosed.setResolution(ESosResolution.SAFE_BY_USER);
        oldClosed.setResolvedAt(LocalDateTime.now().minusHours(2));
        oldClosed.setVerificationStatus(ESosVerificationStatus.UNVERIFIED);

        when(sosRepository.lockById("sos-old")).thenReturn(Optional.of(oldClosed));
        when(sosRepository.findDetail("sos-old")).thenReturn(Optional.of(oldClosed));
        when(userRepository.findById("admin-1")).thenReturn(Optional.of(admin));
        when(rateLimitService.getFalseAlarmCooldownSeconds()).thenReturn(1800L);
        when(userRepository.findByRole(ERole.admin)).thenReturn(List.of(admin));
        when(contactRepository.findByOwnerAndStatus("owner", EEmergencyContactStatus.ACCEPTED))
                .thenReturn(List.of());

        SosAlertResponse res = service.verify("admin-1", "sos-old",
                ResolveSosRequest.builder().falseAlarm(true).build());

        assertEquals(ESosVerificationStatus.FALSE_ALARM.name(), res.getVerificationStatus());
        verify(rateLimitService, never()).recordCooldown(any(), any());
    }

    // Test Case ID: SMP-491
    // Description: Tiếp nhận, hoàn tất, xác minh từ chối người gọi bị khóa hoặc không phải Admin; kỳ vọng: Các thao tác đều bị từ chối.
    @Test
    void acknowledgeResolveAndVerifyRejectBlockedOrNonAdminCaller() {
        User owner = user("owner", ERole.client, EUserStatus.active);
        User blockedAdmin = user("admin-blocked", ERole.admin, EUserStatus.blocked);
        User nonAdmin = user("client-caller", ERole.client, EUserStatus.active);

        SosAlert active = sos("sos-1", owner, ESosStatus.ACTIVE, LocalDateTime.now());
        when(sosRepository.lockById("sos-1")).thenReturn(Optional.of(active));
        when(sosRepository.findDetail("sos-1")).thenReturn(Optional.of(active));
        when(userRepository.findById("admin-blocked")).thenReturn(Optional.of(blockedAdmin));
        when(userRepository.findById("client-caller")).thenReturn(Optional.of(nonAdmin));

        assertThrows(UnauthorizedException.class, () -> service.acknowledge("admin-blocked", "sos-1"));
        assertThrows(UnauthorizedException.class,
                () -> service.resolve("client-caller", "sos-1", ResolveSosRequest.builder().falseAlarm(false).build()));

        SosAlert closedUnverified = sos("sos-2", owner, ESosStatus.RESOLVED, LocalDateTime.now());
        closedUnverified.setVerificationStatus(ESosVerificationStatus.UNVERIFIED);
        when(sosRepository.lockById("sos-2")).thenReturn(Optional.of(closedUnverified));
        when(sosRepository.findDetail("sos-2")).thenReturn(Optional.of(closedUnverified));

        assertThrows(UnauthorizedException.class,
                () -> service.verify("admin-blocked", "sos-2", ResolveSosRequest.builder().falseAlarm(true).build()));
    }

    // Test Case ID: SMP-492
    // Description: Xác minh SOS đã xác minh bị từ chối; kỳ vọng: Ném lỗi, không ghi đè.
    @Test
    void verifyAlreadyVerifiedSosIsRejected() {
        User owner = user("owner", ERole.client, EUserStatus.active);
        SosAlert verified = sos("sos-1", owner, ESosStatus.RESOLVED, LocalDateTime.now());
        verified.setVerificationStatus(ESosVerificationStatus.REAL_SOS);
        when(sosRepository.lockById("sos-1")).thenReturn(Optional.of(verified));
        when(sosRepository.findDetail("sos-1")).thenReturn(Optional.of(verified));

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> service.verify("admin-1", "sos-1", ResolveSosRequest.builder().falseAlarm(false).build()));
        assertEquals("sos.already_verified", ex.getMessage());
    }

    // Test Case ID: SMP-493
    // Description: Lịch sử SOS của client trả kết quả phân trang; kỳ vọng: Trả đúng trang lịch sử của chính client.
    @Test
    void getMyHistoryReturnsPaginatedClientAlerts() {
        User owner = user("owner", ERole.client, EUserStatus.active);
        SosAlert closed = sos("sos-1", owner, ESosStatus.RESOLVED, LocalDateTime.now());
        when(sosRepository.findByUserIdAndStatusIn(eq("owner"), eq(List.of(ESosStatus.RESOLVED)), any(Pageable.class)))
                .thenReturn(new PageImpl<>(List.of(closed)));

        PageResponse<SosAlertResponse> page = service.getMyHistory("owner", "resolved", 1, 20);
        assertEquals(1, page.getTotalElements());
        assertEquals("sos-1", page.getContent().get(0).getId());
    }

    // Test Case ID: SMP-494
    // Description: Đếm SOS đang mở, chưa xác minh và người vi phạm lặp lại; kỳ vọng: Trả đúng 3 bộ đếm.
    @Test
    void countsReturnsOpenUnverifiedAndRepeatOffenderCounts() {
        when(sosRepository.countByStatusIn(anyCollection())).thenReturn(2L);
        when(sosRepository.countUnverifiedByStatus(ESosStatus.RESOLVED, ESosVerificationStatus.UNVERIFIED))
                .thenReturn(3L);
        when(sosRepository.countActiveRepeatOffenders(ESosVerificationStatus.FALSE_ALARM, EUserStatus.active))
                .thenReturn(4L);

        SosCountsResponse counts = service.counts();
        assertEquals(2L, counts.getCount());
        assertEquals(2L, counts.getOpenCount());
        assertEquals(3L, counts.getUnverifiedCount());
        assertEquals(4L, counts.getRepeatOffenderCount());
    }

    // Test Case ID: SMP-495
    // Description: Chỉ chủ SOS hoặc người liên hệ đã chấp nhận được xem SOS; kỳ vọng: Người lạ bị từ chối.
    @Test
    void onlyOwnerOrAcceptedContactCanViewSos() {
        User owner = user("owner", ERole.client, EUserStatus.active);
        SosAlert open = sos("sos-1", owner, ESosStatus.ACTIVE, LocalDateTime.now());
        when(sosRepository.findDetail("sos-1")).thenReturn(Optional.of(open));
        when(pointRepository.findTop200BySosAlertIdOrderByRecordedAtDesc("sos-1")).thenReturn(List.of());
        when(contactRepository.existsByOwnerIdAndLinkedUserIdAndStatus("owner", "guardian",
                EEmergencyContactStatus.ACCEPTED)).thenReturn(true);
        when(contactRepository.existsByOwnerIdAndLinkedUserIdAndStatus("owner", "stranger",
                EEmergencyContactStatus.ACCEPTED)).thenReturn(false);

        SosAlertResponse ownerView = service.getForViewer("owner", "sos-1");
        assertEquals("sos-1", ownerView.getId());
        assertEquals(List.of(), ownerView.getTrack());
        assertEquals("sos-1", service.getForViewer("guardian", "sos-1").getId());
        assertThrows(AccessDeniedException.class, () -> service.getForViewer("stranger", "sos-1"));
    }

    // Test Case ID: SMP-496
    // Description: Admin hoàn tất SOS đóng SOS và chỉ truy vấn người nhận một lần; kỳ vọng: SOS đóng; danh sách người nhận được truy vấn đúng một lần.
    @Test
    void resolveByAdminClosesSosAndQueriesRecipientsOnce() {
        User owner = user("owner", ERole.client, EUserStatus.active);
        User admin = user("admin", ERole.admin, EUserStatus.active);
        SosAlert open = sos("sos-1", owner, ESosStatus.ACKNOWLEDGED, LocalDateTime.now());
        open.setAcknowledgedBy(admin);

        when(sosRepository.lockById("sos-1")).thenReturn(Optional.of(open));
        when(sosRepository.findDetail("sos-1")).thenReturn(Optional.of(open));
        when(userRepository.findById("admin")).thenReturn(Optional.of(admin));
        when(userRepository.findByRole(ERole.admin)).thenReturn(List.of(admin));
        when(contactRepository.findByOwnerAndStatus("owner", EEmergencyContactStatus.ACCEPTED))
                .thenReturn(List.of());

        SosAlertResponse response = service.resolve("admin", "sos-1",
                ResolveSosRequest.builder().falseAlarm(true).note("  Accidental trigger  ").build());

        assertEquals("RESOLVED", response.getStatus());
        assertEquals(ESosResolution.FALSE_ALARM.name(), response.getResolution());
        assertEquals(ESosVerificationStatus.FALSE_ALARM.name(), response.getVerificationStatus());
        assertEquals("admin", response.getVerifiedBy().getId());
        assertEquals("Accidental trigger", response.getResolutionNote());
        assertEquals("Accidental trigger", response.getVerificationNote());
        verify(userRepository, times(1)).findByRole(ERole.admin);
        verify(contactRepository, times(1)).findByOwnerAndStatus("owner", EEmergencyContactStatus.ACCEPTED);
        verify(rateLimitService).recordCooldown("owner", ESosResolution.FALSE_ALARM);
        verify(notifier).notifyResolved(any(), eq(owner), eq("false_alarm"), eq(true), anyList(), anyList(),
                anyCollection());
    }

    // Test Case ID: SMP-497
    // Description: Gửi SOS trong thời gian chờ bị chặn; kỳ vọng: Ném lỗi kèm thời gian còn lại.
    @Test
    void startBlockedDuringCooldown() {
        User owner = user("owner", ERole.client, EUserStatus.active);
        when(userRepository.findByIdForUpdate("owner")).thenReturn(Optional.of(owner));
        when(sosRepository.findByUserAndStatuses(eq("owner"), anyCollection())).thenReturn(List.of());
        when(rateLimitService.getRemainingCooldownSeconds("owner")).thenReturn(125L);

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> service.start("owner", startRequest()));
        assertEquals("sos.cooldown.minutes", ex.getMessage());
        assertEquals(3L, ex.getArgs()[0]);
        verify(sosRepository, never()).saveAndFlush(any());
    }

    // Test Case ID: SMP-498
    // Description: Chỉ có người liên hệ tự khai báo vẫn tạo SOS và báo Admin; kỳ vọng: SOS được tạo; Admin được báo.
    @Test
    void startWithOnlySelfDeclaredContactsStillCreatesSosAndNotifiesAdmins() {
        User owner = user("owner", ERole.client, EUserStatus.active);
        User admin = user("admin", ERole.admin, EUserStatus.active);
        EmergencyContact phoneContact = contact(owner, null, EEmergencyContactConsent.SELF_DECLARED, "84900000002");

        when(userRepository.findByIdForUpdate("owner")).thenReturn(Optional.of(owner));
        when(sosRepository.findByUserAndStatuses(eq("owner"), anyCollection())).thenReturn(List.of());
        when(rateLimitService.getRemainingCooldownSeconds("owner")).thenReturn(0L);
        when(contactRepository.findByOwnerAndStatus("owner", EEmergencyContactStatus.ACCEPTED))
                .thenReturn(List.of(phoneContact));
        when(userRepository.findByRole(ERole.admin)).thenReturn(List.of(admin));
        when(sosRepository.saveAndFlush(any(SosAlert.class))).thenAnswer(inv -> {
            SosAlert saved = inv.getArgument(0);
            saved.setId("sos-2");
            return saved;
        });

        SosAlertResponse response = service.start("owner", startRequest());

        assertEquals("sos-2", response.getId());
        assertEquals("ACTIVE", response.getStatus());
        assertEquals(1, response.getNotifiedContacts());
        verify(notifier).notifyStarted(any(), eq(owner), eq(List.of(admin)), eq(List.of()));
    }

    // Test Case ID: SMP-499
    // Description: Hoàn tất SOS đã đóng bị từ chối; kỳ vọng: Ném lỗi.
    @Test
    void resolveAlreadyClosedSosIsRejected() {
        SosAlert closed = sos("sos-1", user("owner", ERole.client, EUserStatus.active), ESosStatus.RESOLVED,
                LocalDateTime.now());
        when(sosRepository.lockById("sos-1")).thenReturn(Optional.of(closed));
        when(sosRepository.findDetail("sos-1")).thenReturn(Optional.of(closed));

        assertThrows(BadRequestException.class,
                () -> service.resolve("admin", "sos-1", ResolveSosRequest.builder().falseAlarm(false).build()));
    }

    // Helpers

    private static StartSosRequest startRequest() {
        return StartSosRequest.builder().latitude(10.5).longitude(106.7).accuracy(8.0).build();
    }

    private static User user(String id, ERole role, EUserStatus status) {
        User user = User.builder().fullName(id).role(role).status(status).build();
        user.setId(id);
        return user;
    }

    private static EmergencyContact contact(User owner, User linked, EEmergencyContactConsent channel, String phone) {
        return EmergencyContact.builder()
                .owner(owner)
                .linkedUser(linked)
                .consentChannel(channel)
                .status(EEmergencyContactStatus.ACCEPTED)
                .phone(phone)
                .name("contact")
                .priority(0)
                .build();
    }

    private static SosAlert sos(String id, User owner, ESosStatus status, LocalDateTime lastLocationAt) {
        SosAlert sos = SosAlert.builder()
                .user(owner)
                .status(status)
                .latitude(1.0)
                .longitude(2.0)
                .lastLocationAt(lastLocationAt)
                .build();
        sos.setId(id);
        return sos;
    }
}
