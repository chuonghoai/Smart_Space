package com.vn.smart_space.service.notification;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;

import java.time.Instant;
import java.util.List;
import java.util.Map;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.test.util.ReflectionTestUtils;

import com.google.firebase.messaging.AndroidConfig;
import com.google.firebase.messaging.AndroidNotification;
import com.google.firebase.messaging.ApnsConfig;
import com.google.firebase.messaging.Message;
import com.google.firebase.messaging.MulticastMessage;
import com.google.firebase.messaging.Notification;
import com.google.firebase.messaging.WebpushConfig;
import com.vn.smart_space.dto.request.notification.NotificationRequest;
import com.vn.smart_space.repository.DeviceTokenRepository;

@ExtendWith(MockitoExtension.class)
class FCMServiceTest {

    @Mock
    DeviceTokenRepository deviceTokenRepository;

    @InjectMocks
    FCMService fcmService;

    @Test
    @SuppressWarnings("unchecked")
    void buildsNormalMessageWithNotificationAndNoHighPriorityOverrides() {
        NotificationRequest normal = new NotificationRequest("Title", "Body", Map.of("type", "REPORT_DETAIL"));
        Message msg = fcmService.buildMessage("token-1", normal);

        assertEquals("token-1", ReflectionTestUtils.getField(msg, "token"));
        assertEquals(Map.of("type", "REPORT_DETAIL"), ReflectionTestUtils.getField(msg, "data"));

        Notification notification = (Notification) ReflectionTestUtils.getField(msg, "notification");
        assertNotNull(notification);
        assertEquals("Title", ReflectionTestUtils.getField(notification, "title"));
        assertEquals("Body", ReflectionTestUtils.getField(notification, "body"));

        assertNull(ReflectionTestUtils.getField(msg, "androidConfig"));
        assertNull(ReflectionTestUtils.getField(msg, "webpushConfig"));
        assertNull(ReflectionTestUtils.getField(msg, "apnsConfig"));
    }

    @Test
    @SuppressWarnings("unchecked")
    void buildsHighPriorityAndroidDataOnlySingleAndMulticastMessages() {
        NotificationRequest sosAdmin = NotificationRequest.builder()
                .title("SOS alert")
                .body("User sent SOS")
                .data(Map.of("type", "SOS_ALERT", "payload", "{\"sosId\":\"sos-1\"}"))
                .highPriority(true)
                .androidDataOnly(true)
                .build();

        long beforeSec = Instant.now().getEpochSecond();
        Message single = fcmService.buildMessage("token-1", sosAdmin);
        MulticastMessage multi = fcmService.buildMulticastMessage(List.of("token-1", "token-2"), sosAdmin);
        long afterSec = Instant.now().getEpochSecond();

        assertEquals("token-1", ReflectionTestUtils.getField(single, "token"));
        assertEquals(List.of("token-1", "token-2"), ReflectionTestUtils.getField(multi, "tokens"));

        for (Object target : List.of(single, multi)) {
            assertNull(ReflectionTestUtils.getField(target, "notification"));
            assertEquals(
                    Map.of("type", "SOS_ALERT", "payload", "{\"sosId\":\"sos-1\"}"),
                    ReflectionTestUtils.getField(target, "data"));

            AndroidConfig android = (AndroidConfig) ReflectionTestUtils.getField(target, "androidConfig");
            assertNotNull(android);
            assertEquals("high", ReflectionTestUtils.getField(android, "priority"));
            assertEquals("60s", ReflectionTestUtils.getField(android, "ttl"));
            assertNull(ReflectionTestUtils.getField(android, "notification"));

            WebpushConfig webpush = (WebpushConfig) ReflectionTestUtils.getField(target, "webpushConfig");
            assertNotNull(webpush);
            Map<String, String> webHeaders = (Map<String, String>) ReflectionTestUtils.getField(webpush, "headers");
            assertEquals("60", webHeaders.get("TTL"));
            assertEquals("high", webHeaders.get("Urgency"));
            Map<String, Object> webNotif = (Map<String, Object>) ReflectionTestUtils.getField(webpush, "notification");
            assertEquals("SOS alert", webNotif.get("title"));
            assertEquals("User sent SOS", webNotif.get("body"));

            ApnsConfig apns = (ApnsConfig) ReflectionTestUtils.getField(target, "apnsConfig");
            assertNotNull(apns);
            Map<String, String> apnsHeaders = (Map<String, String>) ReflectionTestUtils.getField(apns, "headers");
            assertEquals("10", apnsHeaders.get("apns-priority"));
            long expiration = Long.parseLong(apnsHeaders.get("apns-expiration"));
            assertTrue(expiration >= beforeSec + 60 && expiration <= afterSec + 60);
            Map<String, Object> apnsPayload = (Map<String, Object>) ReflectionTestUtils.getField(apns, "payload");
            Map<String, Object> aps = (Map<String, Object>) apnsPayload.get("aps");
            assertEquals("default", aps.get("sound"));
            assertNotNull(aps.get("alert"));
        }
    }

    @Test
    @SuppressWarnings("unchecked")
    void buildsHighPriorityNotificationMessageWithChannelAndWebpushApnsHeaders() {
        NotificationRequest req = NotificationRequest.builder()
                .title("SOS acknowledged")
                .body("Admin is helping")
                .data(Map.of("type", "SOS_ALERT", "payload", "{}"))
                .highPriority(true)
                .androidDataOnly(false)
                .androidChannelId("sos_channel")
                .build();

        Message msg = fcmService.buildMessage("token-1", req);

        Notification notif = (Notification) ReflectionTestUtils.getField(msg, "notification");
        assertNotNull(notif);
        assertEquals("SOS acknowledged", ReflectionTestUtils.getField(notif, "title"));

        AndroidConfig android = (AndroidConfig) ReflectionTestUtils.getField(msg, "androidConfig");
        assertNotNull(android);
        assertEquals("high", ReflectionTestUtils.getField(android, "priority"));
        AndroidNotification androidNotif = (AndroidNotification) ReflectionTestUtils.getField(android, "notification");
        assertNotNull(androidNotif);
        assertEquals("sos_channel", ReflectionTestUtils.getField(androidNotif, "channelId"));

        WebpushConfig webpush = (WebpushConfig) ReflectionTestUtils.getField(msg, "webpushConfig");
        assertNotNull(webpush);
        Map<String, String> webHeaders = (Map<String, String>) ReflectionTestUtils.getField(webpush, "headers");
        assertEquals("60", webHeaders.get("TTL"));
        assertEquals("high", webHeaders.get("Urgency"));

        ApnsConfig apns = (ApnsConfig) ReflectionTestUtils.getField(msg, "apnsConfig");
        assertNotNull(apns);
        Map<String, String> apnsHeaders = (Map<String, String>) ReflectionTestUtils.getField(apns, "headers");
        assertEquals("10", apnsHeaders.get("apns-priority"));
        assertNotNull(apnsHeaders.get("apns-expiration"));
    }
}
