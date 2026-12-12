package com.vn.smart_space.dto.response.sos;

import java.time.LocalDate;
import java.time.LocalDateTime;
import java.util.List;

import com.fasterxml.jackson.annotation.JsonProperty;

import lombok.AccessLevel;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import lombok.experimental.FieldDefaults;

/** Thống kê SOS theo khoảng thời gian (R18 / R19 / R20). */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE)
public class SosStatisticsResponse {

    String timeframe;

    @JsonProperty("start_date")
    LocalDate startDate;

    @JsonProperty("end_date")
    LocalDate endDate;

    @JsonProperty("total_count")
    long totalCount;

    @JsonProperty("real_sos_count")
    long realSosCount;

    @JsonProperty("false_alarm_count")
    long falseAlarmCount;

    @JsonProperty("unverified_count")
    long unverifiedCount;

    List<Point> points;

    @JsonProperty("admin_workloads")
    List<AdminWorkload> adminWorkloads;

    @JsonProperty("false_alarm_offenders")
    List<OffenderSummary> falseAlarmOffenders;

    @JsonProperty("repeat_offenders_after_warning")
    List<OffenderSummary> repeatOffendersAfterWarning;

    @JsonProperty("frequent_real_sos_users")
    List<RealUserSummary> frequentRealSosUsers;

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    @FieldDefaults(level = AccessLevel.PRIVATE)
    public static class Point {
        String id;
        Double latitude;
        Double longitude;
        @JsonProperty("verification_status")
        String verificationStatus;
        String status;
        @JsonProperty("created_at")
        LocalDateTime createdAt;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    @FieldDefaults(level = AccessLevel.PRIVATE)
    public static class AdminWorkload {
        SosUserResponse admin;
        @JsonProperty("handled_count")
        long handledCount;
        @JsonProperty("real_sos_count")
        long realSosCount;
        @JsonProperty("false_alarm_count")
        long falseAlarmCount;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    @FieldDefaults(level = AccessLevel.PRIVATE)
    public static class OffenderSummary {
        SosUserResponse user;
        String email;
        @JsonProperty("user_status")
        String userStatus;
        @JsonProperty("false_alarm_count")
        long falseAlarmCount;
        @JsonProperty("warning_count")
        long warningCount;
        @JsonProperty("last_warned_at")
        LocalDateTime lastWarnedAt;
        @JsonProperty("false_alarms_after_warning")
        long falseAlarmsAfterWarning;
        @JsonProperty("is_repeat_offender")
        boolean repeatOffender;
        @JsonProperty("can_direct_lock")
        boolean canDirectLock;
    }

    @Data
    @Builder
    @NoArgsConstructor
    @AllArgsConstructor
    @FieldDefaults(level = AccessLevel.PRIVATE)
    public static class RealUserSummary {
        SosUserResponse user;
        String email;
        @JsonProperty("real_sos_count")
        long realSosCount;
        @JsonProperty("total_sos_count")
        long totalSosCount;
        @JsonProperty("last_sos_at")
        LocalDateTime lastSosAt;
    }
}
