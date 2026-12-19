package com.vn.smart_space.service.report;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.ApplicationEventPublisher;
import org.springframework.context.MessageSource;
import org.springframework.messaging.simp.SimpMessagingTemplate;

import com.vn.smart_space.consts.EReportSeverity;
import com.vn.smart_space.consts.EReportStatus;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.consts.EUserStatus;
import com.vn.smart_space.dto.request.admin.ReportAssignRequest;
import com.vn.smart_space.dto.request.report.ReportCreateRequest;
import com.vn.smart_space.model.Conversation;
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

/** Thông báo cho quản trị viên khi có phản ánh mới và tạo hội thoại khi phân công (US-05, US-10). */
@ExtendWith(MockitoExtension.class)
class ReportCreateAndAssignNotificationTest {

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

    @BeforeEach
    void echoDefaultMessages() {
        // MessageSource trả về chuỗi mặc định để luồng thông báo chạy như khi thiếu bản dịch
        lenient().when(messageSource.getMessage(anyString(), any(), anyString(), any()))
                .thenAnswer(inv -> inv.getArgument(2));
    }

    private static User user(String id, ERole role) {
        User u = User.builder().email(id + "@test.com").fullName("User " + id).role(role).status(EUserStatus.active).language("vi").build();
        u.setId(id);
        return u;
    }

    // Test Case ID: SMP-420
    // Description: Gửi phản ánh mới thì phản ánh ở trạng thái chờ xử lý, có mức độ và hạn xử lý, và mọi quản trị viên đều nhận thông báo.
    @Test
    @DisplayName("Gửi phản ánh mới: trạng thái chờ xử lý, có hạn xử lý và mọi quản trị viên nhận thông báo")
    void createReportNotifiesEveryAdmin() {
        User client = user("client-1", ERole.client);
        User admin1 = user("admin-1", ERole.admin);
        User admin2 = user("admin-2", ERole.admin);
        when(userRepository.findById("client-1")).thenReturn(Optional.of(client));
        when(userRepository.findByRole(ERole.admin)).thenReturn(List.of(admin1, admin2));
        when(reportRepository.saveAndFlush(any(Report.class))).thenAnswer(inv -> {
            Report r = inv.getArgument(0);
            r.setId("rep-new");
            return r;
        });
        when(reportRepository.save(any(Report.class))).thenAnswer(inv -> inv.getArgument(0));

        reportService.createReport(ReportCreateRequest.builder()
                .title("Rò nước phòng rác").description("Nước rỉ ra sàn")
                .latitude(10.78).longitude(106.69).build(), "client-1");

        ArgumentCaptor<Report> saved = ArgumentCaptor.forClass(Report.class);
        verify(reportRepository).save(saved.capture());
        assertEquals(EReportStatus.pending, saved.getValue().getStatus());
        assertEquals(EReportSeverity.low, saved.getValue().getSeverity());
        assertNotNull(saved.getValue().getDeadline());

        for (String adminId : List.of("admin-1", "admin-2")) {
            verify(notificationService).createNotification(eq(adminId), eq("Có phản ánh mới"),
                    eq("Rò nước phòng rác"), anyString(), isNull());
            verify(messagingTemplate).convertAndSendToUser(eq(adminId), eq("/queue/notifications"), any(Object.class));
            verify(fcmService).sendToUser(eq(adminId), any());
        }
    }

    // Test Case ID: SMP-421
    // Description: Phân công phản ánh chờ xử lý cho nhân viên thì phản ánh chuyển sang đang xử lý, hạn tính lại từ lúc phân công và hội thoại với người phản ánh được tạo kèm tin nhắn hệ thống.
    @Test
    @DisplayName("Phân công phản ánh: chuyển đang xử lý, tính lại hạn và tạo hội thoại với người phản ánh")
    void assignReportMovesToProcessingAndOpensConversation() {
        User client = user("client-1", ERole.client);
        User staff = user("staff-1", ERole.staff);
        Report report = Report.builder().title("Cống nghẹt").status(EReportStatus.pending)
                .severity(EReportSeverity.medium).user(client)
                .deadline(LocalDateTime.now().minusDays(5)).build();
        report.setId("rep-1");
        Conversation conv = Conversation.builder().id("conv-1").build();
        when(reportRepository.findByIdForUpdate("rep-1")).thenReturn(Optional.of(report));
        when(userRepository.findById("staff-1")).thenReturn(Optional.of(staff));
        when(reportRepository.save(any(Report.class))).thenAnswer(inv -> inv.getArgument(0));
        when(conversationService.getOrCreateReportConversation(report)).thenReturn(conv);

        LocalDateTime before = LocalDateTime.now();
        reportService.assignReport("rep-1", new ReportAssignRequest("staff-1", null), "admin-1");

        assertEquals(EReportStatus.processing, report.getStatus());
        assertSame(staff, report.getAssignedStaff());
        long days = ReportServiceImpl.deadlineDaysForSeverity(EReportSeverity.medium);
        assertFalse(report.getDeadline().isBefore(before.plusDays(days).minusSeconds(1)));
        assertTrue(report.getDeadline().isBefore(LocalDateTime.now().plusDays(days).plusSeconds(1)));
        verify(autoAssignService).lockDispatchConfig();
        verify(conversationService, times(1)).getOrCreateReportConversation(report);
        verify(conversationService).sendSystemMessage(eq(conv), anyString(), eq(client));
    }
}
