package com.vn.smart_space.controller.report;

import java.util.Locale;
import java.util.Map;

import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.security.oauth2.jwt.Jwt;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PatchMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import com.vn.smart_space.dto.ApiResponse;
import com.vn.smart_space.dto.request.admin.ReportAssignRequest;
import com.vn.smart_space.dto.request.report.AssignReportCategoryRequest;
import com.vn.smart_space.service.report.IReportService;
import com.vn.smart_space.dto.response.report.ReportDensityStatusResponse;
import com.vn.smart_space.service.report.IReportDensityService;

import jakarta.validation.Valid;

import lombok.AccessLevel;
import lombok.RequiredArgsConstructor;
import lombok.experimental.FieldDefaults;

@RestController
@RequestMapping("/admin/reports")
@RequiredArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE, makeFinal = true)
public class AdminReportController {

    IReportService reportService;
    IReportDensityService reportDensityService;

    @PostMapping("/density/recalculate")
    @PreAuthorize("hasRole('admin')")
    public ResponseEntity<ApiResponse> triggerDensityRecalculation(
            @RequestParam(defaultValue = "true") boolean async,
            @RequestParam(required = false) String timeframe) {
        ReportDensityStatusResponse response = reportDensityService.triggerFullRecalculation(async, timeframe);
        return ResponseEntity.ok(ApiResponse.success("system.success", response));
    }

    @GetMapping("/density/status")
    @PreAuthorize("hasRole('admin')")
    public ResponseEntity<ApiResponse> getDensityStatus(
            @RequestParam(required = false, defaultValue = "all") String timeframe) {
        ReportDensityStatusResponse response = reportDensityService.getStatus(timeframe);
        return ResponseEntity.ok(ApiResponse.success("system.success", response));
    }

    @GetMapping("/recent")
    @PreAuthorize("hasRole('admin')")
    public ResponseEntity<ApiResponse> getRecentReports(
            @RequestParam(defaultValue = "all") String tab,
            @RequestParam(defaultValue = "6") int limit) {
        return ResponseEntity
                .ok(ApiResponse.success("system.success", reportService.getAdminRecentReports(tab, limit)));
    }

    @GetMapping("/unsatisfactory")
    @PreAuthorize("hasRole('admin')")
    public ResponseEntity<ApiResponse> getUnsatisfactoryReports(
            @RequestParam(defaultValue = "pending") String tab) {
        return ResponseEntity
                .ok(ApiResponse.success("system.success", reportService.getUnsatisfactoryReports(tab)));
    }

    @PostMapping("/{id}/assign")
    @PreAuthorize("hasRole('admin')")
    public ResponseEntity<ApiResponse> assignReport(
            @PathVariable String id,
            @RequestBody ReportAssignRequest request,
            @AuthenticationPrincipal Jwt jwt) {
        String adminId = jwt != null ? jwt.getClaimAsString("userId") : null;
        return ResponseEntity
                .ok(ApiResponse.success("report.assign.success", reportService.assignReport(id, request, adminId)));
    }

    @GetMapping("/{id}/recommendations")
    @PreAuthorize("hasRole('admin')")
    public ResponseEntity<ApiResponse> getReportRecommendations(
            @PathVariable String id,
            @RequestParam(defaultValue = "3") int limit,
            Locale locale) {
        return ResponseEntity.ok(
                ApiResponse.success("system.success", reportService.getReportRecommendations(id, limit, locale)));
    }

    @PostMapping("/{id}/auto-assign")
    @PreAuthorize("hasRole('admin')")
    public ResponseEntity<ApiResponse> autoAssignReport(
            @PathVariable String id,
            @AuthenticationPrincipal Jwt jwt) {
        String adminId = jwt != null ? jwt.getClaimAsString("userId") : null;
        return ResponseEntity.ok(
                ApiResponse.success("auto_assign.trigger.success", reportService.autoAssignReport(id, adminId)));
    }

    @PatchMapping("/{id}/category")
    @PreAuthorize("hasRole('admin')")
    public ResponseEntity<ApiResponse> assignReportCategory(
            @PathVariable String id,
            @Valid @RequestBody AssignReportCategoryRequest request,
            @AuthenticationPrincipal Jwt jwt) {
        String adminId = jwt != null ? jwt.getClaimAsString("userId") : null;
        return ResponseEntity.ok(ApiResponse.success("report.category.assign.success",
                reportService.assignCategoryToPendingReport(id, request.getCategoryId(), adminId)));
    }

    @GetMapping("/statistics")
    @PreAuthorize("hasRole('admin')")
    public ResponseEntity<ApiResponse> getReportStatistics() {
        return ResponseEntity.ok(ApiResponse.success("system.success", reportService.getReportStatistics()));
    }

    @GetMapping("/trend")
    @PreAuthorize("hasRole('admin')")
    public ResponseEntity<ApiResponse> getReportTrend(
            @RequestParam(defaultValue = "daily") String period) {
        return ResponseEntity.ok(ApiResponse.success("system.success", reportService.getReportTrend(period)));
    }

    // Get List Report + Filter
    @GetMapping("")
    @PreAuthorize("hasRole('admin')")
    public ResponseEntity<ApiResponse> getReportList(
            @RequestParam(defaultValue = "1") int page,
            @RequestParam(defaultValue = "10") int size,
            @RequestParam(required = false) String status,
            @RequestParam(required = false) String severity,
            @RequestParam(required = false) String assigneeId,
            @RequestParam(required = false) String from,
            @RequestParam(required = false) String to,
            @RequestParam(required = false) String search,
            @RequestParam(required = false) Boolean overdue,
            @RequestParam(defaultValue = "false") boolean excludeRehandling,
            @RequestParam(required = false) Boolean atRisk,
            @RequestParam(required = false) Boolean bottleneck) {

        return ResponseEntity.ok(ApiResponse.success("system.success",
                reportService.getAdminReportList(page, size, status, severity, assigneeId, from, to, search,
                        overdue, excludeRehandling, atRisk, bottleneck)));
    }

    @GetMapping("/spatial-analytics")
    @PreAuthorize("hasRole('admin')")
    public ResponseEntity<ApiResponse> getSpatialAnalytics(
            @RequestParam(defaultValue = "10") int limit) {
        return ResponseEntity.ok(ApiResponse.success("system.success",
                reportService.getSpatialAnalytics(limit)));
    }

    // Update Status Report For Kanban & Detail (supports optional reject reason)
    @PatchMapping("/{id}/status")
    @PreAuthorize("hasRole('admin')")
    public ResponseEntity<ApiResponse> updateStatus(
            @PathVariable String id,
            @RequestBody Map<String, String> body,
            @AuthenticationPrincipal Jwt jwt) {
        String adminId = jwt != null ? jwt.getClaimAsString("userId") : null;
        return ResponseEntity.ok(ApiResponse.success("system.success",
                reportService.updateReportStatus(id, body.get("status"), body.get("reason"), adminId)));
    }

    @GetMapping("/map")
    @PreAuthorize("hasRole('admin')")
    public ResponseEntity<ApiResponse> getMapReports(
            @RequestParam(required = false) String status,
            @RequestParam(required = false) String severity,
            @RequestParam(required = false) String assigneeId,
            @RequestParam(required = false) String from,
            @RequestParam(required = false) String to,
            @RequestParam(required = false) String timeframe,
            @RequestParam(required = false) Double minLat,
            @RequestParam(required = false) Double maxLat,
            @RequestParam(required = false) Double minLng,
            @RequestParam(required = false) Double maxLng,
            @RequestParam(defaultValue = "500") int limit) {
        return ResponseEntity.ok(ApiResponse.success("system.success",
                reportService.getAdminMapReports(status, severity, assigneeId, from, to, timeframe,
                        minLat, maxLat, minLng, maxLng, limit)));
    }
}
