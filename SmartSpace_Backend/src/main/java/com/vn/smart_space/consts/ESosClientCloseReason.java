package com.vn.smart_space.consts;

/** Lý do cư dân tự kết thúc tín hiệu SOS. */
public enum ESosClientCloseReason {
    /** Cư dân đã an toàn. */
    NOW_SAFE,
    /** Cư dân báo động nhầm. */
    FALSE_ALARM,
    /** Lý do khác (kèm mô tả chi tiết). */
    OTHER;

    /** Parse linh hoạt từ request (chấp nhận cả alias SAFE_BY_USER). */
    public static ESosClientCloseReason fromApi(String value) {
        if (value == null || value.isBlank()) {
            return NOW_SAFE;
        }
        String normalized = value.trim().toUpperCase();
        if ("SAFE_BY_USER".equals(normalized)) {
            return NOW_SAFE;
        }
        for (ESosClientCloseReason reason : values()) {
            if (reason.name().equals(normalized)) {
                return reason;
            }
        }
        return null;
    }
}
