package com.vn.smart_space.controller.staff;

import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import com.vn.smart_space.dto.ApiResponse;
import com.vn.smart_space.dto.request.staff.UpdateStaffBaseLocationRequest;
import com.vn.smart_space.dto.response.user.UserResponse;
import com.vn.smart_space.service.staff.IStaffService;

import jakarta.validation.Valid;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;

/** API hồ sơ/vị trí phụ trách cho chính nhân viên đang đăng nhập. */
@RestController
@RequestMapping({ "/staff", "/api/v1/staff" })
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class StaffProfileController {

    IStaffService staffService;

    @PreAuthorize("hasRole('staff')")
    @PutMapping("/base-location")
    public ResponseEntity<ApiResponse> updateOwnBaseLocation(
            @AuthenticationPrincipal Jwt jwt,
            @RequestBody @Valid UpdateStaffBaseLocationRequest request) {
        String staffId = jwt.getClaimAsString("userId");
        UserResponse updated = staffService.updateOwnBaseLocation(staffId, request);
        return ResponseEntity.ok(ApiResponse.success("staff.location.update.success", updated));
    }
}
