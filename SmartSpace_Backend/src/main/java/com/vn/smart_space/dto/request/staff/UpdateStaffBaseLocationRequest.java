package com.vn.smart_space.dto.request.staff;

import jakarta.validation.constraints.Size;

/**
 * Yêu cầu tự cập nhật vị trí phụ trách (tọa độ & địa chỉ đại diện) của nhân viên.
 */
public record UpdateStaffBaseLocationRequest(
        Double baseLatitude,
        Double baseLongitude,
        @Size(max = 255) String baseAddress,
        Boolean clearBaseLocation) {
}
