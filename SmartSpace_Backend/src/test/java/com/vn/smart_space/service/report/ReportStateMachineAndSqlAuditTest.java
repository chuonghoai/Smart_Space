package com.vn.smart_space.service.report;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.lang.reflect.Method;
import java.time.LocalDateTime;
import java.util.Optional;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.MessageSource;
import org.springframework.data.domain.Limit;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Query;
import org.springframework.messaging.simp.SimpMessagingTemplate;

import com.vn.smart_space.consts.EReportSeverity;
import com.vn.smart_space.consts.EReportStatus;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.consts.EUserStatus;
import com.vn.smart_space.dto.request.admin.ReportAssignRequest;
import com.vn.smart_space.dto.request.report.ReportCreateRequest;
import com.vn.smart_space.dto.request.report.ReportReviewRequest;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.exception.UnauthorizedException;
import com.vn.smart_space.model.Report;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.ActivityHistoryRepository;
import com.vn.smart_space.repository.ReportCategoryRepository;
import com.vn.smart_space.repository.ReportRepository;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.service.autoassign.IAutoAssignService;
import com.vn.smart_space.service.conversation.IConversationService;
import com.vn.smart_space.service.delegation.IReportDelegationService;
import com.vn.smart_space.service.notification.IFCMService;
import com.vn.smart_space.service.notification.INotificationService;

@ExtendWith(MockitoExtension.class)
class ReportStateMachineAndSqlAuditTest {

    @Mock private ReportRepository reportRepository;
    @Mock private ReportCategoryRepository reportCategoryRepository;
    @Mock private UserRepository userRepository;
    @Mock private SimpMessagingTemplate messagingTemplate;
    @Mock private IFCMService fcmService;
    @Mock private INotificationService notificationService;
    @Mock private ActivityHistoryRepository activityHistoryRepository;
    @Mock private MessageSource messageSource;
    @Mock private IReportDensityService reportDensityService;
    @Mock private IReportDelegationService delegationService;
    @Mock private IConversationService conversationService;
    @Mock private IAutoAssignService autoAssignService;
    @Mock private ApplicationEventPublisher eventPublisher;

    @InjectMocks
    private ReportServiceImpl reportService;

    // Test Case ID: SMP-719
    // Description: Phân công bị từ chối với phản ánh đã xử lý hoặc đã bị từ chối (I-SMP-015).
    @Test
    void assignReport_rejectsProcessedOrRejectedReport() {
        for (EReportStatus terminal : new EReportStatus[] { EReportStatus.processed, EReportStatus.rejected }) {
            Report report = Report.builder().title("Done").status(terminal).build();
            report.setId("rep-term");
            when(reportRepository.findByIdForUpdate("rep-term")).thenReturn(Optional.of(report));

            BadRequestException ex = assertThrows(BadRequestException.class, () ->
                    reportService.assignReport("rep-term", new ReportAssignRequest("staff-1", null), "admin-1"));
            assertEquals("report.invalid.status.transition", ex.getMessage());
        }
        verify(reportRepository, never()).save(any());
    }

    // Test Case ID: SMP-720
    // Description: Phân công bị từ chối khi người nhận không phải nhân viên hoặc nhân viên bị khóa (I-SMP-015).
    @Test
    void assignReport_rejectsNonStaffAndBlockedStaff() {
        Report pending = Report.builder().title("Pending").status(EReportStatus.pending).build();
        pending.setId("rep-1");
        when(reportRepository.findByIdForUpdate("rep-1")).thenReturn(Optional.of(pending));

        User client = User.builder().fullName("Client").role(ERole.client).status(EUserStatus.active).build();
        client.setId("u-client");
        when(userRepository.findById("u-client")).thenReturn(Optional.of(client));

        BadRequestException nonStaffEx = assertThrows(BadRequestException.class, () ->
                reportService.assignReport("rep-1", new ReportAssignRequest("u-client", null), "admin-1"));
        assertEquals("staff.not_staff", nonStaffEx.getMessage());

        User blockedStaff = User.builder().fullName("Blocked Staff").role(ERole.staff).status(EUserStatus.blocked).build();
        blockedStaff.setId("u-blocked");
        when(userRepository.findById("u-blocked")).thenReturn(Optional.of(blockedStaff));

        BadRequestException blockedEx = assertThrows(BadRequestException.class, () ->
                reportService.assignReport("rep-1", new ReportAssignRequest("u-blocked", null), "admin-1"));
        assertEquals("staff.inactive", blockedEx.getMessage());

        verify(reportRepository, never()).save(any());
    }

    // Test Case ID: SMP-721
    // Description: Cập nhật trạng thái phản ánh từ chối giá trị không hợp lệ hoặc null bằng 400 (I-SMP-015).
    @Test
    void updateReportStatus_rejectsInvalidOrNullStatusWithBadRequest() {
        for (String invalid : new String[] { null, "", "   ", "nonexistent" }) {
            BadRequestException ex = assertThrows(BadRequestException.class, () ->
                    reportService.updateReportStatus("rep-1", invalid, null, "admin-1"));
            assertEquals("report.invalid.status", ex.getMessage());
        }
        verify(reportRepository, never()).findByIdForUpdate(any());
    }

    // Test Case ID: SMP-722
    // Description: Không chuyển pending sang processing khi chưa có nhân viên được giao (I-SMP-015).
    @Test
    void updateReportStatus_blocksPendingToProcessingWithoutAssignedStaff() {
        Report unassigned = Report.builder()
                .title("No staff")
                .status(EReportStatus.pending)
                .assignedStaff(null)
                .build();
        unassigned.setId("rep-unassigned");
        when(reportRepository.findByIdForUpdate("rep-unassigned")).thenReturn(Optional.of(unassigned));

        BadRequestException ex = assertThrows(BadRequestException.class, () ->
                reportService.updateReportStatus("rep-unassigned", "processing", null, "admin-1"));
        assertEquals("report.assign.staff_required", ex.getMessage());
        verify(reportRepository, never()).save(any());
    }

    // Test Case ID: SMP-723
    // Description: Thao tác của chủ phản ánh bị từ chối khi phản ánh không có người tạo hoặc người gọi null (I-SMP-015).
    @Test
    void ownerActions_denyWhenReportUserIsNullOrCallerIdIsNull() {
        Report orphanedPending = Report.builder().title("Orphan").status(EReportStatus.pending).user(null).build();
        orphanedPending.setId("rep-orphan-1");
        when(reportRepository.findByIdForUpdate("rep-orphan-1")).thenReturn(Optional.of(orphanedPending));

        ReportCreateRequest editReq = ReportCreateRequest.builder().title("Hijack").build();
        assertThrows(UnauthorizedException.class, () -> reportService.updateReport("rep-orphan-1", editReq, "client-1"));
        assertThrows(UnauthorizedException.class, () -> reportService.cancelReport("rep-orphan-1", "client-1"));
        assertThrows(UnauthorizedException.class, () -> reportService.updateReport("rep-orphan-1", editReq, null));
        assertThrows(UnauthorizedException.class, () -> reportService.cancelReport("rep-orphan-1", null));

        Report orphanedProcessed = Report.builder().title("Orphan Done").status(EReportStatus.processed).user(null).build();
        orphanedProcessed.setId("rep-orphan-2");
        when(reportRepository.findByIdForUpdate("rep-orphan-2")).thenReturn(Optional.of(orphanedProcessed));

        ReportReviewRequest reviewReq = new ReportReviewRequest();
        reviewReq.setIsResolved(true);
        reviewReq.setRating(5);
        assertThrows(UnauthorizedException.class, () -> reportService.reviewReport("rep-orphan-2", reviewReq, "client-1"));
        assertThrows(UnauthorizedException.class, () -> reportService.reviewReport("rep-orphan-2", reviewReq, null));

        verify(reportRepository, never()).save(any());
    }

    // Test Case ID: SMP-724
    // Description: Truy vấn phản ánh dùng trạng thái chữ thường và lọc ẩn danh an toàn với null (I-SMP-015).
    @Test
    void repositoryQueries_useLowercaseStatusAndNullSafeAnonymousFilter() throws Exception {
        Method nearby = ReportRepository.class.getMethod(
                "findNearbyActiveReportsWithinRadius", Double.class, Double.class, Double.class, Limit.class);
        Query nearbyQuery = nearby.getAnnotation(Query.class);
        assertNotNull(nearbyQuery);
        assertTrue(nearbyQuery.value().contains("r.status NOT IN ('rejected', 'processed')"));
        assertFalse(nearbyQuery.value().contains("'REJECTED'"));
        assertTrue(nearbyQuery.value().contains("r.latitude IS NOT NULL AND r.longitude IS NOT NULL"));

        Method filtered = ReportRepository.class.getMethod(
                "findAllFiltered",
                EReportStatus.class, Boolean.class, boolean.class, boolean.class, LocalDateTime.class,
                EReportSeverity.class, String.class, LocalDateTime.class, LocalDateTime.class, String.class,
                Pageable.class);
        Query filteredQuery = filtered.getAnnotation(Query.class);
        assertNotNull(filteredQuery);
        assertTrue(filteredQuery.value().contains("(r.isAnonymous IS NULL OR r.isAnonymous = false)"));

        Method filteredList = ReportRepository.class.getMethod(
                "findAllFilteredList",
                EReportStatus.class, Boolean.class, boolean.class, boolean.class, LocalDateTime.class,
                EReportSeverity.class, String.class, LocalDateTime.class, LocalDateTime.class, String.class);
        Query filteredListQuery = filteredList.getAnnotation(Query.class);
        assertNotNull(filteredListQuery);
        assertTrue(filteredListQuery.value().contains("(r.isAnonymous IS NULL OR r.isAnonymous = false)"));
    }
}
