package com.vn.smart_space.service.delegation;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.data.domain.Pageable;

import com.vn.smart_space.consts.EDelegationStatus;
import com.vn.smart_space.consts.EReportSeverity;
import com.vn.smart_space.consts.EReportStatus;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.consts.EUserStatus;
import com.vn.smart_space.dto.request.delegation.CreateDelegationRequest;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.model.Report;
import com.vn.smart_space.model.ReportDelegation;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.ReportDelegationRepository;
import com.vn.smart_space.repository.ReportRepository;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.service.conversation.IConversationService;
import com.vn.smart_space.service.i18n.MessageService;

@ExtendWith(MockitoExtension.class)
class ReportDelegationExpiryTest {

    @Mock
    ReportDelegationRepository delegationRepository;
    @Mock
    ReportRepository reportRepository;
    @Mock
    UserRepository userRepository;
    @Mock
    MessageService messageService;
    @Mock
    DelegationNotifier notifier;
    @Mock
    IConversationService conversationService;

    @InjectMocks
    ReportDelegationServiceImpl delegationService;

    private static User staff(String id) {
        User u = User.builder().fullName("Staff " + id).email(id + "@test.com")
                .role(ERole.staff).status(EUserStatus.active).build();
        u.setId(id);
        return u;
    }

    private static Report processingReport(User assignee) {
        Report r = Report.builder().title("Đèn hành lang hỏng").status(EReportStatus.processing)
                .severity(EReportSeverity.medium).assignedStaff(assignee).build();
        r.setId("rep-1");
        return r;
    }

    private static ReportDelegation pending(Report report, User requester, User helper, LocalDateTime expiresAt) {
        ReportDelegation d = ReportDelegation.builder().report(report).requester(requester).helper(helper)
                .status(EDelegationStatus.PENDING).severity(report.getSeverity()).expiresAt(expiresAt).build();
        d.setId("del-1");
        return d;
    }

    // Test Case ID: SMP-416
    // Description: Tạo yêu cầu nhờ làm giùm lưu trạng thái PENDING với hạn đúng 24 giờ kể từ lúc tạo và gửi thông báo cho đồng nghiệp.
    @Test
    @DisplayName("Tạo yêu cầu nhờ làm giùm ở trạng thái PENDING, hết hạn sau 24 giờ và báo cho đồng nghiệp")
    void createStoresPendingRequestExpiringAfterTwentyFourHours() {
        User requester = staff("s-requester");
        User helper = staff("s-helper");
        Report report = processingReport(requester);
        when(reportRepository.findByIdForUpdate("rep-1")).thenReturn(Optional.of(report));
        when(delegationRepository.findFirstByReportIdAndStatusInOrderByCreatedAtDesc(eq("rep-1"), any()))
                .thenReturn(Optional.empty());
        when(userRepository.findByIdAndRole("s-helper", ERole.staff)).thenReturn(Optional.of(helper));
        when(delegationRepository.save(any(ReportDelegation.class))).thenAnswer(inv -> inv.getArgument(0));

        LocalDateTime before = LocalDateTime.now();
        delegationService.create("s-requester",
                CreateDelegationRequest.builder().reportId("rep-1").helperId("s-helper").build());
        LocalDateTime after = LocalDateTime.now();

        ArgumentCaptor<ReportDelegation> saved = ArgumentCaptor.forClass(ReportDelegation.class);
        verify(delegationRepository).save(saved.capture());
        ReportDelegation d = saved.getValue();
        assertEquals(EDelegationStatus.PENDING, d.getStatus());
        assertFalse(d.getExpiresAt().isBefore(before.plusHours(24)));
        assertFalse(d.getExpiresAt().isAfter(after.plusHours(24)));
        verify(notifier).notify(eq(helper), eq("notification.delegation.requested.title"),
                eq("notification.delegation.requested.message"), any(), any(), eq("rep-1"), any());
    }

    // Test Case ID: SMP-417
    // Description: Đồng nghiệp chấp nhận yêu cầu đã quá hạn 24 giờ thì bị từ chối delegation.expired và phản ánh không đổi người phụ trách.
    @Test
    @DisplayName("Chấp nhận yêu cầu đã quá hạn bị từ chối delegation.expired, không đổi người phụ trách")
    void acceptAfterExpiryIsRejected() {
        User requester = staff("s-requester");
        User helper = staff("s-helper");
        Report report = processingReport(requester);
        ReportDelegation overdue = pending(report, requester, helper, LocalDateTime.now().minusMinutes(1));
        when(delegationRepository.findReportIdById("del-1")).thenReturn(Optional.of("rep-1"));
        when(reportRepository.findByIdForUpdate("rep-1")).thenReturn(Optional.of(report));
        when(delegationRepository.findByIdForUpdate("del-1")).thenReturn(Optional.of(overdue));

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> delegationService.accept("s-helper", "del-1"));

        assertEquals("delegation.expired", ex.getMessage());
        assertSame(requester, report.getAssignedStaff());
        verify(reportRepository, never()).save(any());
    }

    // Test Case ID: SMP-418
    // Description: expire() chuyển yêu cầu PENDING đã quá hạn sang EXPIRED và báo cho cả hai bên; yêu cầu chưa tới hạn được giữ nguyên.
    @Test
    @DisplayName("expire chuyển yêu cầu quá hạn sang EXPIRED, báo hai bên và bỏ qua yêu cầu chưa tới hạn")
    void expireClosesOnlyOverduePendingRequests() {
        User requester = staff("s-requester");
        User helper = staff("s-helper");
        Report report = processingReport(requester);
        ReportDelegation overdue = pending(report, requester, helper, LocalDateTime.now().minusHours(1));
        when(delegationRepository.findByIdForUpdate("del-1")).thenReturn(Optional.of(overdue));

        delegationService.expire("del-1");

        assertEquals(EDelegationStatus.EXPIRED, overdue.getStatus());
        assertTrue(overdue.getRespondedAt() != null);
        verify(delegationRepository).save(overdue);
        verify(notifier).notify(eq(requester), eq("notification.delegation.expired.title"),
                eq("notification.delegation.expired.requester.message"), any(), eq("del-1"), eq("rep-1"), any());
        verify(notifier).notify(eq(helper), eq("notification.delegation.expired.title"),
                eq("notification.delegation.expired.helper.message"), any(), eq("del-1"), eq("rep-1"), any());

        ReportDelegation notYet = pending(report, requester, helper, LocalDateTime.now().plusHours(3));
        notYet.setId("del-2");
        when(delegationRepository.findByIdForUpdate("del-2")).thenReturn(Optional.of(notYet));

        delegationService.expire("del-2");

        assertEquals(EDelegationStatus.PENDING, notYet.getStatus());
        verify(delegationRepository, never()).save(notYet);
    }

    // Test Case ID: SMP-419
    // Description: Tác vụ định kỳ DelegationExpiryScheduler gọi expire() cho từng yêu cầu PENDING quá hạn và vẫn chạy tiếp khi một yêu cầu bị lỗi.
    @Test
    @DisplayName("DelegationExpiryScheduler hết hạn từng yêu cầu quá hạn và không dừng khi một yêu cầu lỗi")
    void schedulerExpiresEveryOverdueRequestEvenAfterFailure() {
        IReportDelegationService service = org.mockito.Mockito.mock(IReportDelegationService.class);
        DelegationExpiryScheduler scheduler = new DelegationExpiryScheduler(delegationRepository, service);
        when(delegationRepository.findIdsByStatusAndExpiresAtBefore(eq(EDelegationStatus.PENDING),
                any(LocalDateTime.class), any(Pageable.class))).thenReturn(List.of("del-a", "del-b"));
        doThrow(new RuntimeException("lock timeout")).when(service).expire("del-a");

        scheduler.expireOverdue();

        verify(service).expire("del-a");
        verify(service).expire("del-b");
        verify(notifier, never()).notify(any(), anyString(), anyString(), any(), anyString(), anyString(), any());
    }
}
