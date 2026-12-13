package com.vn.smart_space.dto.request.sos;

import jakarta.validation.constraints.Size;
import lombok.AccessLevel;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import lombok.experimental.FieldDefaults;

/** Admin gửi email cảnh báo cho cư dân thường xuyên báo động SOS nhầm. */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE)
public class WarnSosOffenderRequest {

    @Size(max = 1000, message = "{sos.warning.note.too_long}")
    String note;
}
