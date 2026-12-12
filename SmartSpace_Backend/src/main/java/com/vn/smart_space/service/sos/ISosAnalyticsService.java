package com.vn.smart_space.service.sos;

import java.time.LocalDate;

import com.vn.smart_space.dto.request.sos.DirectLockSosOffenderRequest;
import com.vn.smart_space.dto.request.sos.WarnSosOffenderRequest;
import com.vn.smart_space.dto.response.sos.SosOffenderDetailResponse;
import com.vn.smart_space.dto.response.sos.SosStatisticsResponse;

public interface ISosAnalyticsService {

    /** Thống kê SOS theo timeframe (1W | 1M | 6M | 1Y | CUSTOM) hoặc startDate/endDate. */
    SosStatisticsResponse getStatistics(String timeframe, LocalDate startDate, LocalDate endDate);

    /** Chi tiết cư dân báo động SOS nhầm (lịch sử cảnh báo + các SOS báo nhầm + quyền khóa trực tiếp). */
    SosOffenderDetailResponse getOffenderDetail(String userId);

    /** Gửi email cảnh báo tới cư dân thường xuyên báo động SOS nhầm. */
    SosOffenderDetailResponse.WarningItem warnOffender(String adminId, String userId, WarnSosOffenderRequest request);

    /**
     * Khóa trực tiếp tài khoản cư dân tái phạm báo động SOS nhầm sau khi đã cảnh báo
     * (không qua nghị quyết biểu quyết của Hội đồng quản trị).
     */
    void directLockOffender(String adminId, String userId, DirectLockSosOffenderRequest request);
}
