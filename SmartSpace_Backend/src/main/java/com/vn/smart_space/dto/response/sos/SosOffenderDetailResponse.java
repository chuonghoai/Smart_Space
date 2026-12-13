package com.vn.smart_space.dto.response.sos;

import java.time.LocalDateTime;
import java.util.List;

import com.fasterxml.jackson.annotation.JsonProperty;

import lombok.AccessLevel;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import lombok.experimental.FieldDefaults;

/** Chi tiết cư dân thường xuyên báo động SOS nhầm (R19). */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE)
public class SosOffenderDetailResponse {

    SosUserResponse user;

    String email;

    @JsonProperty("user_status")
    String userStatus;

    @JsonProperty("total_false_alarms")
    long totalFalseAlarms;

    @JsonProperty("warning_count")
    long warningCount;

    @JsonProperty("first_warned_at")
    LocalDateTime firstWarnedAt;

    @JsonProperty("last_warned_at")
    LocalDateTime lastWarnedAt;

    @JsonProperty("false_alarms_after_warning")
    long falseAlarmsAfterWarning;

    @JsonProperty("is_repeat_offender")
    boolean repeatOffender;

    @JsonProperty("can_direct_lock")
    boolean canDirectLock;

    List<WarningItem> warnings;

    @JsonProperty("false_alarm_alerts")
    List<SosAlertResponse> falseAlarmAlerts;

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    @FieldDefaults(level = AccessLevel.PRIVATE)
    public static class WarningItem {
        String id;
        @JsonProperty("sent_by")
        SosUserResponse sentBy;
        String note;
        @JsonProperty("false_alarm_count_at_warning")
        int falseAlarmCountAtWarning;
        @JsonProperty("sent_at")
        LocalDateTime sentAt;
    }
}
