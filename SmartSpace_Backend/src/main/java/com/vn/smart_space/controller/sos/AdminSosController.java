package com.vn.smart_space.controller.sos;

import java.time.LocalDate;

import org.springframework.format.annotation.DateTimeFormat;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import com.vn.smart_space.dto.ApiResponse;
import com.vn.smart_space.dto.request.sos.DirectLockSosOffenderRequest;
import com.vn.smart_space.dto.request.sos.ResolveSosRequest;
import com.vn.smart_space.dto.request.sos.WarnSosOffenderRequest;
import com.vn.smart_space.service.sos.ISosAnalyticsService;
import com.vn.smart_space.service.sos.ISosService;

import jakarta.validation.Valid;
import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;

/** Ban quản trị theo dõi, xác minh, thống kê và xử lý tín hiệu SOS. */
@RestController
@RequestMapping("/admin/sos")
@PreAuthorize("hasRole('admin')")
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class AdminSosController {

    ISosService sosService;
    ISosAnalyticsService sosAnalyticsService;

    /** status: open | resolved | unverified | all */
    @GetMapping
    public ResponseEntity<ApiResponse> list(@RequestParam(defaultValue = "open") String status,
            @RequestParam(defaultValue = "1") int page, @RequestParam(defaultValue = "20") int size) {
        return ResponseEntity.ok(ApiResponse.success("system.success", sosService.list(status, page, size)));
    }

    @GetMapping({ "/open-count", "/counts" })
    public ResponseEntity<ApiResponse> counts() {
        return ResponseEntity.ok(ApiResponse.success("system.success", sosService.counts()));
    }

    /** timeframe: 1W | 1M | 6M | 1Y | CUSTOM */
    @GetMapping("/statistics")
    public ResponseEntity<ApiResponse> statistics(
            @RequestParam(defaultValue = "1M") String timeframe,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate startDate,
            @RequestParam(required = false) @DateTimeFormat(iso = DateTimeFormat.ISO.DATE) LocalDate endDate) {
        return ResponseEntity.ok(ApiResponse.success("system.success",
                sosAnalyticsService.getStatistics(timeframe, startDate, endDate)));
    }

    @GetMapping("/offenders/{userId}")
    public ResponseEntity<ApiResponse> offenderDetail(@PathVariable String userId) {
        return ResponseEntity.ok(ApiResponse.success("system.success",
                sosAnalyticsService.getOffenderDetail(userId)));
    }

    @PostMapping("/offenders/{userId}/warn")
    public ResponseEntity<ApiResponse> warnOffender(
            @PathVariable String userId,
            @Valid @RequestBody(required = false) WarnSosOffenderRequest request,
            @AuthenticationPrincipal Jwt jwt) {
        return ResponseEntity.ok(ApiResponse.success("sos.warning.sent",
                sosAnalyticsService.warnOffender(adminId(jwt), userId, request)));
    }

    @PostMapping("/offenders/{userId}/direct-lock")
    public ResponseEntity<ApiResponse> directLockOffender(
            @PathVariable String userId,
            @Valid @RequestBody DirectLockSosOffenderRequest request,
            @AuthenticationPrincipal Jwt jwt) {
        sosAnalyticsService.directLockOffender(adminId(jwt), userId, request);
        return ResponseEntity.ok(ApiResponse.success("sos.direct_lock.success", null));
    }

    @GetMapping("/{id}")
    public ResponseEntity<ApiResponse> detail(@PathVariable String id) {
        return ResponseEntity.ok(ApiResponse.success("system.success", sosService.getDetail(id)));
    }

    @PostMapping("/{id}/acknowledge")
    public ResponseEntity<ApiResponse> acknowledge(@PathVariable String id, @AuthenticationPrincipal Jwt jwt) {
        return ResponseEntity.ok(ApiResponse.success("sos.acknowledged",
                sosService.acknowledge(adminId(jwt), id)));
    }

    @PostMapping("/{id}/resolve")
    public ResponseEntity<ApiResponse> resolve(@PathVariable String id,
            @Valid @RequestBody ResolveSosRequest request, @AuthenticationPrincipal Jwt jwt) {
        return ResponseEntity.ok(ApiResponse.success("sos.resolved",
                sosService.resolve(adminId(jwt), id, request)));
    }

    @PostMapping("/{id}/verify")
    public ResponseEntity<ApiResponse> verify(@PathVariable String id,
            @Valid @RequestBody ResolveSosRequest request, @AuthenticationPrincipal Jwt jwt) {
        return ResponseEntity.ok(ApiResponse.success("sos.verified",
                sosService.verify(adminId(jwt), id, request)));
    }

    private static String adminId(Jwt jwt) {
        return jwt.getClaimAsString("userId");
    }
}
