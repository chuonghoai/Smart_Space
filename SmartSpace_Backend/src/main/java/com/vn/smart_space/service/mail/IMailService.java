package com.vn.smart_space.service.mail;

public interface IMailService {

    void sendOtpEmail(String toEmail, String otp);

    /**
     * Gửi email HTML chào mừng kèm thông tin đăng nhập cho nhân viên mới.
     *
     * @param positionName tên chức vụ, null/rỗng → không hiển thị
     * @param language     "vi" | "en" (mặc định vi)
     */
    void sendStaffCredentialsEmail(String toEmail, String fullName, String rawPassword,
            String positionName, String language);

    /**
     * Gửi email HTML thông tin đăng nhập cho quản trị viên mới (Admin Portal).
     *
     * @param language "vi" | "en" (mặc định vi)
     */
    void sendAdminCredentialsEmail(String toEmail, String fullName, String rawPassword, String language);

    /**
     * Báo cho người dùng biết tài khoản đã bị khóa theo biểu quyết của Hội đồng quản trị.
     * Chỉ kèm lý do, KHÔNG kèm bằng chứng (có thể chứa thông tin của người khác).
     *
     * @param language "vi" | "en" (mặc định vi)
     */
    void sendAccountLockedEmail(String toEmail, String fullName, String reason, String language);

    /**
     * Báo cho người dùng biết tài khoản đã bị quản trị viên khóa trực tiếp do tái phạm báo động SOS nhầm
     * sau khi đã nhận cảnh báo (không qua nghị quyết Hội đồng quản trị).
     *
     * @param language "vi" | "en" (mặc định vi)
     */
    void sendAccountLockedDirectlyEmail(String toEmail, String fullName, String reason, String language);

    /**
     * Gửi email cảnh báo cho cư dân có nhiều lần báo động SOS nhầm.
     *
     * @param falseAlarmCount tổng số lần báo động SOS nhầm đã được xác minh
     * @param note            ghi chú riêng từ quản trị viên (tùy chọn)
     * @param language        "vi" | "en" (mặc định vi)
     */
    void sendSosFalseAlarmWarningEmail(String toEmail, String fullName, long falseAlarmCount,
            String note, String language);

}
