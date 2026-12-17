package com.vn.smart_space.service.news;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.ArgumentMatchers.isNull;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;

import java.util.List;
import java.util.Optional;
import java.util.Set;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentCaptor;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.MessageSource;

import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.dto.request.news.NewsCreateRequest;
import com.vn.smart_space.model.News;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.ActivityHistoryRepository;
import com.vn.smart_space.repository.NewsRepository;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.service.i18n.MessageService;
import com.vn.smart_space.service.notification.IFCMService;
import com.vn.smart_space.service.notification.INotificationService;

/** Phát thông báo khi quản trị viên đăng tin tức (US-24). */
@ExtendWith(MockitoExtension.class)
class NewsServiceNotificationTest {

    @Mock NewsRepository newsRepository;
    @Mock UserRepository userRepository;
    @Mock ActivityHistoryRepository activityHistoryRepository;
    @Mock INotificationService notificationService;
    @Mock IFCMService fcmService;
    @Mock MessageSource messageSource;
    @Mock MessageService messageService;

    @InjectMocks NewsServiceImpl newsService;

    @BeforeEach
    void stubCommon() {
        User admin = User.builder().email("admin@test.com").fullName("Admin").role(ERole.admin).build();
        admin.setId("admin-1");
        lenient().when(userRepository.findById("admin-1")).thenReturn(Optional.of(admin));
        lenient().when(newsRepository.save(any(News.class))).thenAnswer(inv -> {
            News n = inv.getArgument(0);
            n.setId("news-1");
            return n;
        });
        lenient().when(messageSource.getMessage(anyString(), any(), anyString(), any()))
                .thenAnswer(inv -> inv.getArgument(2));
    }

    private static User user(String id, ERole role) {
        User u = User.builder().email(id + "@test.com").role(role).language("vi").build();
        u.setId(id);
        return u;
    }

    // Test Case ID: SMP-422
    // Description: Đăng tin có chọn phát thông báo cho vai trò client và staff thì chỉ tài khoản thuộc hai vai trò đó nhận thông báo trong ứng dụng và thông báo đẩy; vai trò không hợp lệ bị bỏ qua.
    @Test
    @DisplayName("Đăng tin có phát thông báo: chỉ tài khoản thuộc vai trò được chọn nhận thông báo")
    void createNewsNotifiesOnlySelectedRoles() {
        when(userRepository.findByRoleIn(any())).thenReturn(List.of(user("c-1", ERole.client), user("s-1", ERole.staff)));

        newsService.createNews(NewsCreateRequest.builder().title(" Cắt nước bảo trì ").content("Từ 8h đến 12h")
                .sendNotification(true).targetRoles(List.of("CLIENT", "staff", "không-tồn-tại")).build(), "admin-1");

        @SuppressWarnings("unchecked")
        ArgumentCaptor<java.util.Collection<ERole>> roles = ArgumentCaptor.forClass(java.util.Collection.class);
        verify(userRepository).findByRoleIn(roles.capture());
        assertEquals(Set.of(ERole.client, ERole.staff), Set.copyOf(roles.getValue()));
        for (String id : List.of("c-1", "s-1")) {
            verify(notificationService).createNotification(eq(id), eq("Tin tức mới"), eq("Cắt nước bảo trì"),
                    anyString(), isNull());
            verify(fcmService).sendToUser(eq(id), any());
        }
    }

    // Test Case ID: SMP-423
    // Description: Đăng tin không chọn phát thông báo thì bài viết vẫn được lưu nhưng không tài khoản nào nhận thông báo.
    @Test
    @DisplayName("Đăng tin không phát thông báo: lưu bài viết, không gửi thông báo nào")
    void createNewsWithoutBroadcastSendsNothing() {
        newsService.createNews(NewsCreateRequest.builder().title("Lịch họp cư dân").content("Tối thứ 7")
                .sendNotification(false).targetRoles(List.of("client")).build(), "admin-1");

        verify(newsRepository).save(any(News.class));
        verify(userRepository, never()).findByRoleIn(any());
        verifyNoInteractions(notificationService, fcmService);
    }
}
