package com.vn.smart_space.service.call;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.inOrder;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.lang.reflect.Field;
import java.lang.reflect.Method;
import java.time.LocalDateTime;
import java.util.Arrays;
import java.util.List;
import java.util.Optional;

import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InOrder;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.MessageSource;
import org.springframework.data.jpa.repository.Lock;
import org.springframework.messaging.simp.SimpMessagingTemplate;
import org.springframework.test.util.ReflectionTestUtils;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.transaction.support.TransactionSynchronization;
import org.springframework.transaction.support.TransactionSynchronizationManager;

import com.vn.smart_space.configuration.websocket.WebSocketSessionRegistry;
import com.vn.smart_space.consts.ECallStatus;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.consts.EUserStatus;
import com.vn.smart_space.dto.request.call.InitiateCallRequest;
import com.vn.smart_space.dto.response.call.IceServerConfigResponse;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.model.CallSession;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.CallSessionRepository;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.service.communication.CommunicationEligibility;
import com.vn.smart_space.service.communication.ICommunicationPermissionService;

import jakarta.persistence.LockModeType;
import jakarta.persistence.Version;

@ExtendWith(MockitoExtension.class)
class CallServiceTransactionAndLockingTest {

    @Mock private CallSessionRepository callSessionRepository;
    @Mock private UserRepository userRepository;
    @Mock private ICommunicationPermissionService communicationPermissionService;
    @Mock private TurnCredentialService turnCredentialService;
    @Mock private SimpMessagingTemplate messagingTemplate;
    @Mock private WebSocketSessionRegistry wsSessionRegistry;
    @Mock private MessageSource messageSource;

    @InjectMocks
    private CallService callService;

    private User caller;
    private User receiver;

    @BeforeEach
    void setUp() {
        ReflectionTestUtils.setField(callService, "connectingTimeoutSeconds", 10);
        ReflectionTestUtils.setField(callService, "ringTimeoutSeconds", 45);
        ReflectionTestUtils.setField(callService, "signalingTimeoutSeconds", 25);
        ReflectionTestUtils.setField(callService, "maxDurationSeconds", 3600);

        caller = User.builder().fullName("User Z").email("z@test.local").role(ERole.staff).status(EUserStatus.active).build();
        caller.setId("u-z");

        receiver = User.builder().fullName("User A").email("a@test.local").role(ERole.admin).status(EUserStatus.active).build();
        receiver.setId("u-a");
    }

    @AfterEach
    void tearDown() {
        if (TransactionSynchronizationManager.isSynchronizationActive()) {
            TransactionSynchronizationManager.clearSynchronization();
        }
    }

    // Test Case ID: SMP-714
    // Description: acceptCall và acknowledgeRinging không rollback khi gặp BadRequestException (I-SMP-014).
    @Test
    void acceptAndAcknowledgeRinging_doNotRollbackBadRequestException() throws Exception {
        Method ack = CallService.class.getMethod("acknowledgeRinging", String.class, String.class, String.class);
        Method accept = CallService.class.getMethod("acceptCall", String.class, String.class, String.class);

        Transactional ackTx = ack.getAnnotation(Transactional.class);
        Transactional acceptTx = accept.getAnnotation(Transactional.class);

        assertNotNull(ackTx);
        assertNotNull(acceptTx);
        assertTrue(Arrays.asList(ackTx.noRollbackFor()).contains(BadRequestException.class));
        assertTrue(Arrays.asList(acceptTx.noRollbackFor()).contains(BadRequestException.class));
    }

    // Test Case ID: SMP-715
    // Description: CallSession có version lạc quan và repository có khóa bi quan (I-SMP-014).
    @Test
    void callSessionHasOptimisticVersionAndRepositoryHasPessimisticLock() throws Exception {
        Field versionField = CallSession.class.getDeclaredField("version");
        assertNotNull(versionField.getAnnotation(Version.class));

        Method lockMethod = CallSessionRepository.class.getMethod("findByIdForUpdate", String.class);
        Lock lock = lockMethod.getAnnotation(Lock.class);
        assertNotNull(lock);
        assertEquals(LockModeType.PESSIMISTIC_WRITE, lock.value());
    }

    // Test Case ID: SMP-716
    // Description: initiateCall khóa hai người dùng theo thứ tự id tăng dần (I-SMP-014).
    @Test
    void initiateCall_locksUsersInDeterministicAscendingOrder() {
        when(userRepository.findByIdForUpdate("u-a")).thenReturn(Optional.of(receiver));
        when(userRepository.findByIdForUpdate("u-z")).thenReturn(Optional.of(caller));
        when(communicationPermissionService.evaluatePairEligibility(eq(caller), eq(receiver), isNull(), any()))
                .thenReturn(CommunicationEligibility.allowed(false, 0));
        when(wsSessionRegistry.hasValidCallConnection("u-z")).thenReturn(true);
        when(wsSessionRegistry.hasValidCallConnection("u-a")).thenReturn(true);
        when(callSessionRepository.findActiveCallsByUserId(anyString())).thenReturn(List.of());
        when(turnCredentialService.buildIceServersForUser("u-z"))
                .thenReturn(IceServerConfigResponse.builder().iceServers(List.of()).build());
        when(callSessionRepository.save(any(CallSession.class))).thenAnswer(inv -> {
            CallSession s = inv.getArgument(0);
            s.setId("call-lock-order");
            return s;
        });

        callService.initiateCall("u-z", "dev-z", new InitiateCallRequest("u-a", null, null));

        InOrder order = inOrder(userRepository);
        order.verify(userRepository).findByIdForUpdate("u-a");
        order.verify(userRepository).findByIdForUpdate("u-z");
    }

    // Test Case ID: SMP-717
    // Description: Chấp nhận cuộc gọi đã hết hạn chỉ phát sự kiện WebSocket sau khi commit (I-SMP-014).
    @Test
    void acceptExpiredCall_defersWsEventUntilAfterCommit() {
        CallSession expired = CallSession.builder()
                .id("call-exp-tx")
                .caller(caller)
                .receiver(receiver)
                .status(ECallStatus.RINGING)
                .expiresAt(LocalDateTime.now().minusSeconds(5))
                .build();
        when(callSessionRepository.findByIdForUpdate("call-exp-tx")).thenReturn(Optional.of(expired));
        when(callSessionRepository.save(any(CallSession.class))).thenAnswer(inv -> inv.getArgument(0));

        TransactionSynchronizationManager.initSynchronization();

        BadRequestException ex = assertThrows(BadRequestException.class, () ->
                callService.acceptCall("u-a", "dev-a", "call-exp-tx"));
        assertEquals("call.session.expired", ex.getMessage());
        assertEquals(ECallStatus.MISSED, expired.getStatus());

        // WS events must NOT be sent before transaction commits
        verify(messagingTemplate, never()).convertAndSendToUser(anyString(), eq("/queue/call"), any());

        // Simulate commit -> deferred WS events now fire
        for (TransactionSynchronization sync : TransactionSynchronizationManager.getSynchronizations()) {
            sync.afterCommit();
        }
        verify(messagingTemplate).convertAndSendToUser(eq("u-z"), eq("/queue/call"), any());
        verify(messagingTemplate).convertAndSendToUser(eq("u-a"), eq("/queue/call"), any());
    }

    // Test Case ID: SMP-718
    // Description: Chấp nhận cuộc gọi được tuần tự hóa bằng khóa dòng, chỉ thiết bị đầu tiên thành công (I-SMP-014).
    @Test
    void acceptCall_serializedByRowLock_onlyFirstDeviceSucceeds() {
        CallSession session = CallSession.builder()
                .id("call-race")
                .caller(caller)
                .receiver(receiver)
                .status(ECallStatus.RINGING)
                .isAnonymous(false)
                .expiresAt(LocalDateTime.now().plusSeconds(30))
                .build();
        when(callSessionRepository.findByIdForUpdate("call-race")).thenReturn(Optional.of(session));
        when(wsSessionRegistry.hasValidCallConnection("u-z")).thenReturn(true);
        when(communicationPermissionService.evaluatePairEligibility(eq(caller), eq(receiver), isNull(), eq(false)))
                .thenReturn(CommunicationEligibility.allowed(false, 0));
        when(callSessionRepository.save(any(CallSession.class))).thenAnswer(inv -> inv.getArgument(0));
        when(turnCredentialService.buildIceServersForUser("u-a"))
                .thenReturn(IceServerConfigResponse.builder().iceServers(List.of()).build());

        callService.acceptCall("u-a", "device-1", "call-race");
        assertEquals(ECallStatus.ACCEPTED, session.getStatus());
        assertEquals("device-1", session.getAcceptedDeviceId());

        BadRequestException secondEx = assertThrows(BadRequestException.class, () ->
                callService.acceptCall("u-a", "device-2", "call-race"));
        assertEquals("call.session.invalid_state", secondEx.getMessage());
        assertEquals("device-1", session.getAcceptedDeviceId());
    }
}
