package com.vn.smart_space.service.report;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.*;

import java.util.List;
import java.util.Optional;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.MessageSource;
import org.springframework.messaging.simp.SimpMessagingTemplate;

import com.vn.smart_space.consts.EAssignmentOutcome;
import com.vn.smart_space.consts.EAssignmentSource;
import com.vn.smart_space.consts.EAutoAssignMode;
import com.vn.smart_space.consts.EReportSeverity;
import com.vn.smart_space.consts.EReportStatus;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.dto.request.report.ReportCreateRequest;
import com.vn.smart_space.dto.response.autoassign.AssignmentDecisionSummaryResponse;
import com.vn.smart_space.dto.response.report.ReportDetailResponse;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.model.ActivityHistory;
import com.vn.smart_space.model.AssignmentDecisionLog;
import com.vn.smart_space.model.AutoAssignConfig;
import com.vn.smart_space.model.Report;
import com.vn.smart_space.model.ReportCategory;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.ActivityHistoryRepository;
import com.vn.smart_space.repository.ReportCategoryRepository;
import com.vn.smart_space.repository.ReportRepository;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.service.autoassign.AutoAssignDispatchResult;
import com.vn.smart_space.service.autoassign.IAutoAssignService;
import com.vn.smart_space.service.autoassign.ReportCreatedEvent;
import com.vn.smart_space.service.conversation.IConversationService;
import com.vn.smart_space.service.delegation.IReportDelegationService;
import com.vn.smart_space.service.notification.IFCMService;
import com.vn.smart_space.service.notification.INotificationService;

/**
 * Luồng tích hợp giữa ReportServiceImpl và bộ máy phân công tự động: thời điểm kích hoạt,
 * khoá phân công, phạm vi hiển thị phiếu giải trình và điều kiện gửi thông báo fallback.
 */
@ExtendWith(MockitoExtension.class)
class ReportAutoAssignFlowTest {

    @Mock ReportRepository reportRepository;
    @Mock ReportCategoryRepository reportCategoryRepository;
    @Mock UserRepository userRepository;
    @Mock SimpMessagingTemplate messagingTemplate;
    @Mock IFCMService fcmService;
    @Mock INotificationService notificationService;
    @Mock ActivityHistoryRepository activityHistoryRepository;
    @Mock MessageSource messageSource;
    @Mock IReportDensityService reportDensityService;
    @Mock IReportDelegationService delegationService;
    @Mock IConversationService conversationService;
    @Mock IAutoAssignService autoAssignService;
    @Mock ApplicationEventPublisher eventPublisher;

    @InjectMocks ReportServiceImpl reportService;

    private User client() {
        User client = User.builder().email("c@test.com").fullName("Client").role(ERole.client).language("vi").build();
        client.setId("client-1");
        return client;
    }

    private Report pendingReport(String id) {
        Report report = Report.builder()
                .title("Cống nghẹt")
                .status(EReportStatus.pending)
                .severity(EReportSeverity.medium)
                .latitude(10.78)
                .longitude(106.69)
                .user(client())
                .build();
        report.setId(id);
        return report;
    }

    private AutoAssignConfig config(EAutoAssignMode mode) {
        return AutoAssignConfig.builder().mode(mode).build();
    }

    // Test Case ID: SMP-449
    // Description: createReport chỉ phát ReportCreatedEvent; không chạy phân công trong transaction tạo phản ánh.
    @Test
    void createReportPublishesEventInsteadOfAssigningInline() {
        when(userRepository.findById("client-1")).thenReturn(Optional.of(client()));
        when(userRepository.findByRole(ERole.admin)).thenReturn(List.of());
        when(reportRepository.saveAndFlush(any(Report.class))).thenAnswer(inv -> {
            Report r = inv.getArgument(0);
            r.setId("rep-new");
            return r;
        });
        when(reportRepository.save(any(Report.class))).thenAnswer(inv -> inv.getArgument(0));

        ReportCreateRequest req = ReportCreateRequest.builder()
                .title("Cống nghẹt")
                .description("Ngập trước cổng")
                .latitude(10.78)
                .longitude(106.69)
                .build();

        ReportDetailResponse res = reportService.createReport(req, "client-1");

        ArgumentCaptor<Object> event = ArgumentCaptor.forClass(Object.class);
        verify(eventPublisher).publishEvent(event.capture());
        assertEquals(new ReportCreatedEvent("rep-new"), event.getValue());
        verifyNoInteractions(autoAssignService);
        assertNull(res.getAutoAssignDecision());
    }

    // Test Case ID: SMP-450
    // Description: Phiếu giải trình (chứa thông tin liên hệ & tọa độ nhân viên) chỉ trả cho Admin.
    @Test
    void decisionSummaryIsOnlyAttachedForAdminViewers() {
        Report report = pendingReport("rep-1");
        when(reportRepository.findById("rep-1")).thenReturn(Optional.of(report));
        AssignmentDecisionSummaryResponse summary = AssignmentDecisionSummaryResponse.builder().id("adl-1").build();
        when(autoAssignService.getDecisionSummary(eq(report), any())).thenReturn(summary);

        assertNull(reportService.getReportDetail("rep-1", "someone", "ROLE_client").getAutoAssignDecision());
        assertNull(reportService.getReportDetail("rep-1", "client-1", "ROLE_client").getAutoAssignDecision());
        assertNull(reportService.getReportDetail("rep-1", "staff-1", "ROLE_staff").getAutoAssignDecision());
        verify(autoAssignService, never()).getDecisionSummary(any(), any());

        assertSame(summary, reportService.getReportDetail("rep-1", "admin-1", "ROLE_admin").getAutoAssignDecision());
    }

    // Test Case ID: SMP-451
    // Description: Nút "Phân công tự động" chỉ áp dụng cho phản ánh đang chờ; khoá phân công lấy trước khi đọc report.
    @Test
    void autoAssignTriggerRejectsNonPendingReportAfterTakingLock() {
        Report processing = pendingReport("rep-2");
        processing.setStatus(EReportStatus.processing);
        when(autoAssignService.lockDispatchConfig()).thenReturn(config(EAutoAssignMode.ASSIST));
        when(reportRepository.findById("rep-2")).thenReturn(Optional.of(processing));

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> reportService.autoAssignReport("rep-2", "admin-1"));
        assertEquals("auto_assign.invalid_report_status", ex.getMessage());

        var order = inOrder(autoAssignService, reportRepository);
        order.verify(autoAssignService).lockDispatchConfig();
        order.verify(reportRepository).findById("rep-2");
        verify(autoAssignService, never()).evaluateManualTrigger(any(), any());
        verify(reportRepository, never()).save(any());
    }

    // Test Case ID: SMP-452
    // Description: Ở ASSIST, phản ánh mới chỉ được gắn log đề xuất; không giao việc, không gửi thông báo fallback.
    @Test
    void assistModeStoresRecommendationWithoutAssigningOrNotifying() {
        Report report = pendingReport("rep-3");
        AutoAssignConfig assist = config(EAutoAssignMode.ASSIST);
        AssignmentDecisionLog recommendation = AssignmentDecisionLog.builder()
                .outcome(EAssignmentOutcome.RECOMMENDED).build();
        recommendation.setId("adl-rec");

        when(autoAssignService.lockDispatchConfig()).thenReturn(assist);
        when(reportRepository.findById("rep-3")).thenReturn(Optional.of(report));
        when(autoAssignService.evaluateOnReportCreated(report, assist)).thenReturn(AutoAssignDispatchResult.builder()
                .assigned(false).mode(EAutoAssignMode.ASSIST).decisionLog(recommendation).build());

        reportService.autoAssignOnReportCreated("rep-3");

        assertEquals("adl-rec", report.getDecisionLogId());
        assertEquals(EReportStatus.pending, report.getStatus());
        assertNull(report.getAssignedStaff());
        verify(reportRepository).save(report);
        verifyNoInteractions(notificationService);
    }

    // Test Case ID: SMP-453
    // Description: Ở AUTO, máy không tìm được ứng viên → báo Admin cần phân công thủ công.
    @Test
    void autoModeFallbackNotifiesAdmins() {
        Report report = pendingReport("rep-4");
        AutoAssignConfig auto = config(EAutoAssignMode.AUTO);
        AssignmentDecisionLog fallback = AssignmentDecisionLog.builder()
                .outcome(EAssignmentOutcome.FALLBACK_PENDING).build();
        fallback.setId("adl-fb");
        User admin = User.builder().fullName("Admin").role(ERole.admin).language("en").build();
        admin.setId("admin-1");

        when(autoAssignService.lockDispatchConfig()).thenReturn(auto);
        when(reportRepository.findById("rep-4")).thenReturn(Optional.of(report));
        when(autoAssignService.evaluateOnReportCreated(report, auto)).thenReturn(AutoAssignDispatchResult.builder()
                .assigned(false).mode(EAutoAssignMode.AUTO).decisionLog(fallback)
                .fallbackReason("auto_assign.fallback.out_of_radius").build());
        when(userRepository.findByRole(ERole.admin)).thenReturn(List.of(admin));
        when(messageSource.getMessage(anyString(), any(), anyString(), any())).thenAnswer(inv -> inv.getArgument(0));

        reportService.autoAssignOnReportCreated("rep-4");

        verify(notificationService).createNotification(eq("admin-1"),
                eq("notification.report.auto_assign_fallback.title"), anyString(), anyString(), any());
    }

    // Test Case ID: SMP-454
    // Description: Phản ánh đã được Admin giao trước khi listener chạy thì máy không giao đè.
    @Test
    void skipsReportsNoLongerPending() {
        Report report = pendingReport("rep-5");
        report.setStatus(EReportStatus.processing);
        when(autoAssignService.lockDispatchConfig()).thenReturn(config(EAutoAssignMode.AUTO));
        when(reportRepository.findById("rep-5")).thenReturn(Optional.of(report));

        reportService.autoAssignOnReportCreated("rep-5");

        verify(autoAssignService, never()).evaluateOnReportCreated(any(), any());
        verify(reportRepository, never()).save(any());
    }

    // Test Case ID: SMP-455
    // Description: Gán danh mục cho phản ánh chờ ở chế độ AUTO thì giao nhân viên và gửi thông báo; kỳ vọng: Phản ánh được giao cho nhân viên và các bên nhận thông báo.
    @Test
    void assignCategoryToPendingReportAutoModeAssignsStaffAndSendsNotifications() {
        Report report = pendingReport("rep-cat-auto");
        ReportCategory category = ReportCategory.builder()
                .code("ELECTRIC")
                .nameVi("Điện chiếu sáng")
                .nameEn("Electrical Lighting")
                .isActive(true)
                .build();
        category.setId("cat-1");

        User admin = User.builder().fullName("Admin One").role(ERole.admin).language("vi").build();
        admin.setId("admin-1");
        User staff = User.builder().fullName("Staff One").role(ERole.staff).language("vi").build();
        staff.setId("staff-1");

        AutoAssignConfig autoConfig = config(EAutoAssignMode.AUTO);
        AssignmentDecisionLog assignedLog = AssignmentDecisionLog.builder()
                .outcome(EAssignmentOutcome.ASSIGNED)
                .finalScore(91.5)
                .build();
        assignedLog.setId("adl-auto-1");
        AssignmentDecisionSummaryResponse decisionSummary = AssignmentDecisionSummaryResponse.builder()
                .id("adl-auto-1")
                .outcome("ASSIGNED")
                .build();

        when(autoAssignService.lockDispatchConfig()).thenReturn(autoConfig);
        when(reportRepository.findById("rep-cat-auto")).thenReturn(Optional.of(report));
        when(reportCategoryRepository.findById("cat-1")).thenReturn(Optional.of(category));
        when(reportRepository.save(any(Report.class))).thenAnswer(inv -> inv.getArgument(0));
        when(userRepository.findById("admin-1")).thenReturn(Optional.of(admin));
        when(userRepository.findByRole(ERole.admin)).thenReturn(List.of(admin));
        when(messageSource.getMessage(anyString(), any(), anyString(), any())).thenAnswer(inv -> inv.getArgument(2));
        when(autoAssignService.evaluateOnReportCreated(report, autoConfig)).thenReturn(
                AutoAssignDispatchResult.builder()
                        .assigned(true)
                        .mode(EAutoAssignMode.AUTO)
                        .selectedStaff(staff)
                        .decisionLog(assignedLog)
                        .build());
        when(autoAssignService.getDecisionSummary(eq(report), any())).thenReturn(decisionSummary);

        ReportDetailResponse res = reportService.assignCategoryToPendingReport("rep-cat-auto", "cat-1", "admin-1");

        assertEquals("cat-1", res.getCategoryId());
        assertEquals("ELECTRIC", res.getCategoryCode());
        assertEquals("Điện chiếu sáng", res.getCategoryNameVi());
        assertEquals("Electrical Lighting", res.getCategoryNameEn());
        assertEquals("processing", res.getStatus());
        assertEquals("staff-1", res.getAssignedStaffId());
        assertEquals(EAssignmentSource.AUTO.name(), res.getAssignmentSource());
        assertNotNull(res.getAssignedAt());
        assertNotNull(res.getDeadline());
        assertSame(decisionSummary, res.getAutoAssignDecision());

        verify(activityHistoryRepository).save(argThat((ActivityHistory a) ->
                a.getI18nKey() != null && a.getI18nKey().startsWith("activity.report.category_assigned|")));
        verify(notificationService).createNotification(eq("staff-1"), anyString(), anyString(), anyString(), any());
        verify(fcmService).sendToUser(eq("staff-1"), any());
        verify(notificationService).createNotification(eq("client-1"), anyString(), anyString(), anyString(), any());
        verify(fcmService).sendToUser(eq("client-1"), any());
    }

    // Test Case ID: SMP-456
    // Description: Gán danh mục ở chế độ ASSIST giữ phản ánh chờ và lưu log đề xuất; kỳ vọng: Phản ánh vẫn pending, có decision log.
    @Test
    void assignCategoryToPendingReportAssistModeKeepsPendingWithDecisionLog() {
        Report report = pendingReport("rep-cat-assist");
        ReportCategory category = ReportCategory.builder()
                .code("WATER")
                .nameVi("Cấp thoát nước")
                .nameEn("Water & Drainage")
                .isActive(true)
                .build();
        category.setId("cat-water");

        AutoAssignConfig assistConfig = config(EAutoAssignMode.ASSIST);
        AssignmentDecisionLog recLog = AssignmentDecisionLog.builder()
                .outcome(EAssignmentOutcome.RECOMMENDED)
                .build();
        recLog.setId("adl-rec-2");
        AssignmentDecisionSummaryResponse decisionSummary = AssignmentDecisionSummaryResponse.builder()
                .id("adl-rec-2")
                .outcome("RECOMMENDED")
                .build();

        when(autoAssignService.lockDispatchConfig()).thenReturn(assistConfig);
        when(reportRepository.findById("rep-cat-assist")).thenReturn(Optional.of(report));
        when(reportCategoryRepository.findById("cat-water")).thenReturn(Optional.of(category));
        when(reportRepository.save(any(Report.class))).thenAnswer(inv -> inv.getArgument(0));
        when(autoAssignService.evaluateOnReportCreated(report, assistConfig)).thenReturn(
                AutoAssignDispatchResult.builder()
                        .assigned(false)
                        .mode(EAutoAssignMode.ASSIST)
                        .decisionLog(recLog)
                        .build());
        when(autoAssignService.getDecisionSummary(eq(report), any())).thenReturn(decisionSummary);

        ReportDetailResponse res = reportService.assignCategoryToPendingReport("rep-cat-assist", "cat-water", "admin-1");

        assertEquals("cat-water", res.getCategoryId());
        assertEquals("pending", res.getStatus());
        assertNull(res.getAssignedStaffId());
        assertEquals("adl-rec-2", report.getDecisionLogId());
        assertSame(decisionSummary, res.getAutoAssignDecision());
        verifyNoInteractions(notificationService, fcmService);
    }

    // Test Case ID: SMP-457
    // Description: Gán danh mục từ chối phản ánh không còn chờ; kỳ vọng: Ném BadRequestException.
    @Test
    void assignCategoryToPendingReportRejectsNonPendingReport() {
        Report processing = pendingReport("rep-non-pending");
        processing.setStatus(EReportStatus.processing);

        when(autoAssignService.lockDispatchConfig()).thenReturn(config(EAutoAssignMode.AUTO));
        when(reportRepository.findById("rep-non-pending")).thenReturn(Optional.of(processing));

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> reportService.assignCategoryToPendingReport("rep-non-pending", "cat-1", "admin-1"));
        assertEquals("report.category.only_pending", ex.getMessage());

        var order = inOrder(autoAssignService, reportRepository);
        order.verify(autoAssignService).lockDispatchConfig();
        order.verify(reportRepository).findById("rep-non-pending");
        verify(reportCategoryRepository, never()).findById(any());
        verify(reportRepository, never()).save(any());
    }

    // Test Case ID: SMP-458
    // Description: Gán danh mục từ chối danh mục ngừng hoạt động; kỳ vọng: Ném BadRequestException.
    @Test
    void assignCategoryToPendingReportRejectsInactiveCategory() {
        Report report = pendingReport("rep-inactive-cat");
        ReportCategory inactive = ReportCategory.builder()
                .code("LEGACY")
                .nameVi("Cũ")
                .nameEn("Legacy")
                .isActive(false)
                .build();
        inactive.setId("cat-old");

        when(autoAssignService.lockDispatchConfig()).thenReturn(config(EAutoAssignMode.AUTO));
        when(reportRepository.findById("rep-inactive-cat")).thenReturn(Optional.of(report));
        when(reportCategoryRepository.findById("cat-old")).thenReturn(Optional.of(inactive));

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> reportService.assignCategoryToPendingReport("rep-inactive-cat", "cat-old", "admin-1"));
        assertEquals("category.inactive", ex.getMessage());

        verify(reportRepository, never()).save(any());
        verify(autoAssignService, never()).evaluateOnReportCreated(any(), any());
    }
}
