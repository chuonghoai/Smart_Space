package com.vn.smart_space.dto.response.sos;

import com.fasterxml.jackson.annotation.JsonProperty;

import lombok.AccessLevel;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import lombok.experimental.FieldDefaults;

/** Bộ đếm nhanh cho màn hình chính & thanh điều hướng Admin. */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE)
public class SosCountsResponse {

    /** Tương thích ngược với GET /admin/sos/open-count cũ (= open_count). */
    long count;

    @JsonProperty("open_count")
    long openCount;

    @JsonProperty("unverified_count")
    long unverifiedCount;

    @JsonProperty("repeat_offender_count")
    long repeatOffenderCount;
}
