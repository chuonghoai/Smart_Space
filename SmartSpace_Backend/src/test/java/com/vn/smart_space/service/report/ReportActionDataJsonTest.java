package com.vn.smart_space.service.report;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

import java.lang.reflect.Method;
import java.util.LinkedHashMap;
import java.util.Locale;
import java.util.Map;
import java.util.Optional;

import org.junit.jupiter.api.Test;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.Query;
import org.springframework.transaction.annotation.Transactional;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.dto.request.admin.UpdateStaffStatusRequest;
import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.ActivityHistoryRepository;
import com.vn.smart_space.repository.UserRepository;
import com.vn.smart_space.service.staff.StaffServiceImpl;

class ReportActionDataJsonTest {

    // Test Case ID: SMP-688
    // Description: toActionDataJson thoát ký tự đặc biệt và dùng dấu chấm thập phân ở locale tiếng Việt (I-SMP-009).
    @Test
    void toActionDataJsonEscapesSpecialCharsAndUsesDotDecimalInVietnameseLocale() throws Exception {
        Locale previous = Locale.getDefault();
        Locale.setDefault(Locale.forLanguageTag("vi-VN"));
        try {
            Map<String, Object> payload = new LinkedHashMap<>();
            payload.put("title", "Sự cố \"lún\" đường\\hẻm\ntầng 2");
            payload.put("nearestDistance", 12.5);

            String json = ReportServiceImpl.toActionDataJson("NEARBY_REPORTS_ALERT", payload);

            assertFalse(json.contains("12,5"), "Decimal separator must be '.' regardless of JVM locale: " + json);
            JsonNode root = new ObjectMapper().readTree(json);
            assertEquals("NEARBY_REPORTS_ALERT", root.path("type").asText());
            assertEquals("Sự cố \"lún\" đường\\hẻm\ntầng 2", root.path("payload").path("title").asText());
            assertEquals(12.5, root.path("payload").path("nearestDistance").asDouble());
        } finally {
            Locale.setDefault(previous);
        }
    }

    // Test Case ID: SMP-689
    // Description: Truy vấn lịch sử hoạt động dùng LEFT JOIN cho actor có thể null (I-SMP-009).
    @Test
    void activityHistoryQueryUsesLeftJoinForNullableActor() throws NoSuchMethodException {
        Method method = ActivityHistoryRepository.class.getMethod(
                "findActivitiesWithFilter", ERole.class, String.class, String.class, Pageable.class);
        Query query = method.getAnnotation(Query.class);

        assertNotNull(query);
        assertTrue(query.value().contains("LEFT JOIN a.actor"));
        assertTrue(query.countQuery().contains("LEFT JOIN a.actor"));
    }

    // Test Case ID: SMP-690
    // Description: Cập nhật trạng thái nhân viên có @Transactional và từ chối trạng thái null (I-SMP-009).
    @Test
    void staffServiceUpdateStatusIsTransactionalAndRejectsNullStatus() throws NoSuchMethodException {
        Method method = StaffServiceImpl.class.getMethod(
                "updateStaffStatus", String.class, UpdateStaffStatusRequest.class, String.class);
        assertNotNull(method.getAnnotation(Transactional.class));

        UserRepository userRepo = mock(UserRepository.class);
        User staff = new User();
        staff.setId("s-1");
        staff.setRole(ERole.staff);
        when(userRepo.findById("s-1")).thenReturn(Optional.of(staff));

        StaffServiceImpl staffService = new StaffServiceImpl(
                userRepo, null, null, null, null, null, null, null);

        assertThrows(BadRequestException.class,
                () -> staffService.updateStaffStatus("s-1", new UpdateStaffStatusRequest(null), "admin-1"));
    }
}
