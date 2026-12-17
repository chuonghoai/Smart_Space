package com.vn.smart_space.service.report;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.time.LocalDateTime;
import java.util.List;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.MessageSource;
import org.springframework.messaging.simp.SimpMessagingTemplate;

import com.vn.smart_space.consts.EReportStatus;
import com.vn.smart_space.dto.response.admin.ReportStatisticsResponse;
import com.vn.smart_space.repository.ActivityHistoryRepository;
import com.vn.smart_space.repository.ReportCategoryRepository;
import com.vn.smart_space.repository.ReportRepository;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.service.autoassign.IAutoAssignService;
import com.vn.smart_space.service.conversation.IConversationService;
import com.vn.smart_space.service.delegation.IReportDelegationService;
import com.vn.smart_space.service.notification.IFCMService;
import com.vn.smart_space.service.notification.INotificationService;

/** Thống kê công việc của nhân viên chỉ tính phản ánh giao cho chính nhân viên đó (US-08). */
@ExtendWith(MockitoExtension.class)
class StaffReportStatisticsTest {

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

    // Test Case ID: SMP-586
    // Description: Thống kê của nhân viên chỉ truy vấn theo staffId của chính nhân viên đó; đếm đang xử lý, đã xử lý, xử lý lại và quá hạn, bỏ qua pending/rejected.
    @Test
    @DisplayName("getStaffReportStatistics chỉ đếm phản ánh giao cho nhân viên đó, gồm xử lý lại và quá hạn")
    void staffStatisticsAreScopedToTheStaff() {
        when(reportRepository.countStaffReportsGroupByStatus("staff-1")).thenReturn(List.of(
                new Object[] { EReportStatus.processing, 4L },
                new Object[] { EReportStatus.processed, 7L },
                new Object[] { EReportStatus.rejected, 2L }));
        when(reportRepository.countStaffReportsByStatusAndIsReviewResolved("staff-1", EReportStatus.processing, false))
                .thenReturn(1L);
        when(reportRepository.countStaffOverdueReports(eq("staff-1"), any(LocalDateTime.class))).thenReturn(3L);

        ReportStatisticsResponse res = reportService.getStaffReportStatistics("staff-1");

        assertEquals(11, res.getTotal());
        assertEquals(4, res.getByStatus().get("processing"));
        assertEquals(7, res.getByStatus().get("resolved"));
        assertEquals(1, res.getByStatus().get("rehandling"));
        assertEquals(3, res.getByStatus().get("overdue"));
        assertEquals(false, res.getByStatus().containsKey("rejected"));
        verify(reportRepository).countStaffReportsGroupByStatus("staff-1");
        verify(reportRepository).countStaffOverdueReports(eq("staff-1"), any(LocalDateTime.class));
    }
}
