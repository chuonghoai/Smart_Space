package com.vn.smart_space.exception;

import lombok.Getter;

@Getter
public class TooManyRequestsException extends RuntimeException {
    private final long retryAfterSeconds;
    private final Object[] args;

    public TooManyRequestsException(String message) {
        this(message, 60L);
    }

    public TooManyRequestsException(String message, long retryAfterSeconds, Object... args) {
        super(message);
        this.retryAfterSeconds = Math.max(1L, retryAfterSeconds);
        this.args = args;
    }
}
