package com.vn.smart_space.service.sos;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.doThrow;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import java.util.List;
import java.util.Locale;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.MessageSource;
import org.springframework.core.task.TaskExecutor;
import org.springframework.messaging.simp.SimpMessagingTemplate;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.vn.smart_space.dto.request.notification.NotificationRequest;
import com.vn.smart_space.dto.response.notification.NotificationEvent;
import com.vn.smart_space.dto.response.sos.SosAlertResponse;
import com.vn.smart_space.dto.response.sos.SosRealtimeEvent;
import com.vn.smart_space.dto.response.sos.SosUserResponse;
import com.vn.smart_space.model.User;
import com.vn.smart_space.service.mail.IMailService;
import com.vn.smart_space.service.notification.IFCMService;
import com.vn.smart_space.service.notification.INotificationService;

@ExtendWith(MockitoExtension.class)
class SosNotifierTest {

    @Mock
    MessageSource messageSource;
    @Mock
    IFCMService fcmService;
    @Mock
    INotificationService notificationService;
    @Mock
    SimpMessagingTemplate messagingTemplate;
    @Mock
    IMailService mailService;

    SosNotifier notifier;

    @BeforeEach
    void setUp() {
        TaskExecutor directExecutor = Runnable::run;
        notifier = new SosNotifier(
                messageSource,
                fcmService,
                notificationService,
                messagingTemplate,
                new ObjectMapper(),
                mailService,
                directExecutor);
    }

    // Test Case ID: SMP-500
    // Description: Bắt đầu SOS gửi thông báo trong app, WebSocket, FCM và sự kiện realtime; kỳ vọng: Mỗi người nhận có thông báo qua đủ kênh; phát sự kiện realtime.
    @Test
    void notifyStartedSendsInAppWebSocketFcmAndRealtimeEvent() {
        stubMessages();
        User sender = user("sender-1", "Nguyen Van A", "vi");
        User admin = user("admin-1", "Admin", "vi");
        User contact = user("contact-1", "Guardian", "en");
        SosAlertResponse sos = SosAlertResponse.builder()
                .id("sos-1")
                .status("ACTIVE")
                .latitude(10.77)
                .longitude(106.70)
                .user(SosUserResponse.builder().id("sender-1").fullName("Nguyen Van A").build())
                .build();

        notifier.notifyStarted(sos, sender, List.of(admin), List.of(contact));

        verify(notificationService).createNotification(
                eq("admin-1"),
                eq("notification.sos.new.title"),
                eq("notification.sos.new.message"),
                anyString());
        verify(notificationService).createNotification(
                eq("contact-1"),
                eq("notification.sos.contact.title"),
                eq("notification.sos.contact.message"),
                anyString());

        verify(messagingTemplate).convertAndSendToUser(
                eq("admin-1"), eq("/queue/notifications"), any(NotificationEvent.class));
        verify(messagingTemplate).convertAndSendToUser(
                eq("contact-1"), eq("/queue/notifications"), any(NotificationEvent.class));

        ArgumentCaptor<NotificationRequest> fcmCaptor = ArgumentCaptor.forClass(NotificationRequest.class);
        verify(fcmService).sendToUser(eq("admin-1"), fcmCaptor.capture());
        assertEquals(SosNotifier.TYPE, fcmCaptor.getValue().data().get("type"));
        assertTrue(fcmCaptor.getValue().highPriority());
        assertTrue(fcmCaptor.getValue().androidDataOnly());
        assertNull(fcmCaptor.getValue().androidChannelId());
        assertTrue(fcmCaptor.getValue().data().get("payload").contains("sos-1"));
        assertTrue(fcmCaptor.getValue().data().get("payload").contains("10.77"));
        assertTrue(fcmCaptor.getValue().data().get("payload").contains("Nguyen Van A"));
        verify(fcmService).sendToUser(eq("contact-1"), any(NotificationRequest.class));

        ArgumentCaptor<SosRealtimeEvent> wsCaptor = ArgumentCaptor.forClass(SosRealtimeEvent.class);
        verify(messagingTemplate).convertAndSendToUser(eq("admin-1"), eq("/queue/sos"), wsCaptor.capture());
        assertEquals(SosNotifier.EVENT_STARTED, wsCaptor.getValue().event());
        assertEquals("sos-1", wsCaptor.getValue().sos().getId());
        verify(messagingTemplate).convertAndSendToUser(
                eq("contact-1"), eq("/queue/sos"), eq(new SosRealtimeEvent(SosNotifier.EVENT_STARTED, sos)));
    }

    // Test Case ID: SMP-501
    // Description: Cập nhật vị trí SOS chỉ phát realtime; kỳ vọng: Chỉ phát sự kiện realtime, không tạo thông báo.
    @Test
    void notifyLocationBroadcastsRealtimeOnly() {
        SosAlertResponse sos = SosAlertResponse.builder().id("sos-1").status("ACTIVE").build();

        notifier.notifyLocation(sos, List.of("sender-1", "admin-1", "contact-1"));

        verifyNoInteractions(fcmService, notificationService);
        verify(messagingTemplate).convertAndSendToUser(
                eq("sender-1"), eq("/queue/sos"), eq(new SosRealtimeEvent(SosNotifier.EVENT_LOCATION, sos)));
        verify(messagingTemplate).convertAndSendToUser(
                eq("admin-1"), eq("/queue/sos"), eq(new SosRealtimeEvent(SosNotifier.EVENT_LOCATION, sos)));
        verify(messagingTemplate).convertAndSendToUser(
                eq("contact-1"), eq("/queue/sos"), eq(new SosRealtimeEvent(SosNotifier.EVENT_LOCATION, sos)));
    }

    // Test Case ID: SMP-502
    // Description: Tiếp nhận SOS báo người gửi và phát realtime; kỳ vọng: Người gửi nhận thông báo; phát sự kiện realtime.
    @Test
    void notifyAcknowledgedNotifiesSenderAndBroadcastsRealtime() {
        stubMessages();
        User sender = user("sender-1", "Nguyen Van A", "vi");
        User admin = user("admin-1", "Admin", "vi");
        SosAlertResponse sos = SosAlertResponse.builder().id("sos-1").status("ACKNOWLEDGED").build();

        notifier.notifyAcknowledged(sos, sender, admin, List.of("sender-1", "admin-1"));

        verify(notificationService).createNotification(
                eq("sender-1"),
                eq("notification.sos.acknowledged.title"),
                eq("notification.sos.acknowledged.message"),
                anyString());
        verify(messagingTemplate).convertAndSendToUser(
                eq("sender-1"), eq("/queue/notifications"), any(NotificationEvent.class));
        verify(fcmService).sendToUser(eq("sender-1"), any(NotificationRequest.class));
        verify(fcmService, never()).sendToUser(eq("admin-1"), any(NotificationRequest.class));

        verify(messagingTemplate).convertAndSendToUser(
                eq("sender-1"), eq("/queue/sos"), eq(new SosRealtimeEvent(SosNotifier.EVENT_ACKNOWLEDGED, sos)));
        verify(messagingTemplate).convertAndSendToUser(
                eq("admin-1"), eq("/queue/sos"), eq(new SosRealtimeEvent(SosNotifier.EVENT_ACKNOWLEDGED, sos)));
    }

    // Test Case ID: SMP-503
    // Description: Hoàn tất SOS báo người nhận và tùy chọn báo người gửi; kỳ vọng: Người nhận luôn được báo; người gửi được báo theo cờ.
    @Test
    void notifyResolvedNotifiesRecipientsAndOptionallySender() {
        stubMessages();
        User sender = user("sender-1", "Nguyen Van A", "vi");
        User admin = user("admin-1", "Admin", "vi");
        User contact = user("contact-1", "Guardian", "vi");
        SosAlertResponse sos = SosAlertResponse.builder().id("sos-1").status("RESOLVED").build();

        notifier.notifyResolved(sos, sender, "handled", true,
                List.of(admin), List.of(contact), List.of("sender-1", "admin-1", "contact-1"));

        verify(fcmService).sendToUser(eq("admin-1"), any(NotificationRequest.class));
        verify(fcmService).sendToUser(eq("contact-1"), any(NotificationRequest.class));
        verify(fcmService).sendToUser(eq("sender-1"), any(NotificationRequest.class));
        verify(messagingTemplate).convertAndSendToUser(
                eq("sender-1"), eq("/queue/sos"), eq(new SosRealtimeEvent(SosNotifier.EVENT_RESOLVED, sos)));

        notifier.notifyResolved(sos, sender, "safe", false,
                List.of(admin), List.of(contact), List.of("sender-1", "admin-1", "contact-1"));

        // Khi notifySender=false, sender vẫn chỉ được gửi FCM đúng 1 lần từ lần gọi trên
        verify(fcmService).sendToUser(eq("sender-1"), any(NotificationRequest.class));
    }

    // Test Case ID: SMP-504
    // Description: Lỗi gửi cho một người nhận không chặn người khác và realtime; kỳ vọng: Người nhận khác vẫn được báo; sự kiện realtime vẫn phát.
    @Test
    void pushFailureForOneRecipientDoesNotBlockOtherRecipientsOrRealtime() {
        stubMessages();
        User sender = user("sender-1", "Nguyen Van A", "vi");
        User admin1 = user("admin-1", "Admin 1", "vi");
        User admin2 = user("admin-2", "Admin 2", "vi");
        SosAlertResponse sos = SosAlertResponse.builder().id("sos-1").status("ACTIVE").build();

        doThrow(new RuntimeException("fcm unavailable"))
                .when(fcmService).sendToUser(eq("admin-1"), any(NotificationRequest.class));

        notifier.notifyStarted(sos, sender, List.of(admin1, admin2), List.of());

        verify(notificationService).createNotification(
                eq("admin-2"), eq("notification.sos.new.title"), eq("notification.sos.new.message"), anyString());
        verify(fcmService).sendToUser(eq("admin-2"), any(NotificationRequest.class));
        verify(messagingTemplate).convertAndSendToUser(
                eq("admin-1"), eq("/queue/sos"), eq(new SosRealtimeEvent(SosNotifier.EVENT_STARTED, sos)));
        verify(messagingTemplate).convertAndSendToUser(
                eq("admin-2"), eq("/queue/sos"), eq(new SosRealtimeEvent(SosNotifier.EVENT_STARTED, sos)));
    }

    // Test Case ID: SMP-505
    // Description: Thông báo tiếp nhận mang ảnh đại diện của Admin; kỳ vọng: Payload chứa avatarUrl.
    @Test
    void notifyAcknowledgedCapturesAdminAvatarUrlInPayload() throws Exception {
        stubMessages();
        User sender = user("sender-1", "Nguyen Van A", "vi");
        User admin = user("admin-1", "Admin", "vi");
        admin.setAvatarUrl("https://cdn.test/admin.png");
        SosAlertResponse sos = SosAlertResponse.builder().id("sos-1").status("ACKNOWLEDGED").build();

        notifier.notifyAcknowledged(sos, sender, admin, List.of("sender-1"));

        ArgumentCaptor<NotificationRequest> fcmCaptor = ArgumentCaptor.forClass(NotificationRequest.class);
        verify(fcmService).sendToUser(eq("sender-1"), fcmCaptor.capture());
        JsonNode payload = new ObjectMapper().readTree(fcmCaptor.getValue().data().get("payload"));
        assertEquals("Admin", payload.get("adminName").asText());
        assertEquals("https://cdn.test/admin.png", payload.get("adminAvatarUrl").asText());
    }

    // Test Case ID: SMP-506
    // Description: Cảnh báo báo động giả gửi actionData, FCM và email theo ngôn ngữ người dùng; kỳ vọng: Gửi đủ 3 kênh đúng ngôn ngữ.
    @Test
    void notifyFalseAlarmWarningDispatchesStructuredActionDataFcmAndEmailInUserLanguage() throws Exception {
        stubMessages();
        User offender = user("client-1", "Resident One", "en");
        offender.setEmail("resident@test.vn");

        notifier.notifyFalseAlarmWarning(offender, 3L, "Please stop testing");

        ArgumentCaptor<String> actionCaptor = ArgumentCaptor.forClass(String.class);
        verify(notificationService).createNotification(
                eq("client-1"),
                eq("notification.sos.false_alarm_warning.title"),
                eq("notification.sos.false_alarm_warning.with_note.message"),
                actionCaptor.capture());

        JsonNode actionNode = new ObjectMapper().readTree(actionCaptor.getValue());
        assertEquals(SosNotifier.TYPE_FALSE_ALARM_WARNING, actionNode.get("type").asText());
        assertEquals("client-1", actionNode.get("payload").get("userId").asText());
        assertEquals(3L, actionNode.get("payload").get("falseAlarmCount").asLong());
        assertEquals("Please stop testing", actionNode.get("payload").get("note").asText());

        ArgumentCaptor<NotificationEvent> wsCaptor = ArgumentCaptor.forClass(NotificationEvent.class);
        verify(messagingTemplate).convertAndSendToUser(eq("client-1"), eq("/queue/notifications"), wsCaptor.capture());
        assertEquals(actionCaptor.getValue(), wsCaptor.getValue().getActionData());

        ArgumentCaptor<NotificationRequest> fcmCaptor = ArgumentCaptor.forClass(NotificationRequest.class);
        verify(fcmService).sendToUser(eq("client-1"), fcmCaptor.capture());
        assertEquals(SosNotifier.TYPE_FALSE_ALARM_WARNING, fcmCaptor.getValue().data().get("type"));
        JsonNode fcmPayload = new ObjectMapper().readTree(fcmCaptor.getValue().data().get("payload"));
        assertEquals("client-1", fcmPayload.get("userId").asText());
        assertEquals(3L, fcmPayload.get("falseAlarmCount").asLong());

        verify(messageSource).getMessage(eq("notification.sos.false_alarm_warning.title"), any(), anyString(),
                eq(Locale.ENGLISH));
        verify(mailService).sendSosFalseAlarmWarningEmail(
                "resident@test.vn", "Resident One", 3L, "Please stop testing", "en");
    }

    // Test Case ID: SMP-507
    // Description: Khóa tài khoản trực tiếp gửi actionData, FCM và email; kỳ vọng: Gửi đủ 3 kênh.
    @Test
    void notifyAccountDirectlyLockedDispatchesStructuredActionDataFcmAndEmail() throws Exception {
        stubMessages();
        User target = user("client-2", "Resident Two", "vi");
        target.setEmail("two@test.vn");

        notifier.notifyAccountDirectlyLocked(target, "Repeated false SOS alerts");

        ArgumentCaptor<String> actionCaptor = ArgumentCaptor.forClass(String.class);
        verify(notificationService).createNotification(
                eq("client-2"),
                eq("notification.account.locked.title"),
                eq("notification.account.locked.message"),
                actionCaptor.capture());

        JsonNode actionNode = new ObjectMapper().readTree(actionCaptor.getValue());
        assertEquals(SosNotifier.TYPE_ACCOUNT_LOCKED, actionNode.get("type").asText());
        assertEquals("client-2", actionNode.get("payload").get("userId").asText());
        assertEquals("Repeated false SOS alerts", actionNode.get("payload").get("reason").asText());

        ArgumentCaptor<NotificationRequest> fcmCaptor = ArgumentCaptor.forClass(NotificationRequest.class);
        verify(fcmService).sendToUser(eq("client-2"), fcmCaptor.capture());
        assertEquals(SosNotifier.TYPE_ACCOUNT_LOCKED, fcmCaptor.getValue().data().get("type"));
        JsonNode fcmPayload = new ObjectMapper().readTree(fcmCaptor.getValue().data().get("payload"));
        assertEquals("Repeated false SOS alerts", fcmPayload.get("reason").asText());

        verify(messageSource).getMessage(eq("notification.account.locked.title"), any(), anyString(),
                eq(Locale.forLanguageTag("vi")));
        verify(mailService).sendAccountLockedDirectlyEmail(
                "two@test.vn", "Resident Two", "Repeated false SOS alerts", "vi");
    }

    private void stubMessages() {
        when(messageSource.getMessage(anyString(), any(), anyString(), any(Locale.class)))
                .thenAnswer(inv -> inv.getArgument(0));
    }

    private static User user(String id, String fullName, String language) {
        User user = User.builder().fullName(fullName).language(language).build();
        user.setId(id);
        return user;
    }
}
