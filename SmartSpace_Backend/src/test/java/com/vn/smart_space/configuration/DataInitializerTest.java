package com.vn.smart_space.configuration;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.*;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.test.util.ReflectionTestUtils;

import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.AutoAssignConfigRepository;
import com.vn.smart_space.repository.ReportCategoryRepository;
import com.vn.smart_space.repository.UserRepository;

@ExtendWith(MockitoExtension.class)
class DataInitializerTest {

    @Mock
    private UserRepository userRepository;
    @Mock
    private ReportCategoryRepository reportCategoryRepository;
    @Mock
    private AutoAssignConfigRepository autoAssignConfigRepository;
    @Mock
    private PasswordEncoder passwordEncoder;
    @Mock
    private JdbcTemplate jdbcTemplate;

    @InjectMocks
    private DataInitializer dataInitializer;

    @BeforeEach
    void setUp() {
        when(reportCategoryRepository.count()).thenReturn(1L);
        when(autoAssignConfigRepository.count()).thenReturn(1L);
    }

    // Test Case ID: SMP-677
    // Description: Không seed tài khoản mặc định khi tắt cờ, kể cả khi có cấu hình mật khẩu (I-SMP-005).
    @Test
    void runSkipsDefaultAccountSeedingWhenDisabledEvenIfCredentialsConfigured() throws Exception {
        ReflectionTestUtils.setField(dataInitializer, "seedDefaultAccountsEnabled", false);
        ReflectionTestUtils.setField(dataInitializer, "defaultAdminEmail", "admin@gmail.com");
        ReflectionTestUtils.setField(dataInitializer, "defaultAdminPassword", "StrongSecret1!");
        ReflectionTestUtils.setField(dataInitializer, "defaultStaffEmail", "staff1@gmail.com");
        ReflectionTestUtils.setField(dataInitializer, "defaultStaffPassword", "StrongSecret1!");
        ReflectionTestUtils.setField(dataInitializer, "defaultClientEmail", "user@gmail.com");
        ReflectionTestUtils.setField(dataInitializer, "defaultClientPassword", "StrongSecret1!");

        dataInitializer.run();

        verify(userRepository, never()).existsByEmailAndRole(anyString(), any());
        verify(userRepository, never()).save(any(User.class));
        verify(reportCategoryRepository).count();
        verify(autoAssignConfigRepository).count();
    }

    // Test Case ID: SMP-678
    // Description: Không seed tài khoản khi bật cờ nhưng thông tin đăng nhập để trống (I-SMP-005).
    @Test
    void runSkipsDefaultAccountSeedingWhenEnabledButCredentialsBlank() throws Exception {
        ReflectionTestUtils.setField(dataInitializer, "seedDefaultAccountsEnabled", true);
        ReflectionTestUtils.setField(dataInitializer, "defaultAdminEmail", "");
        ReflectionTestUtils.setField(dataInitializer, "defaultAdminPassword", "");
        ReflectionTestUtils.setField(dataInitializer, "defaultStaffEmail", "staff1@gmail.com");
        ReflectionTestUtils.setField(dataInitializer, "defaultStaffPassword", "   ");
        ReflectionTestUtils.setField(dataInitializer, "defaultClientEmail", "");
        ReflectionTestUtils.setField(dataInitializer, "defaultClientPassword", "pass");

        dataInitializer.run();

        verify(userRepository, never()).existsByEmailAndRole(anyString(), any());
        verify(userRepository, never()).save(any(User.class));
    }

    // Test Case ID: SMP-679
    // Description: Tạo tài khoản khi bật cờ và có thông tin đăng nhập tường minh (I-SMP-005).
    @Test
    void runCreatesAccountsWhenEnabledAndExplicitCredentialsProvided() throws Exception {
        ReflectionTestUtils.setField(dataInitializer, "seedDefaultAccountsEnabled", true);
        ReflectionTestUtils.setField(dataInitializer, "defaultAdminEmail", "admin@example.com");
        ReflectionTestUtils.setField(dataInitializer, "defaultAdminPassword", "AdminPass#123");
        ReflectionTestUtils.setField(dataInitializer, "defaultStaffEmail", "");
        ReflectionTestUtils.setField(dataInitializer, "defaultStaffPassword", "");
        ReflectionTestUtils.setField(dataInitializer, "defaultClientEmail", "client@example.com");
        ReflectionTestUtils.setField(dataInitializer, "defaultClientPassword", "ClientPass#123");

        when(userRepository.existsByEmailAndRole("admin@example.com", ERole.admin)).thenReturn(false);
        when(userRepository.existsByEmailAndRole("client@example.com", ERole.client)).thenReturn(false);
        when(passwordEncoder.encode(anyString())).thenReturn("encoded-pw");

        dataInitializer.run();

        verify(userRepository, times(2)).save(any(User.class));
        verify(passwordEncoder).encode("AdminPass#123");
        verify(passwordEncoder).encode("ClientPass#123");
    }
}
