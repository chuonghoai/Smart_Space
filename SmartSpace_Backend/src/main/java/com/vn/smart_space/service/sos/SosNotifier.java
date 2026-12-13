package com.vn.smart_space.service.sos;

import java.util.Collection;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.stream.Stream;

import org.springframework.beans.factory.annotation.Qualifier;
import org.springframework.context.MessageSource;
import org.springframework.core.task.TaskExecutor;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.stereotype.Component;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.vn.smart_space.configuration.async.NotificationExecutorConfig;
import com.vn.smart_space.dto.request.notification.NotificationRequest;
import com.vn.smart_space.dto.response.notification.NotificationEvent;
import com.vn.smart_space.dto.response.sos.SosAlertResponse;
import com.vn.smart_space.dto.response.sos.SosRealtimeEvent;
import com.vn.smart_space.dto.response.sos.SosUserResponse;
import com.vn.smart_space.model.User;
import com.vn.smart_space.service.mail.IMailService;
import com.vn.smart_space.service.notification.IFCMService;
import com.vn.smart_space.service.notification.INotificationService;

import lombok.extern.slf4j.Slf4j;

/**
 * Thông báo SOS (type {@code SOS_ALERT}): push + in-app + WebSocket cho admin và
 * liên hệ có tài khoản, và sự kiện realtime qua /user/queue/sos.
 * Người nhận được chụp lại trong transaction; việc gửi chạy sau commit trên
 * executor riêng.
 */
@Slf4j
@Component
public class SosNotifier {

    public static final String TYPE = "SOS_ALERT";
    public static final String TYPE_FALSE_ALARM_WARNING = "SOS_FALSE_ALARM_WARNING";
    public static final String TYPE_ACCOUNT_LOCKED = "ACCOUNT_LOCKED";
    static final String QUEUE = "/queue/sos";

    public static final String EVENT_STARTED = "STARTED";
    public static final String EVENT_LOCATION = "LOCATION";
    public static final String EVENT_ACKNOWLEDGED = "ACKNOWLEDGED";
    public static final String EVENT_RESOLVED = "RESOLVED";
    public static final String EVENT_VERIFIED = "VERIFIED";

    /** Người nhận đã được chụp lại (không giữ entity sang luồng khác). */
    public record Recipient(String id, Locale locale, String email, String fullName, String language) {
        public static Recipient of(User user) {
            return new Recipient(
                    user.getId(),
                    localeOf(user),
                    user.getEmail(),
                    displayName(user),
                    user.getLanguage());
        }
    }

    private final MessageSource messageSource;
    private final IFCMService fcmService;
    private final INotificationService notificationService;
    private final SimpMessagingTemplate messagingTemplate;
    private final ObjectMapper objectMapper;
    private final IMailService mailService;
    private final TaskExecutor executor;

    public SosNotifier(MessageSource messageSource, IFCMService fcmService,
            INotificationService notificationService, SimpMessagingTemplate messagingTemplate,
            ObjectMapper objectMapper, IMailService mailService,
            @Qualifier(NotificationExecutorConfig.SOS_NOTIFICATION_EXECUTOR) TaskExecutor executor) {
        this.messageSource = messageSource;
        this.fcmService = fcmService;
        this.notificationService = notificationService;
        this.messagingTemplate = messagingTemplate;
        this.objectMapper = objectMapper;
        this.mailService = mailService;
        this.executor = executor;
    }

    /** SOS mới: báo toàn bộ admin (FCM data-only ưu tiên cao cho Android FSI) và các liên hệ đã đồng ý. */
    public void notifyStarted(SosAlertResponse sos, User sender, List<User> admins, List<User> appContacts) {
        String name = displayName(sender);
        List<Recipient> adminRecipients = admins.stream().map(Recipient::of).toList();
        List<Recipient> contactRecipients = appContacts.stream().map(Recipient::of).toList();

        afterCommit(() -> {
            adminRecipients.forEach(r -> pushAdminStarted(r, name, sos));
            contactRecipients.forEach(r -> push(r, "notification.sos.contact.title",
                    "notification.sos.contact.message", new Object[] { name },
                    buildBasicPayload(sos.getId(), EVENT_STARTED), false, false, null));
            realtime(ids(adminRecipients, contactRecipients), EVENT_STARTED, sos);
        });
    }

    /** Vị trí mới: chỉ phát realtime, không push để tránh làm phiền mỗi 15 giây. */
    public void notifyLocation(SosAlertResponse sos, Collection<String> watcherIds) {
        List<String> ids = List.copyOf(watcherIds);
        afterCommit(() -> realtime(ids, EVENT_LOCATION, sos));
    }

    /** Admin tiếp nhận: báo người gửi, cập nhật realtime cho mọi người đang theo dõi. */
    public void notifyAcknowledged(SosAlertResponse sos, User sender, User admin, Collection<String> watcherIds) {
        Recipient senderRecipient = Recipient.of(sender);
        String adminName = displayName(admin);
        String adminAvatarUrl = admin != null ? admin.getAvatarUrl() : null;
        List<String> ids = List.copyOf(watcherIds);
        afterCommit(() -> {
            Map<String, Object> payload = buildBasicPayload(sos.getId(), EVENT_ACKNOWLEDGED);
            payload.put("adminName", adminName);
            if (adminAvatarUrl != null) {
                payload.put("adminAvatarUrl", adminAvatarUrl);
            }
            push(senderRecipient, "notification.sos.acknowledged.title", "notification.sos.acknowledged.message",
                    new Object[] { adminName }, payload, true, false, null);
            realtime(ids, EVENT_ACKNOWLEDGED, sos);
        });
    }

    /**
     * SOS kết thúc. {@code outcome}: safe | handled | false_alarm.
     * Người gửi chỉ được báo khi do admin kết thúc (kèm ghi chú nếu có).
     */
    public void notifyResolved(SosAlertResponse sos, User sender, String outcome, boolean notifySender,
            List<User> admins, List<User> appContacts, Collection<String> watcherIds) {
        String name = displayName(sender);
        Recipient senderRecipient = Recipient.of(sender);
        List<Recipient> others = Stream.concat(admins.stream(), appContacts.stream())
                .map(Recipient::of).toList();
        List<String> ids = List.copyOf(watcherIds);
        String titleKey = "notification.sos.resolved." + outcome + ".title";
        String messageKey = "notification.sos.resolved." + outcome + ".message";

        afterCommit(() -> {
            others.forEach(r -> push(r, titleKey, messageKey, new Object[] { name },
                    buildBasicPayload(sos.getId(), EVENT_RESOLVED), false, false, null));
            if (notifySender) {
                String note = sos.getResolutionNote();
                SosUserResponse resolvedBy = sos.getResolvedBy();
                String adminName = resolvedBy != null && resolvedBy.getFullName() != null
                        ? resolvedBy.getFullName()
                        : "";
                Map<String, Object> senderPayload = buildBasicPayload(sos.getId(), EVENT_RESOLVED);
                if (sos.getResolution() != null) {
                    senderPayload.put("resolution", sos.getResolution());
                }
                if (note != null && !note.isBlank()) {
                    senderPayload.put("resolutionNote", note);
                }
                if (!adminName.isBlank()) {
                    senderPayload.put("adminName", adminName);
                }
                boolean hasNote = note != null && !note.isBlank();
                String senderMsgKey = hasNote
                        ? "notification.sos.closed.with_note.message"
                        : "notification.sos.closed.message";
                Object[] senderArgs = hasNote ? new Object[] { adminName, note } : null;
                push(senderRecipient, "notification.sos.closed.title", senderMsgKey, senderArgs,
                        senderPayload, true, false, null);
            }
            realtime(ids, EVENT_RESOLVED, sos);
        });
    }

    /** Admin bổ sung xác minh cho SOS đã đóng: đồng bộ realtime cho mọi admin & người gửi. */
    public void notifyVerified(SosAlertResponse sos, Collection<String> watcherIds) {
        List<String> ids = List.copyOf(watcherIds);
        afterCommit(() -> realtime(ids, EVENT_VERIFIED, sos));
    }

    /** Cảnh báo báo động SOS nhầm: gửi email HTML + thông báo in-app/WS/FCM cho cư dân. */
    public void notifyFalseAlarmWarning(User offender, long falseAlarmCount, String note) {
        Recipient recipient = Recipient.of(offender);
        afterCommit(() -> executor.execute(() -> {
            try {
                String title = msg("notification.sos.false_alarm_warning.title", null, recipient.locale());
                String message = (note != null && !note.isBlank())
                        ? msg("notification.sos.false_alarm_warning.with_note.message",
                                new Object[] { falseAlarmCount, note }, recipient.locale())
                        : msg("notification.sos.false_alarm_warning.message",
                                new Object[] { falseAlarmCount }, recipient.locale());

                Map<String, Object> payloadMap = new LinkedHashMap<>();
                payloadMap.put("userId", recipient.id());
                payloadMap.put("falseAlarmCount", falseAlarmCount);
                if (note != null && !note.isBlank()) {
                    payloadMap.put("note", note);
                }
                dispatchActionNotification(recipient.id(), title, message, TYPE_FALSE_ALARM_WARNING, payloadMap);
            } catch (Exception e) {
                log.warn("[SOS] Failed to push false-alarm warning notification to {}: {}",
                        recipient.id(), e.getMessage());
            }

            try {
                if (recipient.email() != null && !recipient.email().isBlank()) {
                    mailService.sendSosFalseAlarmWarningEmail(
                            recipient.email(), recipient.fullName(), falseAlarmCount, note, recipient.language());
                }
            } catch (Exception e) {
                log.warn("[SOS] Failed to send false-alarm warning email to {}: {}",
                        recipient.id(), e.getMessage());
            }
        }));
    }

    /** Khóa trực tiếp tài khoản cư dân tái phạm báo động SOS nhầm: gửi email + thông báo in-app/WS/FCM. */
    public void notifyAccountDirectlyLocked(User target, String reason) {
        Recipient recipient = Recipient.of(target);
        afterCommit(() -> executor.execute(() -> {
            try {
                String title = msg("notification.account.locked.title", null, recipient.locale());
                String message = msg("notification.account.locked.message", new Object[] { reason },
                        recipient.locale());

                Map<String, Object> payloadMap = new LinkedHashMap<>();
                payloadMap.put("userId", recipient.id());
                if (reason != null && !reason.isBlank()) {
                    payloadMap.put("reason", reason);
                }
                dispatchActionNotification(recipient.id(), title, message, TYPE_ACCOUNT_LOCKED, payloadMap);
            } catch (Exception e) {
                log.warn("[SOS] Failed to push direct-lock notification to {}: {}", recipient.id(), e.getMessage());
            }

            try {
                if (recipient.email() != null && !recipient.email().isBlank()) {
                    mailService.sendAccountLockedDirectlyEmail(
                            recipient.email(), recipient.fullName(), reason, recipient.language());
                }
            } catch (Exception e) {
                log.warn("[SOS] Failed to send direct-lock email to {}: {}", recipient.id(), e.getMessage());
            }
        }));
    }

    private void dispatchActionNotification(String userId, String title, String message, String type,
            Map<String, Object> payloadMap) throws Exception {
        String payloadJson = objectMapper.writeValueAsString(payloadMap);
        String actionData = objectMapper.writeValueAsString(Map.of("type", type, "payload", payloadMap));
        notificationService.createNotification(userId, title, message, actionData);
        messagingTemplate.convertAndSendToUser(userId, "/queue/notifications",
                new NotificationEvent(title, message, actionData, null, Map.of("shouldRefresh", true)));
        fcmService.sendToUser(userId, new NotificationRequest(title, message,
                Map.of("type", type, "payload", payloadJson)));
    }

    // Gửi

    private void pushAdminStarted(Recipient recipient, String senderName, SosAlertResponse sos) {
        executor.execute(() -> {
            try {
                String title = msg("notification.sos.new.title", new Object[] { senderName }, recipient.locale());
                String body = msg("notification.sos.new.message", new Object[] { senderName }, recipient.locale());

                Map<String, Object> payloadMap = new LinkedHashMap<>();
                payloadMap.put("sosId", sos.getId());
                payloadMap.put("event", EVENT_STARTED);
                payloadMap.put("title", title);
                payloadMap.put("body", body);
                SosUserResponse senderUser = sos.getUser();
                if (senderUser != null) {
                    payloadMap.put("userId", senderUser.getId());
                    payloadMap.put("userName", senderUser.getFullName());
                    if (senderUser.getAvatarUrl() != null) {
                        payloadMap.put("userAvatarUrl", senderUser.getAvatarUrl());
                    }
                    if (senderUser.getPhone() != null) {
                        payloadMap.put("userPhone", senderUser.getPhone());
                    }
                }
                if (sos.getLatitude() != null) {
                    payloadMap.put("latitude", sos.getLatitude());
                }
                if (sos.getLongitude() != null) {
                    payloadMap.put("longitude", sos.getLongitude());
                }
                if (sos.getMessage() != null && !sos.getMessage().isBlank()) {
                    payloadMap.put("message", sos.getMessage());
                }
                if (sos.getCreatedAt() != null) {
                    payloadMap.put("createdAt", sos.getCreatedAt().toString());
                }

                String payloadJson = objectMapper.writeValueAsString(payloadMap);
                String actionData = objectMapper.writeValueAsString(Map.of("type", TYPE, "payload", payloadMap));

                notificationService.createNotification(recipient.id(), title, body, actionData);
                messagingTemplate.convertAndSendToUser(recipient.id(), "/queue/notifications",
                        new NotificationEvent(title, body, actionData, null, Map.of("shouldRefresh", true)));
                fcmService.sendToUser(recipient.id(), NotificationRequest.builder()
                        .title(title)
                        .body(body)
                        .data(Map.of("type", TYPE, "payload", payloadJson))
                        .highPriority(true)
                        .androidDataOnly(true)
                        .build());
            } catch (Exception e) {
                log.warn("[SOS] Failed to notify admin {} about {}: {}", recipient.id(), sos.getId(), e.getMessage());
            }
        });
    }

    private void push(Recipient recipient, String titleKey, String messageKey, Object[] args,
            Map<String, Object> payloadMap, boolean highPriority, boolean androidDataOnly, String androidChannelId) {
        executor.execute(() -> {
            try {
                String title = msg(titleKey, args, recipient.locale());
                String message = msg(messageKey, args, recipient.locale());
                String payload = objectMapper.writeValueAsString(payloadMap);
                String actionData = objectMapper.writeValueAsString(Map.of("type", TYPE, "payload", payloadMap));

                notificationService.createNotification(recipient.id(), title, message, actionData);
                messagingTemplate.convertAndSendToUser(recipient.id(), "/queue/notifications",
                        new NotificationEvent(title, message, actionData, null, Map.of("shouldRefresh", true)));
                fcmService.sendToUser(recipient.id(), NotificationRequest.builder()
                        .title(title)
                        .body(message)
                        .data(Map.of("type", TYPE, "payload", payload))
                        .highPriority(highPriority)
                        .androidDataOnly(androidDataOnly)
                        .androidChannelId(androidChannelId)
                        .build());
            } catch (Exception e) {
                log.warn("[SOS] Failed to notify user {} about {}: {}",
                        recipient.id(), payloadMap.get("sosId"), e.getMessage());
            }
        });
    }

    private static Map<String, Object> buildBasicPayload(String sosId, String event) {
        Map<String, Object> payload = new LinkedHashMap<>();
        payload.put("sosId", sosId);
        payload.put("event", event);
        return payload;
    }

    private void realtime(Collection<String> userIds, String event, SosAlertResponse sos) {
        SosRealtimeEvent payload = new SosRealtimeEvent(event, sos);
        for (String userId : userIds) {
            try {
                messagingTemplate.convertAndSendToUser(userId, QUEUE, payload);
            } catch (Exception e) {
                log.warn("[SOS] Failed realtime {} to {}: {}", event, userId, e.getMessage());
            }
        }
    }

    private static void afterCommit(Runnable task) {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.registerSynchronization(new TransactionSynchronization() {
                @Override
                public void afterCommit() {
                    task.run();
                }
            });
        } else {
            task.run();
        }
    }

    // Helpers

    private String msg(String key, Object[] args, Locale locale) {
        return messageSource.getMessage(key, args, key, locale);
    }

    private static List<String> ids(List<Recipient> first, List<Recipient> second) {
        return Stream.concat(first.stream(), second.stream()).map(Recipient::id).distinct().toList();
    }

    static Locale localeOf(User user) {
        return user != null && "en".equalsIgnoreCase(user.getLanguage()) ? Locale.ENGLISH
                : Locale.forLanguageTag("vi");
    }

    static String displayName(User user) {
        if (user == null) {
            return "";
        }
        if (user.getFullName() != null && !user.getFullName().isBlank()) {
            return user.getFullName().trim();
        }
        return user.getEmail() != null ? user.getEmail().trim() : "";
    }
}
