package com.vn.smart_space.service.notification;

import java.util.List;
import java.util.Map;

import org.springframework.stereotype.Service;

import com.google.firebase.messaging.AndroidConfig;
import com.google.firebase.messaging.AndroidNotification;
import com.google.firebase.messaging.ApnsConfig;
import com.google.firebase.messaging.Aps;
import com.google.firebase.messaging.ApsAlert;
import com.google.firebase.messaging.BatchResponse;
import com.google.firebase.messaging.FirebaseMessaging;
import com.google.firebase.messaging.FirebaseMessagingException;
import com.google.firebase.messaging.Message;
import com.google.firebase.messaging.MulticastMessage;
import com.google.firebase.messaging.Notification;
import com.google.firebase.messaging.WebpushConfig;
import com.google.firebase.messaging.WebpushNotification;
import com.vn.smart_space.dto.request.notification.NotificationRequest;
import com.vn.smart_space.repository.DeviceTokenRepository;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;

@Service
@Slf4j(topic = "FCM_SERVICE")
@RequiredArgsConstructor
public class FCMService implements IFCMService {

    static final long HIGH_PRIORITY_TTL_MILLIS = 60_000L;

    private final DeviceTokenRepository deviceTokenRepository;

    @Override
    public void sendToUser(String userId, NotificationRequest request) {
        List<String> tokens = deviceTokenRepository.findFcmTokensByUserId(userId);
        if (tokens.isEmpty()) {
            log.warn("No FCM tokens for user: {}", userId);
            return;
        }

        if (tokens.size() == 1) {
            sendToToken(tokens.get(0), request);
        } else {
            sendToMultipleTokens(tokens, request);
        }
    }

    @Override
    public void sendToToken(String fcmToken, NotificationRequest request) {
        if (fcmToken == null || fcmToken.isBlank()) {
            return;
        }
        try {
            Message message = buildMessage(fcmToken, request);
            String response = FirebaseMessaging.getInstance().send(message);
            log.info("FCM sent: {}", response);
        } catch (FirebaseMessagingException e) {
            String tokenPrefix = fcmToken.length() > 20 ? fcmToken.substring(0, 20) : fcmToken;
            log.error("FCM failed for token {}: {}", tokenPrefix, e.getMessage());
        } catch (Exception e) {
            String tokenPrefix = fcmToken.length() > 20 ? fcmToken.substring(0, 20) : fcmToken;
            log.error("Unexpected FCM error for token {}: {}", tokenPrefix, e.getMessage());
        }
    }

    @Override
    public void sendToMultipleTokens(List<String> tokens, NotificationRequest request) {
        if (tokens == null || tokens.isEmpty()) {
            return;
        }
        MulticastMessage message = buildMulticastMessage(tokens, request);

        try {
            BatchResponse response = FirebaseMessaging.getInstance().sendEachForMulticast(message);
            log.info("FCM multicast: {} success, {} failed",
                    response.getSuccessCount(), response.getFailureCount());
        } catch (FirebaseMessagingException e) {
            log.error("FCM multicast failed: {}", e.getMessage());
        } catch (Exception e) {
            log.error("Unexpected FCM multicast error: {}", e.getMessage());
        }
    }

    Message buildMessage(String fcmToken, NotificationRequest request) {
        String title = request.title() != null ? request.title() : "";
        String body = request.body() != null ? request.body() : "";
        Map<String, String> data = request.data() != null ? request.data() : Map.of();

        Message.Builder builder = Message.builder()
                .setToken(fcmToken)
                .putAllData(data);

        if (request.androidDataOnly()) {
            // Android data-only + HIGH priority để background FCM handler luôn chạy và mở Full-Screen Intent;
            // vẫn giữ thông báo cho Web/iOS qua webpush & apns.
            builder.setAndroidConfig(AndroidConfig.builder()
                    .setPriority(AndroidConfig.Priority.HIGH)
                    .setTtl(HIGH_PRIORITY_TTL_MILLIS)
                    .build());
            builder.setWebpushConfig(buildWebpushConfig(title, body));
            builder.setApnsConfig(buildApnsConfig(title, body));
        } else {
            builder.setNotification(Notification.builder()
                    .setTitle(title)
                    .setBody(body)
                    .build());
            if (request.highPriority()) {
                builder.setAndroidConfig(buildHighPriorityAndroidConfig(request.androidChannelId()));
            }
        }
        return builder.build();
    }

    MulticastMessage buildMulticastMessage(List<String> tokens, NotificationRequest request) {
        String title = request.title() != null ? request.title() : "";
        String body = request.body() != null ? request.body() : "";
        Map<String, String> data = request.data() != null ? request.data() : Map.of();

        MulticastMessage.Builder builder = MulticastMessage.builder()
                .addAllTokens(tokens)
                .putAllData(data);

        if (request.androidDataOnly()) {
            builder.setAndroidConfig(AndroidConfig.builder()
                    .setPriority(AndroidConfig.Priority.HIGH)
                    .setTtl(HIGH_PRIORITY_TTL_MILLIS)
                    .build());
            builder.setWebpushConfig(buildWebpushConfig(title, body));
            builder.setApnsConfig(buildApnsConfig(title, body));
        } else {
            builder.setNotification(Notification.builder()
                    .setTitle(title)
                    .setBody(body)
                    .build());
            if (request.highPriority()) {
                builder.setAndroidConfig(buildHighPriorityAndroidConfig(request.androidChannelId()));
            }
        }
        return builder.build();
    }

    private static AndroidConfig buildHighPriorityAndroidConfig(String channelId) {
        AndroidConfig.Builder android = AndroidConfig.builder()
                .setPriority(AndroidConfig.Priority.HIGH)
                .setTtl(HIGH_PRIORITY_TTL_MILLIS);
        if (channelId != null && !channelId.isBlank()) {
            android.setNotification(AndroidNotification.builder()
                    .setChannelId(channelId)
                    .setPriority(AndroidNotification.Priority.MAX)
                    .build());
        }
        return android.build();
    }

    private static WebpushConfig buildWebpushConfig(String title, String body) {
        return WebpushConfig.builder()
                .setNotification(WebpushNotification.builder()
                        .setTitle(title)
                        .setBody(body)
                        .build())
                .build();
    }

    private static ApnsConfig buildApnsConfig(String title, String body) {
        return ApnsConfig.builder()
                .setAps(Aps.builder()
                        .setAlert(ApsAlert.builder()
                                .setTitle(title)
                                .setBody(body)
                                .build())
                        .setSound("default")
                        .build())
                .build();
    }
}
