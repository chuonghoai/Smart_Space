package com.vn.smart_space.service.position;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.*;

import java.util.Optional;

import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import com.vn.smart_space.exception.BadRequestException;
import com.vn.smart_space.model.Position;
import com.vn.smart_space.model.User;
import com.vn.smart_space.repository.ActivityHistoryRepository;
import com.vn.smart_space.repository.PositionRepository;
import com.vn.smart_space.repository.ReportCategoryRepository;
import com.vn.smart_space.repository.UserRepository;

@ExtendWith(MockitoExtension.class)
class PositionServiceImplTest {

    @Mock
    private PositionRepository positionRepository;
    @Mock
    private UserRepository userRepository;
    @Mock
    private ReportCategoryRepository reportCategoryRepository;
    @Mock
    private ActivityHistoryRepository activityHistoryRepository;

    @InjectMocks
    private PositionServiceImpl positionService;

    // Test Case ID: SMP-685
    // Description: Không xóa được chức vụ đang gán cho nhân viên (I-SMP-009).
    @Test
    void deletePositionThrowsWhenAssignedToStaff() {
        Position position = Position.builder().code("TECH").name("Tech").build();
        position.setId("pos-1");

        when(positionRepository.findById("pos-1")).thenReturn(Optional.of(position));
        when(userRepository.countByPositionId("pos-1")).thenReturn(2L);

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> positionService.deletePosition("pos-1", "admin-1"));
        assertEquals("position.in_use", ex.getMessage());
        verify(positionRepository, never()).delete(any());
    }

    // Test Case ID: SMP-686
    // Description: Không xóa được chức vụ đang được danh mục phản ánh tham chiếu (I-SMP-009).
    @Test
    void deletePositionThrowsWhenReferencedByReportCategory() {
        Position position = Position.builder().code("ENV").name("Env").build();
        position.setId("pos-2");

        when(positionRepository.findById("pos-2")).thenReturn(Optional.of(position));
        when(userRepository.countByPositionId("pos-2")).thenReturn(0L);
        when(reportCategoryRepository.existsByPositionsId("pos-2")).thenReturn(true);

        BadRequestException ex = assertThrows(BadRequestException.class,
                () -> positionService.deletePosition("pos-2", "admin-1"));
        assertEquals("position.in_use", ex.getMessage());
        verify(positionRepository, never()).delete(any());
    }

    // Test Case ID: SMP-687
    // Description: Xóa chức vụ không còn sử dụng và ghi lịch sử hoạt động (I-SMP-009).
    @Test
    void deletePositionDeletesUnusedPositionAndLogsActivity() {
        Position position = Position.builder().code("FREE").name("Free").build();
        position.setId("pos-3");
        User admin = new User();
        admin.setId("admin-1");
        admin.setFullName("Admin");

        when(positionRepository.findById("pos-3")).thenReturn(Optional.of(position));
        when(userRepository.countByPositionId("pos-3")).thenReturn(0L);
        when(reportCategoryRepository.existsByPositionsId("pos-3")).thenReturn(false);
        when(userRepository.findById("admin-1")).thenReturn(Optional.of(admin));

        positionService.deletePosition("pos-3", "admin-1");

        verify(positionRepository).delete(position);
        verify(activityHistoryRepository).save(any());
    }
}
