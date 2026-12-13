package com.vn.smart_space.dto.request.sos;

import com.fasterxml.jackson.annotation.JsonProperty;

import jakarta.validation.constraints.Size;
import lombok.AccessLevel;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import lombok.experimental.FieldDefaults;

/** Cư dân tự kết thúc SOS kèm lý do (tùy chọn để tương thích ngược). */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE)
public class CloseSosRequest {

    /** NOW_SAFE | FALSE_ALARM | OTHER (mặc định NOW_SAFE nếu bỏ trống). */
    @JsonProperty("reason_type")
    String reasonType;

    @JsonProperty("reason_note")
    @Size(max = 500, message = "{sos.note.too_long}")
    String reasonNote;
}
