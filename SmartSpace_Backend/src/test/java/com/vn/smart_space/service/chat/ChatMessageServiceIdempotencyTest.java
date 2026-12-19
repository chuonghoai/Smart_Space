package com.vn.smart_space.service.chat;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.*;

import java.time.Duration;
import java.time.LocalDateTime;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.MessageSource;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.data.redis.core.ValueOperations;
import org.springframework.messaging.simp.SimpMessagingTemplate;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.vn.smart_space.consts.EConversationType;
import com.vn.smart_space.consts.EMessageType;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.consts.EUserStatus;
import com.vn.smart_space.dto.request.chat.ChatMessageRequest;
import com.vn.smart_space.dto.response.chat.ChatMessageResponse;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.model.ChatMessage;
import com.vn.smart_space.model.Conversation;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.ChatMessageRepository;
import com.vn.smart_space.repository.ConversationParticipantRepository;
import com.vn.smart_space.repository.ConversationRepository;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.service.communication.ICommunicationPermissionService;
import com.vn.smart_space.service.conversation.IConversationService;
import com.vn.smart_space.service.notification.IFCMService;

@ExtendWith(MockitoExtension.class)
class ChatMessageServiceIdempotencyTest {

    @Mock
    private UserRepository userRepository;
    @Mock
    private ConversationRepository conversationRepository;
    @Mock
    private ConversationParticipantRepository conversationParticipantRepository;
    @Mock
    private ChatMessageRepository chatMessageRepository;
    @Mock
    private SimpMessagingTemplate messagingTemplate;
    @Mock
    private ChatPresenceService chatPresenceService;
    @Mock
    private IFCMService fcmService;
    @Mock
    private MessageSource messageSource;
    @Mock
    private IConversationService conversationService;
    @Mock
    private ICommunicationPermissionService communicationPermissionService;
    @Mock
    private StringRedisTemplate redisTemplate;
    @Mock
    private ValueOperations<String, String> valueOperations;

    private ObjectMapper objectMapper;
    private ChatMessageService chatMessageService;

    @BeforeEach
    void setUp() {
        objectMapper = new ObjectMapper().findAndRegisterModules();
        chatMessageService = new ChatMessageService(
                userRepository,
                conversationRepository,
                conversationParticipantRepository,
                chatMessageRepository,
                messagingTemplate,
                chatPresenceService,
                fcmService,
                messageSource,
                conversationService,
                communicationPermissionService,
                redisTemplate,
                objectMapper
        );
    }

    private User makeUser(String id, ERole role) {
        User user = User.builder()
                .email(id + "@test.local")
                .fullName("User " + id)
                .role(role)
                .status(EUserStatus.active)
                .build();
        user.setId(id);
        return user;
    }

    private Conversation makeConversation(String id) {
        return Conversation.builder()
                .id(id)
                .conversationType(EConversationType.PRIVATE)
                .participants(new ArrayList<>())
                .build();
    }

    // Test Case ID: SMP-652
    // Description: Cùng người gửi, hội thoại và tempId trả về phản hồi đã cache mà không lưu tin mới (I-SMP-002).
    @Test
    void sameSenderConversationAndTempIdReturnsCachedResponseWithoutSaving() throws Exception {
        User senderA = makeUser("sender-a", ERole.client);
        Conversation conv1 = makeConversation("conv-1");
        ChatMessageResponse cachedResponse = ChatMessageResponse.builder()
                .id("msg-cached")
                .tempId("temp-1")
                .conversationId("conv-1")
                .senderId("sender-a")
                .senderName("User sender-a")
                .content("Secret from A")
                .messageType(EMessageType.text)
                .createdAt(LocalDateTime.of(2026, 12, 18, 10, 0))
                .isRead(false)
                .build();
        String expectedKey = "chat:idemp:sender-a:conv-1:temp-1";

        when(userRepository.findById("sender-a")).thenReturn(Optional.of(senderA));
        when(conversationRepository.findByIdAndMember("conv-1", "sender-a")).thenReturn(Optional.of(conv1));
        when(redisTemplate.opsForValue()).thenReturn(valueOperations);
        when(valueOperations.get(expectedKey)).thenReturn(objectMapper.writeValueAsString(cachedResponse));

        ChatMessageResponse result = chatMessageService.sendMessage(
                "sender-a",
                new ChatMessageRequest("temp-1", "conv-1", "Secret from A", EMessageType.text, null, null)
        );

        assertEquals("msg-cached", result.getId());
        assertEquals("Secret from A", result.getContent());
        verify(communicationPermissionService).assertCanSendMessage(senderA, conv1);
        verify(chatMessageRepository, never()).save(any());
        verify(valueOperations, never()).set(any(), any(), any(Duration.class));
    }

    // Test Case ID: SMP-653
    // Description: Người gửi khác dùng cùng tempId không trúng cache của người gửi A (I-SMP-002).
    @Test
    void differentSenderWithSameTempIdDoesNotHitSenderACache() throws Exception {
        User senderB = makeUser("sender-b", ERole.staff);
        Conversation conv1 = makeConversation("conv-1");
        String expectedKeyB = "chat:idemp:sender-b:conv-1:temp-shared";

        when(userRepository.findById("sender-b")).thenReturn(Optional.of(senderB));
        when(conversationRepository.findByIdAndMember("conv-1", "sender-b")).thenReturn(Optional.of(conv1));
        when(communicationPermissionService.validateAndResolveAttachableReports(eq(senderB), eq(conv1), anyList()))
                .thenReturn(List.of());
        when(chatMessageRepository.save(any(ChatMessage.class))).thenAnswer(inv -> {
            ChatMessage msg = inv.getArgument(0);
            msg.setId("msg-b");
            return msg;
        });
        when(redisTemplate.opsForValue()).thenReturn(valueOperations);
        when(valueOperations.get(expectedKeyB)).thenReturn(null);

        ChatMessageResponse result = chatMessageService.sendMessage(
                "sender-b",
                new ChatMessageRequest("temp-shared", "conv-1", "Hello from B", EMessageType.text, null, null)
        );

        assertEquals("msg-b", result.getId());
        assertEquals("sender-b", result.getSenderId());
        verify(valueOperations).get(expectedKeyB);
        verify(valueOperations, never()).get("chat:idemp:sender-a:conv-1:temp-shared");
        verify(chatMessageRepository).save(any(ChatMessage.class));
        verify(valueOperations).set(eq(expectedKeyB), any(String.class), eq(Duration.ofMinutes(5)));
    }

    // Test Case ID: SMP-654
    // Description: Cùng người gửi, khác hội thoại, cùng tempId dùng khóa cache riêng (I-SMP-002).
    @Test
    void sameSenderDifferentConversationWithSameTempIdUsesDistinctKey() {
        User senderA = makeUser("sender-a", ERole.client);
        Conversation conv2 = makeConversation("conv-2");
        String expectedKeyConv2 = "chat:idemp:sender-a:conv-2:temp-1";

        when(userRepository.findById("sender-a")).thenReturn(Optional.of(senderA));
        when(conversationRepository.findByIdAndMember("conv-2", "sender-a")).thenReturn(Optional.of(conv2));
        when(communicationPermissionService.validateAndResolveAttachableReports(eq(senderA), eq(conv2), anyList()))
                .thenReturn(List.of());
        when(chatMessageRepository.save(any(ChatMessage.class))).thenAnswer(inv -> {
            ChatMessage msg = inv.getArgument(0);
            msg.setId("msg-conv2");
            return msg;
        });
        when(redisTemplate.opsForValue()).thenReturn(valueOperations);
        when(valueOperations.get(expectedKeyConv2)).thenReturn(null);

        ChatMessageResponse result = chatMessageService.sendMessage(
                "sender-a",
                new ChatMessageRequest("temp-1", "conv-2", "Msg in conv2", EMessageType.text, null, null)
        );

        assertEquals("conv-2", result.getConversationId());
        verify(valueOperations).get(expectedKeyConv2);
        verify(valueOperations, never()).get("chat:idemp:sender-a:conv-1:temp-1");
        verify(valueOperations).set(eq(expectedKeyConv2), any(String.class), eq(Duration.ofMinutes(5)));
    }

    // Test Case ID: SMP-655
    // Description: Người không phải thành viên bị chặn trước khi truy cập Redis (I-SMP-002).
    @Test
    void nonMemberIsRejectedBeforeTouchingRedisEvenWithMatchingTempId() {
        User intruder = makeUser("intruder", ERole.client);
        when(userRepository.findById("intruder")).thenReturn(Optional.of(intruder));
        when(conversationRepository.findByIdAndMember("conv-private", "intruder")).thenReturn(Optional.empty());

        BadRequestException ex = assertThrows(BadRequestException.class, () -> chatMessageService.sendMessage(
                "intruder",
                new ChatMessageRequest("temp-1", "conv-private", "Probe", EMessageType.text, null, null)
        ));

        assertEquals("conversation.not_found", ex.getMessage());
        verifyNoInteractions(redisTemplate, chatMessageRepository);
    }

    // Test Case ID: SMP-656
    // Description: Người gửi không có quyền nhắn tin bị chặn trước khi truy cập Redis (I-SMP-002).
    @Test
    void senderWithoutPermissionIsRejectedBeforeTouchingRedis() {
        User sender = makeUser("sender-denied", ERole.client);
        Conversation conv = makeConversation("conv-1");
        when(userRepository.findById("sender-denied")).thenReturn(Optional.of(sender));
        when(conversationRepository.findByIdAndMember("conv-1", "sender-denied")).thenReturn(Optional.of(conv));
        doThrow(new BadRequestException("chat.permission_denied"))
                .when(communicationPermissionService).assertCanSendMessage(sender, conv);

        BadRequestException ex = assertThrows(BadRequestException.class, () -> chatMessageService.sendMessage(
                "sender-denied",
                new ChatMessageRequest("temp-1", "conv-1", "Denied", EMessageType.text, null, null)
        ));

        assertEquals("chat.permission_denied", ex.getMessage());
        verifyNoInteractions(redisTemplate, chatMessageRepository);
    }

    // Test Case ID: SMP-657
    // Description: Gửi thành công lưu JSON phản hồi vào Redis với TTL 5 phút (I-SMP-002).
    @Test
    void successfulSendStoresJsonInRedisWithFiveMinuteTtl() throws Exception {
        User sender = makeUser("sender-a", ERole.client);
        Conversation conv = makeConversation("conv-1");
        String expectedKey = "chat:idemp:sender-a:conv-1:temp-save";

        when(userRepository.findById("sender-a")).thenReturn(Optional.of(sender));
        when(conversationRepository.findByIdAndMember("conv-1", "sender-a")).thenReturn(Optional.of(conv));
        when(communicationPermissionService.validateAndResolveAttachableReports(eq(sender), eq(conv), anyList()))
                .thenReturn(List.of());
        when(chatMessageRepository.save(any(ChatMessage.class))).thenAnswer(inv -> {
            ChatMessage msg = inv.getArgument(0);
            msg.setId("msg-saved");
            return msg;
        });
        when(redisTemplate.opsForValue()).thenReturn(valueOperations);
        when(valueOperations.get(expectedKey)).thenReturn(null);

        chatMessageService.sendMessage(
                "sender-a",
                new ChatMessageRequest("temp-save", "conv-1", "Persist me", EMessageType.text, null, null)
        );

        var jsonCaptor = org.mockito.ArgumentCaptor.forClass(String.class);
        verify(valueOperations).set(eq(expectedKey), jsonCaptor.capture(), eq(Duration.ofMinutes(5)));
        ChatMessageResponse stored = objectMapper.readValue(jsonCaptor.getValue(), ChatMessageResponse.class);
        assertEquals("msg-saved", stored.getId());
        assertEquals("Persist me", stored.getContent());
    }
}
