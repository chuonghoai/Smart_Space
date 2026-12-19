package com.vn.smart_space.service.conversation;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.lang.reflect.Method;
import java.util.List;
import java.util.Optional;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.MessageSource;
import org.springframework.data.domain.Pageable;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.oauth2.jwt.Jwt;

import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.controller.conversation.ConversationController;
import com.vn.smart_space.dto.response.conversation.ParticipantResponse;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.ChatMessageRepository;
import com.vn.smart_space.repository.ConversationParticipantRepository;
import com.vn.smart_space.repository.ConversationRepository;
import com.vn.smart_space.repository.ReportRepository;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.service.chat.ChatPresenceService;
import com.vn.smart_space.service.communication.ICommunicationPermissionService;
import com.vn.smart_space.service.notification.FCMService;
import com.vn.smart_space.service.notification.INotificationService;

@ExtendWith(MockitoExtension.class)
class ConversationSearchUsersSecurityTest {

    @Mock private ConversationRepository conversationRepository;
    @Mock private ConversationParticipantRepository participantRepository;
    @Mock private UserRepository userRepository;
    @Mock private ChatMessageRepository chatMessageRepository;
    @Mock private ReportRepository reportRepository;
    @Mock private ChatPresenceService chatPresenceService;
    @Mock private SimpMessagingTemplate messagingTemplate;
    @Mock private FCMService fcmService;
    @Mock private INotificationService notificationService;
    @Mock private MessageSource messageSource;
    @Mock private ICommunicationPermissionService communicationPermissionService;

    @InjectMocks
    private ConversationService conversationService;

    private User clientUser;
    private User staffUser;
    private User adminUser;

    @BeforeEach
    void setUp() {
        clientUser = User.builder().fullName("Resident").role(ERole.client).build();
        clientUser.setId("client-1");
        staffUser = User.builder().fullName("Tech Staff").role(ERole.staff).build();
        staffUser.setId("staff-1");
        adminUser = User.builder().fullName("Building Admin").role(ERole.admin).build();
        adminUser.setId("admin-1");
    }

    // Test Case ID: SMP-699
    // Description: Endpoint tìm người dùng để chat yêu cầu vai trò admin hoặc staff (I-SMP-012).
    @Test
    void controllerEndpoint_requiresAdminOrStaffRole() throws Exception {
        Method method = ConversationController.class.getMethod(
                "searchUsersForChat",
                Jwt.class,
                String.class,
                List.class,
                String.class);
        PreAuthorize preAuthorize = method.getAnnotation(PreAuthorize.class);
        assertNotNull(preAuthorize, "searchUsersForChat must be annotated with @PreAuthorize");
        assertEquals("hasAnyRole('admin', 'staff')", preAuthorize.value());
    }

    // Test Case ID: SMP-700
    // Description: Khách hàng bị chặn tìm người dùng để chat dù có từ khóa (I-SMP-012).
    @Test
    void searchUsersForChat_blocksClientEvenWithQuery() {
        when(userRepository.findById("client-1")).thenReturn(Optional.of(clientUser));

        assertThrows(AccessDeniedException.class,
                () -> conversationService.searchUsersForChat("client-1", "all", null, "a"));

        verify(userRepository, never()).searchActiveStaffAndAdmins(any(), any(), any());
        verify(userRepository, never()).searchActiveUsersByRole(any(), any(), any(), any());
    }

    // Test Case ID: SMP-701
    // Description: Khách hàng bị chặn tìm người dùng để chat khi từ khóa rỗng (I-SMP-012).
    @Test
    void searchUsersForChat_blocksClientEvenWithBlankQuery() {
        when(userRepository.findById("client-1")).thenReturn(Optional.of(clientUser));

        assertThrows(AccessDeniedException.class,
                () -> conversationService.searchUsersForChat("client-1", "all", null, "   "));
    }

    // Test Case ID: SMP-702
    // Description: Người gọi không xác định bị chặn tìm người dùng để chat (I-SMP-012).
    @Test
    void searchUsersForChat_blocksUnknownCaller() {
        when(userRepository.findById("unknown")).thenReturn(Optional.empty());

        assertThrows(AccessDeniedException.class,
                () -> conversationService.searchUsersForChat("unknown", "all", null, "a"));
    }

    // Test Case ID: SMP-703
    // Description: Nhân viên và quản trị viên vẫn tìm được người dùng để chat (I-SMP-012).
    @Test
    void searchUsersForChat_allowsStaffAndAdmin() {
        when(userRepository.findById("staff-1")).thenReturn(Optional.of(staffUser));
        when(userRepository.searchActiveStaffAndAdmins(eq("staff-1"), eq("admin"), any(Pageable.class)))
                .thenReturn(List.of(adminUser));

        List<ParticipantResponse> staffResults =
                conversationService.searchUsersForChat("staff-1", "all", null, "Admin");
        assertEquals(1, staffResults.size());
        assertEquals("admin-1", staffResults.get(0).userId());

        when(userRepository.findById("admin-1")).thenReturn(Optional.of(adminUser));
        when(userRepository.searchActiveUsersByRole(eq(ERole.staff), eq("admin-1"), eq("tech"), any(Pageable.class)))
                .thenReturn(List.of(staffUser));

        List<ParticipantResponse> adminResults =
                conversationService.searchUsersForChat("admin-1", "staff", null, "Tech");
        assertEquals(1, adminResults.size());
        assertEquals("staff-1", adminResults.get(0).userId());

        List<ParticipantResponse> clientRoleResults =
                conversationService.searchUsersForChat("admin-1", "client", null, "a");
        assertTrue(clientRoleResults.isEmpty());
    }
}
