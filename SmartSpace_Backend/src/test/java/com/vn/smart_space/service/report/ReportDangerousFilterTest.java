package com.vn.smart_space.service.report;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.lang.reflect.Method;
import java.time.LocalDateTime;
import java.util.List;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.MessageSource;
import org.springframework.data.domain.Limit;
import org.springframework.data.jpa.repository.Query;
import org.springframework.messaging.simp.SimpMessagingTemplate;

import com.vn.smart_space.consts.EReportSeverity;
import com.vn.smart_space.consts.EReportStatus;
import com.vn.smart_space.dto.response.report.ReportResponse;
import com.vn.smart_space.model.Report;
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
class ReportDangerousFilterTest {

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

    // Test Case ID: SMP-738
    // Description: Lấy phản ánh nguy hiểm chỉ truy vấn mức high/critical, trạng thái processing, giới hạn 5 (I-SMP-018).
    @Test
    void getDangerousReports_queriesOnlyHighAndCriticalWithProcessingStatusAndLimit5() {
        Report r1 = Report.builder()
                .title("Chập điện tầng 3")
                .description("Khói bốc lên từ hộp kỹ thuật")
                .severity(EReportSeverity.critical)
                .status(EReportStatus.processing)
                .latitude(10.85)
                .longitude(106.77)
                .build();
        r1.setId("rep-crit-1");
        r1.setCreatedAt(LocalDateTime.of(2026, 12, 19, 9, 0));

        ArgumentCaptor<Limit> limitCaptor = ArgumentCaptor.forClass(Limit.class);
        when(reportRepository.findTopBySeverityInAndStatusOrderByCreatedAtDesc(
                eq(List.of(EReportSeverity.high, EReportSeverity.critical)),
                eq(EReportStatus.processing),
                limitCaptor.capture()))
                .thenReturn(List.of(r1));

        List<ReportResponse> result = reportService.getDangerousReports();

        assertEquals(1, result.size());
        assertEquals("rep-crit-1", result.get(0).getId());
        assertEquals("processing", result.get(0).getStatus());
        assertEquals(5, limitCaptor.getValue().max());
        verify(reportRepository, never()).findTopBySeverityInOrderByCreatedAtDesc(any(), any());
    }

    // Test Case ID: SMP-739
    // Description: Truy vấn phản ánh nguy hiểm lọc theo mức độ và trạng thái trước khi giới hạn (I-SMP-018).
    @Test
    void repositoryQuery_filtersBySeverityAndStatusBeforeLimit() throws Exception {
        Method method = ReportRepository.class.getMethod(
                "findTopBySeverityInAndStatusOrderByCreatedAtDesc",
                List.class, EReportStatus.class, Limit.class);
        Query query = method.getAnnotation(Query.class);
        assertNotNull(query);
        assertTrue(query.value().contains("r.severity IN :severities"));
        assertTrue(query.value().contains("r.status = :status"));
        assertTrue(query.value().contains("ORDER BY r.createdAt DESC"));
    }
}
