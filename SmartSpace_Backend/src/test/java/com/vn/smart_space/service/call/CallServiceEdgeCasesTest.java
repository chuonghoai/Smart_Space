package com.vn.smart_space.service.call;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.argThat;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.time.LocalDateTime;
import java.util.List;
import java.util.Map;
import java.util.Optional;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.MessageSource;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.test.util.ReflectionTestUtils;

import com.vn.smart_space.configuration.websocket.WebSocketSessionRegistry;
import com.vn.smart_space.consts.ECallStatus;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.consts.EUserStatus;
import com.vn.smart_space.dto.request.call.CallSignalRequest;
import com.vn.smart_space.dto.request.call.InitiateCallRequest;
import com.vn.smart_space.dto.response.call.CallSessionResponse;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.model.CallSession;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.CallSessionRepository;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.service.communication.CommunicationEligibility;
import com.vn.smart_space.service.communication.ICommunicationPermissionService;

@ExtendWith(MockitoExtension.class)
class CallServiceEdgeCasesTest {

    @Mock
    private CallSessionRepository callSessionRepository;
    @Mock
    private UserRepository userRepository;
    @Mock
    private ICommunicationPermissionService communicationPermissionService;
    @Mock
    private TurnCredentialService turnCredentialService;
    @Mock
    private SimpMessagingTemplate messagingTemplate;
    @Mock
    private WebSocketSessionRegistry wsSessionRegistry;
    @Mock
    private MessageSource messageSource;

    @InjectMocks
    private CallService callService;

    private User caller;
    private User receiver;
    private User outsider;

    @BeforeEach
    void setUp() {
        ReflectionTestUtils.setField(callService, "connectingTimeoutSeconds", 10);
        ReflectionTestUtils.setField(callService, "ringTimeoutSeconds", 45);
        ReflectionTestUtils.setField(callService, "signalingTimeoutSeconds", 25);
        ReflectionTestUtils.setField(callService, "maxDurationSeconds", 3600);

        caller = User.builder().fullName("Staff A").email("a@test.local").role(ERole.staff).status(EUserStatus.active).build();
        caller.setId("u-caller");

        receiver = User.builder().fullName("Admin B").email("b@test.local").role(ERole.admin).status(EUserStatus.active).build();
        receiver.setId("u-receiver");

        outsider = User.builder().fullName("Client C").email("c@test.local").role(ERole.client).status(EUserStatus.active).build();
        outsider.setId("u-outsider");
    }

    // Test Case ID: SMP-389
    // Description: Từ chối initiateCall khi người gọi đang có phiên gọi hoạt động (call.caller.busy) và không lưu CallSession mới.
    @Test
    @DisplayName("initiateCall khi người gọi đang bận -> ném call.caller.busy")
    void initiateCall_callerBusy_throwsWithoutSaving() {
        when(userRepository.findByIdForUpdate("u-caller")).thenReturn(Optional.of(caller));
        when(userRepository.findByIdForUpdate("u-receiver")).thenReturn(Optional.of(receiver));
        when(communicationPermissionService.evaluatePairEligibility(eq(caller), eq(receiver), isNull(), any()))
                .thenReturn(CommunicationEligibility.allowed(false, 0));
        when(wsSessionRegistry.hasValidCallConnection("u-caller")).thenReturn(true);
        when(wsSessionRegistry.hasValidCallConnection("u-receiver")).thenReturn(true);
        when(callSessionRepository.findActiveCallsByUserId("u-caller"))
                .thenReturn(List.of(CallSession.builder().id("call-active").build()));

        BadRequestException ex = assertThrows(BadRequestException.class, () ->
                callService.initiateCall("u-caller", "dev-1", new InitiateCallRequest("u-receiver", null, null)));

        assertEquals("call.caller.busy", ex.getMessage());
        verify(callSessionRepository, never()).save(any());
    }

    // Test Case ID: SMP-390
    // Description: Từ chối initiateCall khi người nhận đang bận cuộc gọi khác (call.receiver.busy) và không lưu CallSession mới.
    @Test
    @DisplayName("initiateCall khi người nhận đang bận -> ném call.receiver.busy")
    void initiateCall_receiverBusy_throwsWithoutSaving() {
        when(userRepository.findByIdForUpdate("u-caller")).thenReturn(Optional.of(caller));
        when(userRepository.findByIdForUpdate("u-receiver")).thenReturn(Optional.of(receiver));
        when(communicationPermissionService.evaluatePairEligibility(eq(caller), eq(receiver), isNull(), any()))
                .thenReturn(CommunicationEligibility.allowed(false, 0));
        when(wsSessionRegistry.hasValidCallConnection("u-caller")).thenReturn(true);
        when(wsSessionRegistry.hasValidCallConnection("u-receiver")).thenReturn(true);
        when(callSessionRepository.findActiveCallsByUserId("u-caller")).thenReturn(List.of());
        when(callSessionRepository.findActiveCallsByUserId("u-receiver"))
                .thenReturn(List.of(CallSession.builder().id("call-active-rx").build()));

        BadRequestException ex = assertThrows(BadRequestException.class, () ->
                callService.initiateCall("u-caller", "dev-1", new InitiateCallRequest("u-receiver", null, null)));

        assertEquals("call.receiver.busy", ex.getMessage());
        verify(callSessionRepository, never()).save(any());
    }

    // Test Case ID: SMP-391
    // Description: Từ chối rejectCall khi người gọi (caller) tự gọi endpoint từ chối cuộc gọi (call.permission.not_receiver).
    @Test
    @DisplayName("rejectCall bởi người gọi -> ném call.permission.not_receiver")
    void rejectCall_byCaller_throwsNotReceiver() {
        CallSession session = CallSession.builder()
                .id("call-1")
                .caller(caller)
                .receiver(receiver)
                .status(ECallStatus.RINGING)
                .build();
        when(callSessionRepository.findByIdForUpdate("call-1")).thenReturn(Optional.of(session));

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> callService.rejectCall("u-caller", "call-1", "BUSY"));

        assertEquals("call.permission.not_receiver", ex.getMessage());
        verify(callSessionRepository, never()).save(any());
    }

    // Test Case ID: SMP-392
    // Description: Từ chối cancelCall khi người nhận (receiver) gọi thao tác hủy của người gọi (call.permission.not_caller).
    @Test
    @DisplayName("cancelCall bởi người nhận -> ném call.permission.not_caller")
    void cancelCall_byReceiver_throwsNotCaller() {
        CallSession session = CallSession.builder()
                .id("call-1")
                .caller(caller)
                .receiver(receiver)
                .status(ECallStatus.RINGING)
                .build();
        when(callSessionRepository.findByIdForUpdate("call-1")).thenReturn(Optional.of(session));

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> callService.cancelCall("u-receiver", "call-1"));

        assertEquals("call.permission.not_caller", ex.getMessage());
        verify(callSessionRepository, never()).save(any());
    }

    // Test Case ID: SMP-393
    // Description: Chuyển tiếp tín hiệu WebRTC OFFER hợp lệ từ caller sang receiver qua kênh STOMP /queue/call với đầy đủ SDP.
    @Test
    @DisplayName("relaySignal hợp lệ ở trạng thái ACCEPTED -> đẩy CALL_SIGNAL tới peer")
    void relaySignal_validParticipantAndState_forwardsSignalToPeer() {
        CallSession session = CallSession.builder()
                .id("call-1")
                .caller(caller)
                .receiver(receiver)
                .status(ECallStatus.ACCEPTED)
                .expiresAt(LocalDateTime.now().plusSeconds(25))
                .build();
        when(callSessionRepository.findByIdWithUsers("call-1")).thenReturn(Optional.of(session));

        callService.relaySignal("u-caller", new CallSignalRequest("call-1", "OFFER", "v=0...", null, null, null));

        verify(messagingTemplate).convertAndSendToUser(eq("u-receiver"), eq("/queue/call"), argThat(payload ->
                payload instanceof Map<?, ?> m
                        && "CALL_SIGNAL".equals(m.get("eventType"))
                        && "OFFER".equals(m.get("signalType"))
                        && "u-caller".equals(m.get("senderId"))
                        && "v=0...".equals(m.get("sdp"))));
    }

    // Test Case ID: SMP-394
    // Description: Từ chối relaySignal khi phiên gọi đang ở trạng thái CONNECTING chưa được phép trao đổi SDP/ICE (call.session.invalid_state).
    @Test
    @DisplayName("relaySignal ở trạng thái CONNECTING -> ném call.session.invalid_state")
    void relaySignal_invalidState_throwsInvalidState() {
        CallSession session = CallSession.builder()
                .id("call-1")
                .caller(caller)
                .receiver(receiver)
                .status(ECallStatus.CONNECTING)
                .expiresAt(LocalDateTime.now().plusSeconds(10))
                .build();
        when(callSessionRepository.findByIdWithUsers("call-1")).thenReturn(Optional.of(session));

        BadRequestException ex = assertThrows(BadRequestException.class, () ->
                callService.relaySignal("u-caller", new CallSignalRequest("call-1", "OFFER", "v=0...", null, null, null)));

        assertEquals("call.session.invalid_state", ex.getMessage());
        verify(messagingTemplate, never()).convertAndSendToUser(anyString(), eq("/queue/call"), any());
    }

    // Test Case ID: SMP-395
    // Description: Chuyển phiên gọi ONGOING sang FAILED với lý do mặc định WEBRTC_FAILED, tính durationSeconds và đẩy CALL_FAILED tới peer.
    @Test
    @DisplayName("markFailed khi đang ONGOING -> chuyển FAILED, tính duration và đẩy CALL_FAILED")
    void markFailed_activeCall_transitionsToFailedAndNotifiesPeer() {
        CallSession session = CallSession.builder()
                .id("call-1")
                .caller(caller)
                .receiver(receiver)
                .status(ECallStatus.ONGOING)
                .connectedAt(LocalDateTime.now().minusSeconds(12))
                .build();
        when(callSessionRepository.findByIdForUpdate("call-1")).thenReturn(Optional.of(session));
        when(callSessionRepository.save(any())).thenAnswer(inv -> inv.getArgument(0));

        CallSessionResponse res = callService.markFailed("u-caller", "call-1", null);

        assertEquals(ECallStatus.FAILED, res.getStatus());
        assertEquals("WEBRTC_FAILED", res.getEndReason());
        assertNotNull(res.getDurationSeconds());
        verify(messagingTemplate).convertAndSendToUser(eq("u-receiver"), eq("/queue/call"), argThat(payload ->
                payload instanceof Map<?, ?> m
                        && "CALL_FAILED".equals(m.get("eventType"))
                        && "WEBRTC_FAILED".equals(m.get("endReason"))));
    }

    // Test Case ID: SMP-396
    // Description: Chặn người dùng không tham gia cuộc gọi truy vấn trạng thái qua getCallStatus (call.permission.not_participant).
    @Test
    @DisplayName("getCallStatus bởi outsider -> ném call.permission.not_participant")
    void getCallStatus_outsider_throwsNotParticipant() {
        CallSession session = CallSession.builder()
                .id("call-1")
                .caller(caller)
                .receiver(receiver)
                .status(ECallStatus.RINGING)
                .build();
        when(callSessionRepository.findByIdWithUsers("call-1")).thenReturn(Optional.of(session));

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> callService.getCallStatus("u-outsider", "call-1"));

        assertEquals("call.permission.not_participant", ex.getMessage());
    }
}
