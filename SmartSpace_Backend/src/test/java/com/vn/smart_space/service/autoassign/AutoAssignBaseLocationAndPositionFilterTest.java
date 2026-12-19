package com.vn.smart_space.service.autoassign;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.anyList;
import static org.mockito.ArgumentMatchers.anyString;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import java.util.LinkedHashSet;
import java.util.List;
import java.util.Locale;
import java.util.Optional;
import java.util.Set;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;
import org.springframework.context.MessageSource;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.vn.smart_space.consts.EAutoAssignMode;
import com.vn.smart_space.consts.EReportSeverity;
import com.vn.smart_space.consts.EReportStatus;
import com.vn.smart_space.consts.ERole;
import com.vn.smart_space.consts.EUserStatus;
import com.vn.smart_space.dto.response.autoassign.AutoAssignRecommendationResponse;
import com.vn.smart_space.dto.response.autoassign.StaffCandidateScoreResponse;
import com.vn.smart_space.model.AutoAssignConfig;
import com.vn.smart_space.model.Position;
import com.vn.smart_space.model.Report;
import com.vn.smart_space.model.ReportCategory;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.AssignmentDecisionLogRepository;
import com.vn.smart_space.repository.AutoAssignConfigRepository;
import com.vn.smart_space.repository.ReportCategoryRepository;
import com.vn.smart_space.repository.ReportRepository;
import com.vn.smart_space.repository.UserRepository;

@ExtendWith(MockitoExtension.class)
class AutoAssignBaseLocationAndPositionFilterTest {

    @Mock
    AutoAssignConfigRepository autoAssignConfigRepository;
    @Mock
    AssignmentDecisionLogRepository decisionLogRepository;
    @Mock
    ReportCategoryRepository reportCategoryRepository;
    @Mock
    UserRepository userRepository;
    @Mock
    ReportRepository reportRepository;
    @Mock
    MessageSource messageSource;

    AutoAssignServiceImpl autoAssignService;

    @BeforeEach
    void setUp() {
        autoAssignService = new AutoAssignServiceImpl(autoAssignConfigRepository, decisionLogRepository,
                reportCategoryRepository, userRepository, reportRepository, new ObjectMapper(), messageSource);
        lenient().when(messageSource.getMessage(anyString(), any(), anyString(), any(Locale.class)))
                .thenAnswer(inv -> inv.getArgument(0));
        lenient().when(autoAssignConfigRepository.findTopByOrderByUpdatedAtDesc())
                .thenReturn(Optional.of(AutoAssignConfig.builder()
                        .mode(EAutoAssignMode.AUTO)
                        .distanceWeight(0.45).monthlyWorkloadWeight(0.35)
                        .activeLoadWeight(0.15).onTimeRateWeight(0.05)
                        .maxRadiusKm(15.0).maxConcurrentTasks(10).targetMonthlyTasks(20)
                        .build()));
    }

    private static Position position(String id, boolean active) {
        Position p = Position.builder().code(id.toUpperCase()).name("Vị trí " + id).isActive(active).build();
        p.setId(id);
        return p;
    }

    private static ReportCategory category(Set<Position> positions) {
        ReportCategory c = ReportCategory.builder()
                .code("WATER").nameVi("Cấp thoát nước").nameEn("Water")
                .positions(positions).isActive(true).build();
        c.setId("cat-water");
        return c;
    }

    private static Report report(ReportCategory category) {
        Report r = Report.builder().title("Vỡ ống nước").latitude(10.78).longitude(106.69)
                .severity(EReportSeverity.high).status(EReportStatus.pending).category(category).build();
        r.setId("r-1");
        return r;
    }

    private static User staff(String id, Position pos, Double lat, Double lng) {
        User u = User.builder().fullName("Staff " + id).email(id + "@test.com")
                .role(ERole.staff).status(EUserStatus.active).position(pos)
                .baseLatitude(lat).baseLongitude(lng).build();
        u.setId(id);
        return u;
    }

    // Test Case ID: SMP-413
    // Description: Khi mọi nhân viên đúng chức vụ đều chưa khai báo vị trí phụ trách, phân công tự động trả lý do no_staff_with_base_location và không có ứng viên.
    @Test
    @DisplayName("Nhân viên chưa khai báo vị trí phụ trách bị loại, trả fallback no_staff_with_base_location")
    void staffWithoutBaseLocationYieldsNoCandidate() {
        Position plumber = position("p-plumber", true);
        ReportCategory cat = category(Set.of(plumber));
        when(reportCategoryRepository.findById("cat-water")).thenReturn(Optional.of(cat));
        when(userRepository.findActiveStaffByPositionIds(ERole.staff, EUserStatus.active, Set.of("p-plumber")))
                .thenReturn(List.of(staff("u-nolocation", plumber, null, null)));

        AutoAssignRecommendationResponse res = autoAssignService.getRecommendations(report(cat), 3, Locale.ENGLISH);

        assertEquals("auto_assign.fallback.no_staff_with_base_location", res.getFallbackReason());
        assertTrue(res.getCandidates().isEmpty());
    }

    // Test Case ID: SMP-414
    // Description: Trong nhóm nhân viên có cả người đã và chưa khai báo vị trí phụ trách, chỉ người đã khai báo được đưa vào danh sách ứng viên.
    @Test
    @DisplayName("Chỉ nhân viên đã khai báo vị trí phụ trách mới nằm trong danh sách ứng viên")
    void onlyStaffWithBaseLocationBecomeCandidates() {
        Position plumber = position("p-plumber", true);
        ReportCategory cat = category(Set.of(plumber));
        when(reportCategoryRepository.findById("cat-water")).thenReturn(Optional.of(cat));
        when(userRepository.findActiveStaffByPositionIds(ERole.staff, EUserStatus.active, Set.of("p-plumber")))
                .thenReturn(List.of(staff("u-nolocation", plumber, null, null),
                        staff("u-located", plumber, 10.781, 106.691)));
        lenient().when(reportRepository.countByAssignedStaffIdInAndStatus(anyList(), any())).thenReturn(List.of());
        lenient().when(reportRepository.countMonthlyWorkloadByStaffIds(anyList(), any(), any(), any(), any()))
                .thenReturn(List.of());
        lenient().when(reportRepository.countOnTimeResolvedSinceByStaffIds(anyList(), any())).thenReturn(List.of());
        lenient().when(reportRepository.findLastAssignedAtByStaffIds(anyList())).thenReturn(List.of());

        AutoAssignRecommendationResponse res = autoAssignService.getRecommendations(report(cat), 3, Locale.ENGLISH);

        assertNull(res.getFallbackReason());
        assertEquals(List.of("u-located"),
                res.getCandidates().stream().map(StaffCandidateScoreResponse::getStaffId).toList());
    }

    // Test Case ID: SMP-415
    // Description: Phân công tự động chỉ tìm nhân viên thuộc các chức vụ đang hoạt động gắn với danh mục; không có ai thuộc các chức vụ đó thì trả no_staff_in_positions.
    @Test
    @DisplayName("Chỉ xét nhân viên có chức vụ đang hoạt động gắn với danh mục, không có ai thì trả no_staff_in_positions")
    void onlyActivePositionsOfCategoryAreQueried() {
        Position electrician = position("p-elec", true);
        Position retired = position("p-retired", false);
        ReportCategory cat = category(new LinkedHashSet<>(List.of(electrician, retired)));
        when(reportCategoryRepository.findById("cat-water")).thenReturn(Optional.of(cat));
        when(userRepository.findActiveStaffByPositionIds(ERole.staff, EUserStatus.active, Set.of("p-elec")))
                .thenReturn(List.of());

        AutoAssignRecommendationResponse res = autoAssignService.getRecommendations(report(cat), 3, Locale.ENGLISH);

        verify(userRepository).findActiveStaffByPositionIds(ERole.staff, EUserStatus.active, Set.of("p-elec"));
        assertEquals("auto_assign.fallback.no_staff_in_positions", res.getFallbackReason());
        assertTrue(res.getCandidates().isEmpty());
    }
}
