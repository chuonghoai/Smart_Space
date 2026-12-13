package com.vn.smart_space.service.notification;

import java.time.Instant;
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
    static final long HIGH_PRIORITY_TTL_SECONDS = 60L;
    static final String WEBPUSH_TTL_SECONDS = "60";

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
        Map<String, String> data = request.data() != null ? request.data() : Map.of();
        DeliveryConfig config = resolveDeliveryConfig(request);

        Message.Builder builder = Message.builder()
                .setToken(fcmToken)
                .putAllData(data);
        if (config.notification() != null) {
            builder.setNotification(config.notification());
        }
        if (config.androidConfig() != null) {
            builder.setAndroidConfig(config.androidConfig());
        }
        if (config.webpushConfig() != null) {
            builder.setWebpushConfig(config.webpushConfig());
        }
        if (config.apnsConfig() != null) {
            builder.setApnsConfig(config.apnsConfig());
        }
        return builder.build();
    }

    MulticastMessage buildMulticastMessage(List<String> tokens, NotificationRequest request) {
        Map<String, String> data = request.data() != null ? request.data() : Map.of();
        DeliveryConfig config = resolveDeliveryConfig(request);

        MulticastMessage.Builder builder = MulticastMessage.builder()
                .addAllTokens(tokens)
                .putAllData(data);
        if (config.notification() != null) {
            builder.setNotification(config.notification());
        }
        if (config.androidConfig() != null) {
            builder.setAndroidConfig(config.androidConfig());
        }
        if (config.webpushConfig() != null) {
            builder.setWebpushConfig(config.webpushConfig());
        }
        if (config.apnsConfig() != null) {
            builder.setApnsConfig(config.apnsConfig());
        }
        return builder.build();
    }

    private static DeliveryConfig resolveDeliveryConfig(NotificationRequest request) {
        String title = request.title() != null ? request.title() : "";
        String body = request.body() != null ? request.body() : "";

        if (request.androidDataOnly()) {
            // Android data-only + HIGH priority để background FCM handler luôn chạy và mở Full-Screen Intent;
            // vẫn giữ thông báo cho Web/iOS qua webpush & apns.
            AndroidConfig android = AndroidConfig.builder()
                    .setPriority(AndroidConfig.Priority.HIGH)
                    .setTtl(HIGH_PRIORITY_TTL_MILLIS)
                    .build();
            return new DeliveryConfig(
                    null,
                    android,
                    buildHighPriorityWebpushConfig(title, body, true),
                    buildHighPriorityApnsConfig(title, body, true));
        }

        Notification notification = Notification.builder()
                .setTitle(title)
                .setBody(body)
                .build();
        if (request.highPriority()) {
            return new DeliveryConfig(
                    notification,
                    buildHighPriorityAndroidConfig(request.androidChannelId()),
                    buildHighPriorityWebpushConfig(title, body, false),
                    buildHighPriorityApnsConfig(title, body, false));
        }
        return new DeliveryConfig(notification, null, null, null);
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

    private static WebpushConfig buildHighPriorityWebpushConfig(String title, String body, boolean includeNotification) {
        WebpushConfig.Builder webpush = WebpushConfig.builder()
                .putHeader("TTL", WEBPUSH_TTL_SECONDS)
                .putHeader("Urgency", "high");
        if (includeNotification) {
            webpush.setNotification(WebpushNotification.builder()
                    .setTitle(title)
                    .setBody(body)
                    .build());
        }
        return webpush.build();
    }

    private static ApnsConfig buildHighPriorityApnsConfig(String title, String body, boolean includeAlert) {
        String expiration = String.valueOf(Instant.now().getEpochSecond() + HIGH_PRIORITY_TTL_SECONDS);
        Aps.Builder aps = Aps.builder().setSound("default");
        if (includeAlert) {
            aps.setAlert(ApsAlert.builder()
                    .setTitle(title)
                    .setBody(body)
                    .build());
        }
        return ApnsConfig.builder()
                .putHeader("apns-priority", "10")
                .putHeader("apns-expiration", expiration)
                .setAps(aps.build())
                .build();
    }

    private record DeliveryConfig(
            Notification notification,
            AndroidConfig androidConfig,
            WebpushConfig webpushConfig,
            ApnsConfig apnsConfig) {
    }
}
