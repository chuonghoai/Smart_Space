package com.vn.smart_space.service.auth;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import java.util.List;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.ApplicationEventPublisher;

import com.vn.smart_space.model.RefreshTokenSession;
import com.vn.smart_space.repository.DeviceTokenRepository;
import com.vn.smart_space.repository.RefreshTokenSessionRepository;

@ExtendWith(MockitoExtension.class)
class AuthenticationServiceRevokeOtherSessionsTest {

    private static final String USER_ID = "user-1";

    @Mock
    RefreshTokenSessionRepository sessionRepository;
    @Mock
    DeviceTokenRepository deviceTokenRepository;
    @Mock
    ApplicationEventPublisher eventPublisher;

    @InjectMocks
    AuthenticationService authenticationService;

    private static RefreshTokenSession session(String deviceId) {
        return RefreshTokenSession.builder()
                .id(USER_ID + ":" + deviceId)
                .userId(USER_ID)
                .deviceId(deviceId)
                .build();
    }

    // Test Case ID: SMP-408
    // Description: Thu hồi tất cả thiết bị khác chỉ giữ phiên của thiết bị hiện tại và phát SessionRevokedEvent cho các thiết bị bị thu hồi.
    @SuppressWarnings("unchecked")
    @Test
    @DisplayName("revokeAllOtherSessions xóa phiên các thiết bị khác, giữ thiết bị hiện tại và phát SessionRevokedEvent")
    void revokeAllOtherSessionsKeepsCurrentDeviceOnly() {
        when(sessionRepository.findByUserId(USER_ID))
                .thenReturn(List.of(session("phone"), session("tablet"), session("laptop")));

        authenticationService.revokeAllOtherSessions(USER_ID, "phone");

        ArgumentCaptor<Iterable<String>> deletedIds = ArgumentCaptor.forClass(Iterable.class);
        verify(sessionRepository).deleteAllById(deletedIds.capture());
        assertEquals(List.of(USER_ID + ":tablet", USER_ID + ":laptop"), deletedIds.getValue());
        verify(deviceTokenRepository).deleteByUserIdAndDeviceIdIn(USER_ID, List.of("tablet", "laptop"));

        ArgumentCaptor<SessionRevokedEvent> event = ArgumentCaptor.forClass(SessionRevokedEvent.class);
        verify(eventPublisher).publishEvent(event.capture());
        assertEquals(new SessionRevokedEvent(USER_ID, List.of("tablet", "laptop")), event.getValue());
    }

    // Test Case ID: SMP-409
    // Description: Khi chỉ còn phiên của thiết bị hiện tại, thao tác thu hồi các thiết bị khác không xóa gì và không phát sự kiện.
    @Test
    @DisplayName("revokeAllOtherSessions không xóa và không phát sự kiện khi chỉ còn thiết bị hiện tại")
    void revokeAllOtherSessionsIsNoOpWhenOnlyCurrentDeviceRemains() {
        when(sessionRepository.findByUserId(USER_ID)).thenReturn(List.of(session("phone")));

        authenticationService.revokeAllOtherSessions(USER_ID, "phone");

        verify(sessionRepository, never()).deleteAllById(any());
        verify(deviceTokenRepository, never()).deleteByUserIdAndDeviceIdIn(anyString(), anyList());
        verifyNoInteractions(eventPublisher);
    }
}
