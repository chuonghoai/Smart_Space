package com.vn.smart_space.consts;

/** Trạng thái xác minh bắt buộc của Ban quản trị cho mọi tín hiệu SOS. */
public enum ESosVerificationStatus {
    /** Chưa được admin xác minh (bao gồm SOS đang mở hoặc SOS cư dân tự đóng). */
    UNVERIFIED,
    /** Admin xác nhận là SOS thật đã được xử lý. */
    REAL_SOS,
    /** Admin xác nhận là SOS báo động nhầm. */
    FALSE_ALARM
}
