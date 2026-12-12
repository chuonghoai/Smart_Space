package com.vn.smart_space.service.sos;

import static org.junit.jupiter.api.Assertions.assertEquals;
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
