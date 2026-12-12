package com.vn.smart_space.dto.request.notification;

import java.util.Map;

import lombok.Builder;

@Builder
public record NotificationRequest(
        String title,
        String body,
        Map<String, String> data,
        boolean highPriority,
        boolean androidDataOnly,
        String androidChannelId) {

    /** Constructor 3 tham số tương thích ngược cho các luồng thông báo thông thường. */
    public NotificationRequest(String title, String body, Map<String, String> data) {
        this(title, body, data, false, false, null);
    }
}
