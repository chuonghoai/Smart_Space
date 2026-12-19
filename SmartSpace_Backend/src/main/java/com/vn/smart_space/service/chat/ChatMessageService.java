package com.vn.smart_space.service.chat;

import java.time.Duration;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Objects;
import java.util.concurrent.CompletableFuture;

import org.springframework.context.MessageSource;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.domain.Pageable;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.vn.smart_space.consts.EMessageType;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.dto.PageResponse;
import com.vn.smart_space.dto.request.chat.ChatMessageRequest;
import com.vn.smart_space.dto.request.notification.NotificationRequest;
import com.vn.smart_space.dto.response.chat.ChatMessageResponse;
import com.vn.smart_space.dto.response.chat.ChatReadReceiptResponse;
import com.vn.smart_space.dto.response.chat.MessageMediaResponse;
import com.vn.smart_space.dto.response.conversation.ConversationDetailResponse;
import com.vn.smart_space.dto.response.conversation.LinkedReportResponse;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.mapper.ConversationMapper;
import com.vn.smart_space.model.ChatMessage;
import com.vn.smart_space.model.Conversation;
import com.vn.smart_space.model.ConversationParticipant;
import com.vn.smart_space.model.MessageMedia;
import com.vn.smart_space.model.Report;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.ChatMessageRepository;
import com.vn.smart_space.repository.ConversationParticipantRepository;
import com.vn.smart_space.repository.ConversationRepository;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.service.communication.ICommunicationPermissionService;
import com.vn.smart_space.service.conversation.IConversationService;
import com.vn.smart_space.service.notification.IFCMService;

import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;

@Service
@RequiredArgsConstructor
@Slf4j(topic = "CHAT-MESSAGE-SERVICE")
public class ChatMessageService implements IChatMessageService {

    private final UserRepository userRepository;
    private final ConversationRepository conversationRepository;
    private final ConversationParticipantRepository conversationParticipantRepository;
    private final ChatMessageRepository chatMessageRepository;
    private final SimpMessagingTemplate messagingTemplate;
    private final ChatPresenceService chatPresenceService;
    private final IFCMService fcmService;
    private final MessageSource messageSource;
    private final IConversationService conversationService;
    private final ICommunicationPermissionService communicationPermissionService;
    private final StringRedisTemplate redisTemplate;
    private final ObjectMapper objectMapper;

    private static final String IDEMPOTENCY_PREFIX = "chat:idemp:";
    private static final Duration IDEMPOTENCY_TTL = Duration.ofMinutes(5);

    @Transactional(rollbackFor = Exception.class)
    @Override
    public ChatMessageResponse sendMessage(String senderId, ChatMessageRequest request) {
        // 1. Validate Exists User
        User sender = userRepository.findById(senderId)
                .orElseThrow(() -> new BadRequestException("user.not_found"));

        // 2. Validate Conversation exists and Sender is member
        Conversation conversation = conversationRepository.findByIdAndMember(request.conversationId(), senderId)
                .orElseThrow(() -> new BadRequestException("conversation.not_found"));

        // 3. Unified Permission check (Client<->Staff, Admin<->Client rehandling+processing, etc.)
        communicationPermissionService.assertCanSendMessage(sender, conversation);

        // 4. Scoped Idempotency Check (after verifying user, membership, and permission)
        String idempotencyKey = null;
        if (request.tempId() != null && !request.tempId().isBlank()) {
            idempotencyKey = buildIdempotencyKey(sender.getId(), conversation.getId(), request.tempId().trim());
            ChatMessageResponse cached = getCachedIdempotentResponse(idempotencyKey);
            if (cached != null) {
                log.info("Idempotent hit for key {}. Returning cached response without duplicate creation.", idempotencyKey);
                return cached;
            }
        }

        // 4. Validate & resolve attached report(s) strictly
        List<String> requestedReportIds = new ArrayList<>();
        if (request.reportId() != null && !request.reportId().isBlank()) {
            requestedReportIds.add(request.reportId().trim());
        }
        if (request.reportIds() != null && !request.reportIds().isEmpty()) {
            for (String rid : request.reportIds()) {
                if (rid != null && !rid.isBlank()) {
                    requestedReportIds.add(rid.trim());
                }
            }
        }

        List<Report> attachedReports = communicationPermissionService.validateAndResolveAttachableReports(
                sender, conversation, requestedReportIds);
        Report primaryAttachedReport = attachedReports.isEmpty() ? null : attachedReports.get(0);

        EMessageType effectiveMessageType = request.messageType();
        if (!attachedReports.isEmpty() && effectiveMessageType == EMessageType.text) {
            effectiveMessageType = EMessageType.report;
        }

        String effectiveContent = request.content();
        if (effectiveContent == null || effectiveContent.isBlank()) {
            if (effectiveMessageType == EMessageType.report) {
                if (attachedReports.size() > 1) {
                    effectiveContent = "[" + attachedReports.size() + " phản ánh đính kèm]";
                } else {
                    effectiveContent = primaryAttachedReport != null
                            ? "[Phản ánh: " + primaryAttachedReport.getTitle() + "]"
                            : "[Phản ánh]";
                }
            } else if (effectiveMessageType == EMessageType.audio) {
                effectiveContent = "[Tin nhắn thoại]";
            } else if (effectiveMessageType == EMessageType.image) {
                effectiveContent = "[Hình ảnh]";
            } else if (effectiveMessageType == EMessageType.video) {
                effectiveContent = "[Video]";
            } else {
                effectiveContent = "";
            }
        }

        // 5. Create chat message
        ChatMessage message = ChatMessage.builder()
                .conversation(conversation)
                .sender(sender)
                .content(effectiveContent)
                .messageType(effectiveMessageType)
                .report(primaryAttachedReport)
                .attachedReports(new ArrayList<>(attachedReports))
                .sentAt(LocalDateTime.now())
                .mediaFiles(new ArrayList<>())
                .build();

        // 6. Attach Media if provided
        if (request.messageMedia() != null && !request.messageMedia().isEmpty()) {
            for (var reqMedia : request.messageMedia()) {
                MessageMedia media = MessageMedia.builder()
                        .fileName(reqMedia.fileName())
                        .fileType(reqMedia.fileType())
                        .thumbnailUrl(reqMedia.thumbnailUrl())
                        .uploadedAt(LocalDateTime.now())
                        .build();
                message.addMedia(media);
            }
        }

        chatMessageRepository.save(message);

        // 6. Update lastMessage of conversation
        conversation.setLastMessageId(message.getId());
        conversation.setLastMessageType(message.getMessageType());
        String snippet = message.getContent();
        if (message.getMessageType() == EMessageType.audio) {
            snippet = "[tin nhắn thoại]";
        } else if (message.getMessageType() == EMessageType.image) {
            snippet = "[hình ảnh]";
        } else if (message.getMessageType() == EMessageType.video) {
            snippet = "[video]";
        } else if (message.getMessageType() == EMessageType.report) {
            snippet = "[phản ánh đính kèm]";
        }
        conversation.setLastMessageContent(Conversation.truncateLastMessagePreview(snippet));
        conversation.setLastMessageTime(message.getSentAt());
        conversationRepository.save(conversation);

        // 7. Map entity to response DTO
        ChatMessageResponse response = toChatMessageResponse(message, request.tempId(), false);

        // 8. Realtime WebSocket Broadcast to Conversation Topic
        try {
            messagingTemplate.convertAndSend("/topic/conversation." + conversation.getId(), response);
        } catch (Exception e) {
            log.warn("Failed to broadcast message to /topic/conversation.{}: {}", conversation.getId(), e.getMessage());
        }

        // 9. Update unreadCount, broadcast personal list update & handle FCM for recipients
        for (ConversationParticipant participant : conversation.getParticipants()) {
            User recipient = participant.getUser();
            boolean isRecipient = !recipient.getId().equals(senderId);

            if (isRecipient) {
                boolean isViewingConv = chatPresenceService.isUserViewingConversation(recipient.getId(), conversation.getId());
                boolean isViewingList = chatPresenceService.isUserViewingConversation(recipient.getId(), "list");

                if (!isViewingConv) {
                    // Increment unread count atomically
                    conversationParticipantRepository.incrementUnreadCount(participant.getId());
                    participant.setUnreadCount((participant.getUnreadCount() != null ? participant.getUnreadCount() : 0) + 1);

                    // Send FCM notification only if not viewing the conversation AND not in the conversation list
                    if (!isViewingList) {
                        sendFcmNotification(recipient, sender, conversation, message);
                    }
                } else {
                    // Recipient is actively viewing the conversation right now!
                    participant.setLastReadAt(message.getSentAt());
                    participant.setUnreadCount(0);
                    conversationParticipantRepository.save(participant);

                    // Broadcast READ_RECEIPT immediately to conversation topic so sender sees 2 ticks in realtime
                    try {
                        ChatReadReceiptResponse readReceipt = ChatReadReceiptResponse.of(
                                conversation.getId(),
                                recipient.getId(),
                                message.getSentAt().toString()
                        );
                        messagingTemplate.convertAndSend("/topic/conversation." + conversation.getId(), readReceipt);
                    } catch (Exception ignored) {
                    }
                }
            }

            // Broadcast updated conversation item to recipient's conversation list queue
            try {
                ConversationDetailResponse convResponse;
                User convPartner = conversation.getParticipants().stream()
                        .map(ConversationParticipant::getUser)
                        .filter(u -> !u.getId().equals(recipient.getId()))
                        .findFirst()
                        .orElse(null);
                if (recipient.getRole() == ERole.client && convPartner != null && convPartner.getRole() == ERole.staff) {
                    convResponse = conversationService.getMergedClientConversation(recipient.getId(), convPartner, conversation);
                } else {
                    convResponse = ConversationMapper.toConversationDetailResponse(recipient.getId(), conversation);
                    var eligibility = communicationPermissionService.evaluateConversationEligibility(recipient.getId(), conversation);
                    convResponse.setCanSendMessage(eligibility.canMessage());
                    convResponse.setCanVoiceCall(eligibility.canVoiceCall());
                }

                // Compute recipient's total unread count and attach to response & dedicated queue
                Long totalUnread = conversationParticipantRepository.countTotalUnreadByUserId(recipient.getId());
                if (totalUnread != null) {
                    convResponse.setTotalUnreadCount(totalUnread.intValue());
                    messagingTemplate.convertAndSendToUser(recipient.getId(), "/queue/chat.unread",
                            Map.of("totalUnreadCount", totalUnread.intValue()));
                }

                messagingTemplate.convertAndSendToUser(recipient.getId(), "/queue/conversations", convResponse);
            } catch (Exception e) {
                log.warn("Failed to broadcast conversation update to user {}: {}", recipient.getId(), e.getMessage());
            }
        }

        // Cache response for idempotency check scoped by (senderId, conversationId, tempId) in Redis (TTL: 5 minutes)
        if (idempotencyKey != null) {
            cacheIdempotentResponse(idempotencyKey, response);
        }

        return response;
    }

    static String buildIdempotencyKey(String senderId, String conversationId, String tempId) {
        return IDEMPOTENCY_PREFIX + senderId + ":" + conversationId + ":" + tempId;
    }

    private ChatMessageResponse getCachedIdempotentResponse(String key) {
        try {
            String cachedJson = redisTemplate.opsForValue().get(key);
            if (cachedJson == null || cachedJson.isBlank()) {
                return null;
            }
            return objectMapper.readValue(cachedJson, ChatMessageResponse.class);
        } catch (Exception e) {
            log.warn("Failed to read chat idempotency cache for key {}: {}", key, e.getMessage());
            return null;
        }
    }

    private void cacheIdempotentResponse(String key, ChatMessageResponse response) {
        try {
            String json = objectMapper.writeValueAsString(response);
            redisTemplate.opsForValue().set(key, json, IDEMPOTENCY_TTL);
        } catch (Exception e) {
            log.warn("Failed to write chat idempotency cache for key {}: {}", key, e.getMessage());
        }
    }

    @Override
    @Transactional(readOnly = true)
    public PageResponse<ChatMessageResponse> getMessagesByConversation(String userId, String conversationId, int page, int size) {
        // Validate user is a member of the conversation
        Conversation conversation = conversationRepository.findByIdAndMember(conversationId, userId)
                .orElseThrow(() -> new BadRequestException("conversation.not_found"));

        Pageable pageable = PageRequest.of(Math.max(0, page - 1), size);
        Page<ChatMessage> messagePage = chatMessageRepository.findByConversationIdOrderBySentAtDesc(conversationId, pageable);

        // Find partner's lastReadAt and current user's lastReadAt
        LocalDateTime partnerLastReadAt = conversation.getParticipants().stream()
                .filter(p -> p.getUser() != null && !p.getUser().getId().equals(userId))
                .map(ConversationParticipant::getLastReadAt)
                .filter(Objects::nonNull)
                .max(Comparator.naturalOrder())
                .orElse(null);

        LocalDateTime currentUserLastReadAt = conversation.getParticipants().stream()
                .filter(p -> p.getUser() != null && p.getUser().getId().equals(userId))
                .map(ConversationParticipant::getLastReadAt)
                .filter(Objects::nonNull)
                .findFirst()
                .orElse(null);

        List<ChatMessageResponse> responses = messagePage.getContent().stream()
                .map(m -> {
                    boolean isMyMessage = m.getSender() != null && m.getSender().getId().equals(userId);
                    boolean isRead;
                    if (isMyMessage) {
                        isRead = partnerLastReadAt != null && !m.getSentAt().isAfter(partnerLastReadAt);
                    } else {
                        isRead = currentUserLastReadAt != null && !m.getSentAt().isAfter(currentUserLastReadAt);
                    }
                    return toChatMessageResponse(m, null, isRead);
                })
                .toList();

        return PageResponse.<ChatMessageResponse>builder()
                .currentPage(page)
                .pageSize(pageable.getPageSize())
                .totalPages(messagePage.getTotalPages())
                .totalElements(messagePage.getTotalElements())
                .content(responses)
                .build();
    }

    private ChatMessageResponse toChatMessageResponse(ChatMessage message, String tempId, Boolean isRead) {
        List<LinkedReportResponse> reportResponses = null;
        if (message.getAttachedReports() != null && !message.getAttachedReports().isEmpty()) {
            reportResponses = message.getAttachedReports().stream()
                    .map(ConversationMapper::toLinkedReportResponse)
                    .filter(Objects::nonNull)
                    .toList();
        } else if (message.getReport() != null) {
            LinkedReportResponse single = ConversationMapper.toLinkedReportResponse(message.getReport());
            if (single != null) {
                reportResponses = List.of(single);
            }
        }
        LinkedReportResponse primaryReport = (reportResponses != null && !reportResponses.isEmpty())
                ? reportResponses.get(0)
                : ConversationMapper.toLinkedReportResponse(message.getReport());

        return ChatMessageResponse.builder()
                .id(message.getId())
                .tempId(tempId)
                .conversationId(message.getConversation().getId())
                .conversationAvatar(message.getConversation().getConversationAvatar())
                .senderId(message.getSender() != null ? message.getSender().getId() : null)
                .senderName(message.getSender() != null ? message.getSender().getFullName() : null)
                .content(message.getContent())
                .messageType(message.getMessageType())
                .messageMedia(message.getMediaFiles() != null
                        ? message.getMediaFiles().stream()
                                .map(media -> MessageMediaResponse.builder()
                                        .fileName(media.getFileName())
                                        .fileType(media.getFileType())
                                        .thumbnailUrl(media.getThumbnailUrl())
                                        .uploadedAt(media.getUploadedAt())
                                        .build())
                                .toList()
                        : List.of())
                .report(primaryReport)
                .reports(reportResponses)
                .createdAt(message.getSentAt())
                .isRead(isRead != null ? isRead : false)
                .build();
    }

    private void sendFcmNotification(User recipient, User sender, Conversation conversation, ChatMessage message) {
        try {
            String recipientLang = recipient.getLanguage() != null ? recipient.getLanguage() : "vi";
            Locale recipientLocale = Locale.forLanguageTag(recipientLang);

            // Determine sender display name for recipient
            String senderDisplayName = sender.getFullName();
            Report report = conversation.getReport();
            boolean isAnon = Boolean.TRUE.equals(conversation.getIsAnonymous())
                    || (report != null && Boolean.TRUE.equals(report.getIsAnonymous()));
            if (isAnon && sender.getRole() == ERole.client) {
                senderDisplayName = messageSource.getMessage("chat.anonymous_user", null, "Người dùng ẩn danh", recipientLocale);
            } else if (senderDisplayName == null || senderDisplayName.isBlank()) {
                senderDisplayName = messageSource.getMessage("chat.anonymous_user", null, "SmartSpace", recipientLocale);
            }

            String body;
            if (message.getMessageType() == EMessageType.audio) {
                body = messageSource.getMessage("chat.audio_message", null, "[Tin nhắn thoại]", recipientLocale);
            } else if (message.getMessageType() == EMessageType.image) {
                body = messageSource.getMessage("chat.image_message", null, "[Hình ảnh]", recipientLocale);
            } else if (message.getMessageType() == EMessageType.video) {
                body = messageSource.getMessage("chat.video_message", null, "[Video]", recipientLocale);
            } else if (message.getMessageType() == EMessageType.report) {
                String reportTitle = message.getReport() != null ? message.getReport().getTitle() : message.getContent();
                body = messageSource.getMessage("chat.report_message", null, "[Phản ánh]", recipientLocale) + ": " + reportTitle;
            } else {
                body = message.getContent() != null ? message.getContent() : "";
            }

            if (body.length() > 120) {
                body = body.substring(0, 117) + "...";
            }

            Map<String, String> data = Map.of(
                    "type", "CHAT_DETAIL",
                    "payload", "{\"conversationId\":\"" + conversation.getId() + "\"}"
            );

            NotificationRequest fcmRequest = new NotificationRequest(senderDisplayName, body, data);
            final String recipientId = recipient.getId();
            CompletableFuture.runAsync(() -> {
                try {
                    fcmService.sendToUser(recipientId, fcmRequest);
                } catch (Exception ex) {
                    log.warn("Failed to send chat FCM to user {}: {}", recipientId, ex.getMessage());
                }
            });
        } catch (Exception e) {
            log.error("Failed to send chat FCM to user {}: {}", recipient.getId(), e.getMessage());
        }
    }
}
