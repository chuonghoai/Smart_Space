package com.vn.smart_space.dto.request.sos;

import jakarta.validation.constraints.NotBlank;
import jakarta.validation.constraints.Size;
import lombok.AccessLevel;
import lombok.AllArgsConstructor;
import lombok.Builder;
import lombok.Data;
import lombok.NoArgsConstructor;
import lombok.experimental.FieldDefaults;

/** Admin khóa trực tiếp tài khoản cư dân tái phạm báo động SOS nhầm sau khi đã cảnh báo. */
@Data
@Builder
@NoArgsConstructor
@AllArgsConstructor
@FieldDefaults(level = AccessLevel.PRIVATE)
public class DirectLockSosOffenderRequest {

    @NotBlank(message = "{sos.direct_lock.reason.required}")
    @Size(min = 10, max = 2000, message = "{sos.direct_lock.reason.length}")
    String reason;
}
