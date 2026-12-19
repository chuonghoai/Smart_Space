package com.vn.smart_space.service.notification;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Optional;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.MessageSource;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageImpl;
import org.springframework.data.domain.Pageable;
import org.springframework.messaging.simp.SimpMessagingTemplate;

import com.vn.smart_space.dto.PageResponse;
import com.vn.smart_space.dto.response.notification.NotificationResponse;
import com.vn.smart_space.exception.ResourceNotFoundException;
import com.vn.smart_space.model.Notification;
import com.vn.smart_space.model.User;
import com.vn.smart_space.model.UserNotificationState;
import com.vn.smart_space.repository.NotificationRepository;
import com.vn.smart_space.repository.UserNotificationStateRepository;
import com.vn.smart_space.repository.UserRepository;

@ExtendWith(MockitoExtension.class)
class NotificationServiceImplTest {

    @Mock
    private NotificationRepository notificationRepository;
    @Mock
    private UserNotificationStateRepository userNotificationStateRepository;
    @Mock
    private UserRepository userRepository;
    @Mock
    private MessageSource messageSource;
    @Mock
    private SimpMessagingTemplate messagingTemplate;
    @Mock
    private IFCMService fcmService;

    @InjectMocks
    private NotificationServiceImpl notificationService;

    private User makeUser(String id) {
        User u = new User();
        u.setId(id);
        return u;
    }

    private Notification makeBroadcast(String id) {
        Notification n = Notification.builder()
                .title("Broadcast")
                .message("News update")
                .user(null)
                .isRead(false)
                .build();
        n.setId(id);
        n.setCreatedAt(LocalDateTime.of(2026, 12, 18, 12, 0));
        return n;
    }

    private Notification makePersonal(String id, User owner, boolean isRead) {
        Notification n = Notification.builder()
                .title("Personal")
                .message("Report assigned")
                .user(owner)
                .isRead(isRead)
                .build();
        n.setId(id);
        n.setCreatedAt(LocalDateTime.of(2026, 12, 18, 12, 5));
        return n;
    }

    // Test Case ID: SMP-670
    // Description: markAsRead cập nhật trạng thái chưa đọc sẵn có của thông báo broadcast (I-SMP-004).
    @Test
    void markAsReadUpdatesExistingUnreadBroadcastState() {
        Notification broadcast = makeBroadcast("notif-b1");
        UserNotificationState state = UserNotificationState.builder()
                .user(makeUser("u-1"))
                .notification(broadcast)
                .isRead(false)
                .build();

        when(notificationRepository.findById("notif-b1")).thenReturn(Optional.of(broadcast));
        when(userNotificationStateRepository.findByUserIdAndNotificationId("u-1", "notif-b1"))
                .thenReturn(Optional.of(state));

        assertDoesNotThrow(() -> notificationService.markAsRead("u-1", "notif-b1"));

        assertTrue(state.getIsRead());
        verify(userNotificationStateRepository).save(state);
        verify(notificationRepository, never()).save(any());
    }

    // Test Case ID: SMP-671
    // Description: markAsRead tạo trạng thái đã đọc khi broadcast chưa có dòng trạng thái (I-SMP-004).
    @Test
    void markAsReadCreatesReadStateWhenBroadcastHasNoExistingStateRow() {
        Notification broadcast = makeBroadcast("notif-b2");
        when(notificationRepository.findById("notif-b2")).thenReturn(Optional.of(broadcast));
        when(userNotificationStateRepository.findByUserIdAndNotificationId("u-1", "notif-b2"))
                .thenReturn(Optional.empty());

        notificationService.markAsRead("u-1", "notif-b2");

        var captor = org.mockito.ArgumentCaptor.forClass(UserNotificationState.class);
        verify(userNotificationStateRepository).save(captor.capture());
        assertEquals("u-1", captor.getValue().getUser().getId());
        assertEquals("notif-b2", captor.getValue().getNotification().getId());
        assertTrue(captor.getValue().getIsRead());
    }

    // Test Case ID: SMP-672
    // Description: markAsRead không làm gì khi broadcast đã được đọc (I-SMP-004).
    @Test
    void markAsReadDoesNothingWhenBroadcastStateAlreadyRead() {
        Notification broadcast = makeBroadcast("notif-b3");
        UserNotificationState state = UserNotificationState.builder()
                .user(makeUser("u-1"))
                .notification(broadcast)
                .isRead(true)
                .build();

        when(notificationRepository.findById("notif-b3")).thenReturn(Optional.of(broadcast));
        when(userNotificationStateRepository.findByUserIdAndNotificationId("u-1", "notif-b3"))
                .thenReturn(Optional.of(state));

        notificationService.markAsRead("u-1", "notif-b3");

        verify(userNotificationStateRepository, never()).save(any());
    }

    // Test Case ID: SMP-673
    // Description: markAsRead ném lỗi với thông báo cá nhân của người khác (I-SMP-004).
    @Test
    void markAsReadThrowsForOtherUsersPersonalNotification() {
        Notification otherPersonal = makePersonal("notif-p1", makeUser("u-other"), false);
        when(notificationRepository.findById("notif-p1")).thenReturn(Optional.of(otherPersonal));

        assertThrows(ResourceNotFoundException.class, () -> notificationService.markAsRead("u-1", "notif-p1"));
        verify(notificationRepository, never()).save(any());
        verifyNoInteractions(userNotificationStateRepository);
    }

    // Test Case ID: SMP-674
    // Description: markAsRead đánh dấu đã đọc thông báo cá nhân chưa đọc của chính mình (I-SMP-004).
    @Test
    void markAsReadMarksOwnUnreadPersonalNotificationAsRead() {
        Notification personal = makePersonal("notif-p2", makeUser("u-1"), false);
        when(notificationRepository.findById("notif-p2")).thenReturn(Optional.of(personal));

        notificationService.markAsRead("u-1", "notif-p2");

        assertTrue(personal.getIsRead());
        verify(notificationRepository).save(personal);
    }

    // Test Case ID: SMP-675
    // Description: markAllAsRead cập nhật cả thông báo cá nhân và trạng thái broadcast chưa đọc (I-SMP-004).
    @Test
    void markAllAsReadUpdatesBothPersonalAndBroadcastUnreadStates() {
        Notification personalUnread = makePersonal("notif-p1", makeUser("u-1"), false);
        UserNotificationState broadcastUnread = UserNotificationState.builder()
                .user(makeUser("u-1"))
                .notification(makeBroadcast("notif-b1"))
                .isRead(false)
                .build();

        when(notificationRepository.findByUserIdAndIsReadFalse("u-1")).thenReturn(List.of(personalUnread));
        when(userNotificationStateRepository.findByUserIdAndIsReadFalse("u-1")).thenReturn(List.of(broadcastUnread));

        notificationService.markAllAsRead("u-1");

        assertTrue(personalUnread.getIsRead());
        assertTrue(broadcastUnread.getIsRead());
        verify(notificationRepository).saveAll(List.of(personalUnread));
        verify(userNotificationStateRepository).saveAll(List.of(broadcastUnread));
    }

    // Test Case ID: SMP-676
    // Description: Danh sách thông báo lấy trạng thái đọc của broadcast từ UserNotificationState (I-SMP-004).
    @Test
    void getMyNotificationsMapsBroadcastReadStateFromUserNotificationState() {
        Notification personalUnread = makePersonal("notif-p1", makeUser("u-1"), false);
        Notification broadcastRead = makeBroadcast("notif-b-read");
        Notification broadcastUnread = makeBroadcast("notif-b-unread");
        Page<Notification> page = new PageImpl<>(List.of(personalUnread, broadcastRead, broadcastUnread));

        UserNotificationState readState = UserNotificationState.builder()
                .user(makeUser("u-1"))
                .notification(broadcastRead)
                .isRead(true)
                .build();
        UserNotificationState unreadState = UserNotificationState.builder()
                .user(makeUser("u-1"))
                .notification(broadcastUnread)
                .isRead(false)
                .build();

        when(notificationRepository.findByUserIdOrUserIsNullOrderByCreatedAtDesc(eq("u-1"), any(Pageable.class)))
                .thenReturn(page);
        when(userNotificationStateRepository.findByUserIdAndNotificationIdIn(
                eq("u-1"),
                eq(List.of("notif-b-read", "notif-b-unread"))))
                .thenReturn(List.of(readState, unreadState));

        PageResponse<NotificationResponse> response = notificationService.getMyNotifications("u-1", 0, 20, false);

        assertEquals(3, response.getContent().size());
        assertFalse(response.getContent().get(0).getIsRead());
        assertTrue(response.getContent().get(1).getIsRead());
        assertFalse(response.getContent().get(2).getIsRead());
    }
}
