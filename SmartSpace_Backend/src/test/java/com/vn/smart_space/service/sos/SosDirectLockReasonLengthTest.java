package com.vn.smart_space.service.sos;

import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import org.junit.jupiter.api.AfterAll;
import org.junit.jupiter.api.BeforeAll;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

import com.vn.smart_space.dto.request.sos.DirectLockSosOffenderRequest;

import jakarta.validation.Validation;
import jakarta.validation.Validator;
import jakarta.validation.ValidatorFactory;

/** Giới hạn độ dài lý do khi khóa trực tiếp tài khoản vi phạm SOS (US-20). */
class SosDirectLockReasonLengthTest {

    private static ValidatorFactory factory;
    private static Validator validator;

    @BeforeAll
    static void setUp() {
        factory = Validation.buildDefaultValidatorFactory();
        validator = factory.getValidator();
    }

    @AfterAll
    static void tearDown() {
        factory.close();
    }

    private static boolean invalid(String reason) {
        return !validator.validate(DirectLockSosOffenderRequest.builder().reason(reason).build()).isEmpty();
    }

    // Test Case ID: SMP-587
    // Description: Lý do khóa trực tiếp tài khoản vi phạm SOS chỉ hợp lệ khi dài 10–2000 ký tự (kiểm tại biên 9, 10, 2000, 2001) và không được để trống.
    @Test
    @DisplayName("DirectLockSosOffenderRequest chỉ chấp nhận lý do 10–2000 ký tự tại các giá trị biên")
    void reasonLengthBoundaries() {
        assertTrue(invalid(null));
        assertTrue(invalid("a".repeat(9)));
        assertFalse(invalid("a".repeat(10)));
        assertFalse(invalid("a".repeat(2000)));
        assertTrue(invalid("a".repeat(2001)));
    }
}
