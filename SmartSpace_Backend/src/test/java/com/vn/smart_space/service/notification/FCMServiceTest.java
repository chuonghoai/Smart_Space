package com.vn.smart_space.service.notification;

import static org.junit.jupiter.api.Assertions.assertNotNull;

import java.util.List;
import java.util.Map;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import com.google.firebase.messaging.Message;
import com.google.firebase.messaging.MulticastMessage;
import com.vn.smart_space.dto.request.notification.NotificationRequest;
import com.vn.smart_space.repository.DeviceTokenRepository;

@ExtendWith(MockitoExtension.class)
class FCMServiceTest {

    @Mock
    DeviceTokenRepository deviceTokenRepository;

    @InjectMocks
    FCMService fcmService;

    @Test
    void buildsNormalAndHighPriorityAndroidDataOnlyMessagesCleanly() {
        NotificationRequest normal = new NotificationRequest("Title", "Body", Map.of("type", "REPORT_DETAIL"));
        Message normalMsg = fcmService.buildMessage("token-1", normal);
        assertNotNull(normalMsg);

        NotificationRequest sosAdmin = NotificationRequest.builder()
                .title("SOS alert")
                .body("User sent SOS")
                .data(Map.of("type", "SOS_ALERT", "payload", "{\"sosId\":\"sos-1\"}"))
                .highPriority(true)
                .androidDataOnly(true)
                .androidChannelId("smartspace_admin_sos_urgent")
                .build();
        Message sosSingle = fcmService.buildMessage("token-1", sosAdmin);
        MulticastMessage sosMulti = fcmService.buildMulticastMessage(List.of("token-1", "token-2"), sosAdmin);
        assertNotNull(sosSingle);
        assertNotNull(sosMulti);
    }
}
