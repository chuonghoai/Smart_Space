package com.vn.smart_space.service.report;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.util.Date;
import java.util.List;
import java.util.Optional;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.MessageSource;
import org.springframework.messaging.simp.SimpMessagingTemplate;

import com.vn.smart_space.consts.EReportSeverity;
import com.vn.smart_space.consts.EReportStatus;
import com.vn.smart_space.consts.ERole;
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

/** Quy tắc sửa, hủy, đánh giá phản ánh của người tạo và từ chối phản ánh của quản trị viên (US-05, US-07, US-10). */
@ExtendWith(MockitoExtension.class)
class ReportOwnerActionRulesTest {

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

    private static Report report(EReportStatus status) {
        User owner = User.builder().email("c@test.com").fullName("Client").role(ERole.client).language("vi").build();
        owner.setId("client-1");
        Report r = Report.builder().title("Cống nghẹt").description("Ngập").status(status)
                .severity(EReportSeverity.medium).latitude(10.78).longitude(106.69).user(owner).build();
        r.setId("rep-1");
        return r;
    }

    // Test Case ID: SMP-424
    // Description: Người tạo hủy phản ánh đang chờ xử lý thì phản ánh chuyển sang trạng thái từ chối.
    @Test
    @DisplayName("Hủy phản ánh đang chờ xử lý: phản ánh chuyển sang từ chối")
    void cancelPendingReportMovesToRejected() {
        Report r = report(EReportStatus.pending);
        when(reportRepository.findByIdForUpdate("rep-1")).thenReturn(Optional.of(r));
        when(reportRepository.save(any(Report.class))).thenAnswer(inv -> inv.getArgument(0));

        reportService.cancelReport("rep-1", "client-1");

        assertEquals(EReportStatus.rejected, r.getStatus());
        verify(reportRepository).save(r);
    }

    // Test Case ID: SMP-425
    // Description: Phản ánh đã rời trạng thái chờ xử lý (đang xử lý, đã xử lý, đã từ chối) thì người tạo không sửa và không hủy được.
    @Test
    @DisplayName("Phản ánh không còn chờ xử lý: từ chối sửa và hủy")
    void editAndCancelRejectedOnceReportLeftPending() {
        ReportCreateRequest edit = ReportCreateRequest.builder().title("Tiêu đề mới").build();
        for (EReportStatus status : List.of(EReportStatus.processing, EReportStatus.processed, EReportStatus.rejected)) {
            Report r = report(status);
            when(reportRepository.findByIdForUpdate("rep-1")).thenReturn(Optional.of(r));

            assertEquals("report.edit.only_pending", assertThrows(BadRequestException.class,
                    () -> reportService.updateReport("rep-1", edit, "client-1")).getMessage());
            assertEquals("report.cancel.only_pending", assertThrows(BadRequestException.class,
                    () -> reportService.cancelReport("rep-1", "client-1")).getMessage());
            assertEquals("Cống nghẹt", r.getTitle());
            assertEquals(status, r.getStatus());
        }
        verify(reportRepository, never()).save(any());
    }

    // Test Case ID: SMP-426
    // Description: Người khác sửa hoặc hủy phản ánh không phải của mình thì bị từ chối report.unauthorized.
    @Test
    @DisplayName("Người không phải chủ phản ánh: từ chối sửa và hủy")
    void nonOwnerCannotEditOrCancel() {
        when(reportRepository.findByIdForUpdate("rep-1")).thenReturn(Optional.of(report(EReportStatus.pending)));

        assertThrows(UnauthorizedException.class, () -> reportService.updateReport("rep-1",
                ReportCreateRequest.builder().title("Chen ngang").build(), "client-2"));
        assertThrows(UnauthorizedException.class, () -> reportService.cancelReport("rep-1", "client-2"));
        verify(reportRepository, never()).save(any());
    }

    // Test Case ID: SMP-427
    // Description: Gửi đánh giá cho phản ánh chưa xử lý xong hoặc đã được đánh giá thì hệ thống từ chối và không lưu đánh giá.
    @Test
    @DisplayName("Đánh giá phản ánh chưa xử lý xong hoặc đã đánh giá: hệ thống từ chối")
    void reviewRejectedWhenNotProcessedOrAlreadyReviewed() {
        ReportReviewRequest review = new ReportReviewRequest();
        review.setIsResolved(true);
        review.setRating(5);

        Report processing = report(EReportStatus.processing);
        when(reportRepository.findByIdForUpdate("rep-1")).thenReturn(Optional.of(processing));
        assertEquals("report.review.not_processed", assertThrows(BadRequestException.class,
                () -> reportService.reviewReport("rep-1", review, "client-1")).getMessage());

        Report reviewed = report(EReportStatus.processed);
        reviewed.setIsReviewResolved(true);
        reviewed.setReviewedAt(new Date());
        when(reportRepository.findByIdForUpdate("rep-1")).thenReturn(Optional.of(reviewed));
        assertEquals("report.review.already_reviewed", assertThrows(BadRequestException.class,
                () -> reportService.reviewReport("rep-1", review, "client-1")).getMessage());

        verify(reportRepository, never()).save(any());
    }

    // Test Case ID: SMP-428
    // Description: Quản trị viên từ chối phản ánh với lý do rỗng hoặc toàn khoảng trắng thì bị chặn report.reject.reason_required; có lý do thì phản ánh chuyển sang từ chối và lưu lý do.
    @Test
    @DisplayName("Từ chối phản ánh: lý do rỗng bị chặn, có lý do thì lưu lý do")
    void rejectRequiresNonBlankReason() {
        Report r = report(EReportStatus.pending);
        when(reportRepository.findByIdForUpdate("rep-1")).thenReturn(Optional.of(r));

        for (String blank : List.of("", "   ")) {
            assertEquals("report.reject.reason_required", assertThrows(BadRequestException.class,
                    () -> reportService.updateReportStatus("rep-1", "rejected", blank, "admin-1")).getMessage());
        }
        assertEquals(EReportStatus.pending, r.getStatus());
        verify(reportRepository, never()).save(any());

        when(reportRepository.save(any(Report.class))).thenAnswer(inv -> inv.getArgument(0));
        reportService.updateReportStatus("rep-1", "rejected", "  Trùng phản ánh đã có  ", "admin-1");

        assertEquals(EReportStatus.rejected, r.getStatus());
        assertEquals("Trùng phản ánh đã có", r.getRejectedReason());
    }

    // Test Case ID: SMP-588
    // Description: Quản trị viên từ chối phản ánh mà không gửi lý do (reason = null) thì hệ thống phải chặn report.reject.reason_required và phản ánh vẫn chờ xử lý.
    @Test
    @DisplayName("Từ chối phản ánh không kèm lý do (null) bị chặn")
    void rejectWithoutReasonFieldIsBlocked() {
        Report r = report(EReportStatus.pending);
        when(reportRepository.findByIdForUpdate("rep-1")).thenReturn(Optional.of(r));
        lenient().when(reportRepository.save(any(Report.class)))
                .thenThrow(new IllegalStateException("Phản ánh bị lưu ở trạng thái rejected dù không có lý do"));

        assertEquals("report.reject.reason_required", assertThrows(BadRequestException.class,
                () -> reportService.updateReportStatus("rep-1", "rejected", null, "admin-1")).getMessage());
        assertEquals(EReportStatus.pending, r.getStatus());
    }
}
