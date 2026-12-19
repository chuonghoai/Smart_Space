package com.vn.smart_space.service.notification;

import java.time.ZoneId;
import java.util.ArrayList;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.stream.Collectors;

import org.springframework.context.MessageSource;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.vn.smart_space.dto.PageResponse;
import com.vn.smart_space.dto.request.notification.NotificationRequest;
import com.vn.smart_space.dto.response.notification.NotificationCountResponse;
import com.vn.smart_space.dto.response.notification.NotificationEvent;
import com.vn.smart_space.dto.response.notification.NotificationResponse;
import com.vn.smart_space.exception.ResourceNotFoundException;
import com.vn.smart_space.model.Notification;
import com.vn.smart_space.model.User;
import com.vn.smart_space.model.UserNotificationState;
import com.vn.smart_space.repository.NotificationRepository;
import com.vn.smart_space.repository.UserNotificationStateRepository;
import com.vn.smart_space.repository.UserRepository;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;

@Service
@RequiredArgsConstructor
@Slf4j
public class NotificationServiceImpl implements INotificationService {

    private static final int MY_NOTIFICATIONS_MAX_PAGE_SIZE = 50;
    private static final ObjectMapper ACTION_DATA_MAPPER = new ObjectMapper();

    private final NotificationRepository notificationRepository;
    private final UserNotificationStateRepository userNotificationStateRepository;
    private final UserRepository userRepository;
    private final MessageSource messageSource;
    private final SimpMessagingTemplate messagingTemplate;
    private final IFCMService fcmService;

    @Override
    @Transactional(readOnly = true)
    public NotificationCountResponse getUnreadCount(String userId) {
        long unreadPersonal = notificationRepository.countUnreadPersonalNotifications(userId);
        long unreadBroadcast = userNotificationStateRepository.countUnreadBroadcastNotificationsByUser(userId);
        
        long totalUnread = unreadPersonal + unreadBroadcast;

        return NotificationCountResponse.builder()
                .notifNumber(totalUnread)
                .build();
    }

    @Override
    @Transactional
    public Notification createNotification(String userId, String title, String message, String actionData) {
        return createNotification(userId, title, message, actionData, null);
    }

    @Override
    @Transactional
    public Notification createNotification(String userId, String title, String message, String actionData, String imageUrl) {
        User user = new User();
        user.setId(userId);
        Notification notification = Notification.builder()
                .title(title)
                .message(message)
                .actionData(actionData)
                .imageUrl(imageUrl)
                .user(user)
                .isRead(false)
                .build();
        return notificationRepository.save(notification);
    }

    @Override
    @Transactional(readOnly = true)
    public PageResponse<NotificationResponse> getMyNotifications(String userId, int page, int size, boolean unreadOnly) {
        // page 0-based (giữ nguyên hợp đồng API hiện tại); chặn size để tránh tải quá lớn
        Pageable pageable = PageRequest.of(
                Math.max(0, page), Math.max(1, Math.min(size, MY_NOTIFICATIONS_MAX_PAGE_SIZE)));
        Page<Notification> notifs = unreadOnly
                ? notificationRepository.findUnreadPersonalByUserId(userId, pageable)
                : notificationRepository.findByUserIdOrUserIsNullOrderByCreatedAtDesc(userId, pageable);

        List<String> broadcastIds = notifs.getContent().stream()
                .filter(n -> n.getUser() == null && n.getId() != null)
                .map(Notification::getId)
                .toList();
        Map<String, Boolean> broadcastReadStates = broadcastIds.isEmpty()
                ? Map.of()
                : userNotificationStateRepository.findByUserIdAndNotificationIdIn(userId, broadcastIds).stream()
                        .filter(state -> state.getNotification() != null && state.getNotification().getId() != null)
                        .collect(Collectors.toMap(
                                state -> state.getNotification().getId(),
                                state -> Boolean.TRUE.equals(state.getIsRead()),
                                (a, b) -> a || b
                        ));

        List<NotificationResponse> content = notifs.getContent().stream()
                .map(n -> {
                    long createdAtEpoch = n.getCreatedAt() != null ? n.getCreatedAt().atZone(ZoneId.systemDefault()).toInstant().toEpochMilli() : 0L;
                    boolean isRead = n.getUser() == null
                            ? broadcastReadStates.getOrDefault(n.getId(), Boolean.TRUE.equals(n.getIsRead()))
                            : Boolean.TRUE.equals(n.getIsRead());
                    return NotificationResponse.builder()
                        .id(n.getId())
                        .title(n.getTitle())
                        .message(n.getMessage())
                        .imageUrl(n.getImageUrl())
                        .isRead(isRead)
                        .createdAt(createdAtEpoch)
                        .actionData(n.getActionData())
                        .build();
                })
                .collect(Collectors.toList());

        return PageResponse.<NotificationResponse>builder()
                .currentPage(notifs.getNumber())
                .pageSize(notifs.getSize())
                .totalPages(notifs.getTotalPages())
                .totalElements(notifs.getTotalElements())
                .content(content)
                .build();
    }

    @Override
    @Transactional
    public void markAllAsRead(String userId) {
        List<Notification> unreads = notificationRepository.findByUserIdAndIsReadFalse(userId);
        if (!unreads.isEmpty()) {
            unreads.forEach(n -> n.setIsRead(true));
            notificationRepository.saveAll(unreads);
        }

        List<UserNotificationState> unreadBroadcasts = userNotificationStateRepository.findByUserIdAndIsReadFalse(userId);
        if (!unreadBroadcasts.isEmpty()) {
            unreadBroadcasts.forEach(state -> state.setIsRead(true));
            userNotificationStateRepository.saveAll(unreadBroadcasts);
        }
    }

    @Override
    @Transactional
    public void markAsRead(String userId, String notificationId) {
        Notification notification = notificationRepository.findById(notificationId)
                .orElseThrow(() -> new ResourceNotFoundException("Notification not found"));

        if (notification.getUser() == null) {
            UserNotificationState state = userNotificationStateRepository
                    .findByUserIdAndNotificationId(userId, notificationId)
                    .orElseGet(() -> {
                        User user = new User();
                        user.setId(userId);
                        return UserNotificationState.builder()
                                .user(user)
                                .notification(notification)
                                .isRead(false)
                                .build();
                    });
            if (!Boolean.TRUE.equals(state.getIsRead())) {
                state.setIsRead(true);
                userNotificationStateRepository.save(state);
            }
            return;
        }

        if (!notification.getUser().getId().equals(userId)) {
            throw new ResourceNotFoundException("Notification not found");
        }

        if (!Boolean.TRUE.equals(notification.getIsRead())) {
            notification.setIsRead(true);
            notificationRepository.save(notification);
        }
    }

    @Override
    @Transactional
    public Map<String, Object> broadcastTestNotification() {
        List<User> allUsers = userRepository.findAll();
        int count = 0;
        List<Map<String, Object>> sentDetails = new ArrayList<>();
        int viCount = 0;
        int enCount = 0;

        for (User user : allUsers) {
            if (user == null || user.getId() == null) continue;
            try {
                Locale userLocale = "en".equalsIgnoreCase(user.getLanguage()) ? Locale.ENGLISH : Locale.forLanguageTag("vi");
                if (userLocale == Locale.ENGLISH) {
                    enCount++;
                } else {
                    viCount++;
                }
                String langDisplayName = userLocale == Locale.ENGLISH ? "English (en)" : "Tiếng Việt (vi)";
                String roleName = user.getRole() != null ? user.getRole().name().toUpperCase() : "CLIENT";
                String recipientName = user.getFullName() != null && !user.getFullName().trim().isEmpty()
                        ? user.getFullName().trim()
                        : (user.getEmail() != null ? user.getEmail() : user.getId());

                String title = messageSource.getMessage("notification.test_broadcast.title", null, "Thông báo thử nghiệm", userLocale);
                String message = messageSource.getMessage("notification.test_broadcast.message",
                        new Object[]{ roleName, recipientName, langDisplayName },
                        String.format("[%s] Chào %s! Đây là thông báo thử nghiệm ngôn ngữ (%s) gửi từ hệ thống SmartSpace.", roleName, recipientName, langDisplayName),
                        userLocale);

                Map<String, Object> actionPayload = new LinkedHashMap<>();
                actionPayload.put("language", userLocale.getLanguage());
                actionPayload.put("userId", user.getId());
                actionPayload.put("role", roleName);
                Map<String, Object> actionRoot = new LinkedHashMap<>();
                actionRoot.put("type", "TEST_BROADCAST");
                actionRoot.put("payload", actionPayload);
                String actionData = ACTION_DATA_MAPPER.writeValueAsString(actionRoot);

                // 1. Lưu DB Notification
                createNotification(user.getId(), title, message, actionData, null);

                // 2. Bắn WebSocket qua /queue/notifications
                NotificationEvent event = new NotificationEvent(title, message, actionData, null, Map.of(
                        "type", "TEST_BROADCAST",
                        "language", userLocale.getLanguage(),
                        "shouldRefresh", true
                ));
                messagingTemplate.convertAndSendToUser(user.getId(), "/queue/notifications", event);

                // 3. Bắn Firebase Cloud Messaging (FCM)
                NotificationRequest fcmRequest = new NotificationRequest(
                        title,
                        message,
                        Map.of(
                                "type", "TEST_BROADCAST",
                                "language", userLocale.getLanguage(),
                                "role", roleName
                        )
                );
                fcmService.sendToUser(user.getId(), fcmRequest);

                count++;
                sentDetails.add(Map.of(
                        "userId", user.getId(),
                        "email", user.getEmail() != null ? user.getEmail() : "",
                        "role", roleName,
                        "language", userLocale.getLanguage(),
                        "title", title,
                        "message", message
                ));
            } catch (Exception ex) {
                log.warn("[Test Notification] Failed to send to user {}: {}", user.getId(), ex.getMessage());
            }
        }

        return Map.of(
                "totalUsers", allUsers.size(),
                "totalSent", count,
                "viCount", viCount,
                "enCount", enCount,
                "details", sentDetails
        );
    }
}
