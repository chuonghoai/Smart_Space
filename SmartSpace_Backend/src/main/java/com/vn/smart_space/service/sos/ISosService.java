package com.vn.smart_space.service.sos;

import com.vn.smart_space.dto.PageResponse;
import com.vn.smart_space.dto.request.sos.CloseSosRequest;
import com.vn.smart_space.dto.request.sos.ResolveSosRequest;
import com.vn.smart_space.dto.request.sos.SosLocationRequest;
import com.vn.smart_space.dto.request.sos.StartSosRequest;
import com.vn.smart_space.dto.response.sos.SosAlertResponse;
import com.vn.smart_space.dto.response.sos.SosCountsResponse;

public interface ISosService {

    // Cư dân

    /** Tạo SOS; nếu đang có SOS mở thì cập nhật vị trí và trả lại chính nó (không báo lại). */
    SosAlertResponse start(String userId, StartSosRequest request);

    /** SOS đang mở của người dùng, hoặc null. */
    SosAlertResponse getActive(String userId);

    /** Lịch sử SOS của chính cư dân (phân trang, lọc open | resolved | all). */
    PageResponse<SosAlertResponse> getMyHistory(String userId, String status, int page, int size);

    SosAlertResponse updateLocation(String userId, String sosId, SosLocationRequest request);

    SosAlertResponse markSafe(String userId, String sosId, CloseSosRequest request);

    /** Người gửi hoặc liên hệ khẩn cấp có tài khoản đã đồng ý mới xem được. */
    SosAlertResponse getForViewer(String viewerId, String sosId);

    // Admin

    /** status: open | resolved | unverified | all */
    PageResponse<SosAlertResponse> list(String status, int page, int size);

    SosCountsResponse counts();

    SosAlertResponse getDetail(String sosId);

    SosAlertResponse acknowledge(String adminId, String sosId);

    SosAlertResponse resolve(String adminId, String sosId, ResolveSosRequest request);

    /** Admin bổ sung xác minh (thật / báo nhầm) cho SOS mà cư dân đã tự đóng. */
    SosAlertResponse verify(String adminId, String sosId, ResolveSosRequest request);
}
