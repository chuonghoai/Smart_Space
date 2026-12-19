package com.vn.smart_space.exception;

import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.http.converter.HttpMessageNotReadableException;
import org.springframework.security.access.AccessDeniedException;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.ResponseStatus;
import org.springframework.web.bind.annotation.RestControllerAdvice;
import org.springframework.web.context.request.WebRequest;
import org.springframework.web.method.annotation.MethodArgumentTypeMismatchException;

import com.vn.smart_space.dto.ApiResponse;

import com.vn.smart_space.service.i18n.MessageService;

import jakarta.validation.ConstraintViolationException;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;

@RestControllerAdvice
@Slf4j
@RequiredArgsConstructor
public class GlobalExceptionHandler {

    private final MessageService messageService;
    @ExceptionHandler({ MethodArgumentNotValidException.class,
            ConstraintViolationException.class })
    @ResponseStatus(HttpStatus.BAD_REQUEST)
    public ApiResponse handleValidationException(Exception e, WebRequest request) {
        ApiResponse errorResponse = new ApiResponse();

        // Xu ly message lỗi để trả về client
        String message = e.getMessage();
        if (e instanceof MethodArgumentNotValidException) {
            int start = message.lastIndexOf("[");
            int end = message.lastIndexOf("]");
            message = message.substring(start + 1, end - 1);
            errorResponse.setMessage(message);

        } else if (e instanceof ConstraintViolationException) {
            int start = message.lastIndexOf(":");
            message = message.substring(start + 1).trim();
            errorResponse.setMessage(message);
        }
        return errorResponse;

    }

    @ExceptionHandler(HttpMessageNotReadableException.class)
    @ResponseStatus(HttpStatus.BAD_REQUEST)
    public ApiResponse handleHttpMessageNotReadableException(HttpMessageNotReadableException e, WebRequest request) {
        log.warn("Malformed JSON or unreadable HTTP message: {}", e.getMessage());
        return ApiResponse.builder()
                .success(false)
                .message(messageService.get("validation.request_body_invalid", "Dữ liệu yêu cầu không hợp lệ!"))
                .build();
    }

    @ExceptionHandler({ MethodArgumentTypeMismatchException.class })
    @ResponseStatus(HttpStatus.INTERNAL_SERVER_ERROR)
    public ApiResponse handleInternalServerErrorException(Exception e, WebRequest request) {
        ApiResponse errorResponse = new ApiResponse();

        if (e instanceof MethodArgumentTypeMismatchException) {
            String message = e.getMessage();
            int start = message.lastIndexOf("Failed to convert value of type");
            if (start != -1) {
                message = message.substring(start);
                errorResponse.setMessage(message);
            } else {
                errorResponse.setMessage("Internal Server Error");
            }
        } else {
            errorResponse.setMessage("Internal Server Error");
        }
        return errorResponse;

    }

    // Lỗi 404: Tài nguyên không tồn tại
    @ExceptionHandler(ResourceNotFoundException.class)
    public ResponseEntity<ApiResponse> handleResourceNotFound(ResourceNotFoundException e) {
        return ResponseEntity.status(HttpStatus.NOT_FOUND)
                .body(ApiResponse.builder()
                        .success(false)
                        .message(messageService.get(e.getMessage()))
                        .build());
    }

    // Lỗi 400: Dữ liệu khách gửi lên sai định dạng
    @ExceptionHandler(BadRequestException.class)
    public ResponseEntity<ApiResponse> handleBadRequest(BadRequestException e) {
        String translated = (e.getArgs() != null && e.getArgs().length > 0)
                ? messageService.get(e.getMessage(), e.getArgs())
                : messageService.get(e.getMessage());
        return ResponseEntity.status(HttpStatus.BAD_REQUEST)
                .body(ApiResponse.builder()
                        .success(false)
                        .message(translated)
                        .build());
    }

    // Lỗi 409: Xung đột trạng thái tài nguyên (vd. SOS đã có admin khác tiếp nhận)
    @ExceptionHandler(ConflictException.class)
    public ResponseEntity<ApiResponse> handleConflict(ConflictException e) {
        String translated = (e.getArgs() != null && e.getArgs().length > 0)
                ? messageService.get(e.getMessage(), e.getArgs())
                : messageService.get(e.getMessage());
        return ResponseEntity.status(HttpStatus.CONFLICT)
                .body(ApiResponse.builder()
                        .success(false)
                        .message(translated)
                        .build());
    }

    // Lỗi 401: Chưa xác thực hoặc token không hợp lệ
    @ExceptionHandler(UnauthorizedException.class)
    public ResponseEntity<ApiResponse> handleUnauthorized(UnauthorizedException e) {
        return ResponseEntity.status(HttpStatus.UNAUTHORIZED)
                .body(ApiResponse.builder()
                        .success(false)
                        .message(messageService.get(e.getMessage()))
                        .build());
    }

    // Lỗi 429: Vượt giới hạn tần suất / brute-force
    @ExceptionHandler(TooManyRequestsException.class)
    public ResponseEntity<ApiResponse> handleTooManyRequests(TooManyRequestsException e) {
        String translated = (e.getArgs() != null && e.getArgs().length > 0)
                ? messageService.get(e.getMessage(), e.getArgs())
                : messageService.get(e.getMessage());
        return ResponseEntity.status(HttpStatus.TOO_MANY_REQUESTS)
                .header("Retry-After", String.valueOf(e.getRetryAfterSeconds()))
                .body(ApiResponse.builder()
                        .success(false)
                        .message(translated)
                        .build());
    }

    // Lỗi 403: Không có quyền truy cập
    @ExceptionHandler(AccessDeniedException.class)
    public ResponseEntity<ApiResponse> handleAccessDenied(AccessDeniedException e) {
        return ResponseEntity.status(HttpStatus.FORBIDDEN)
                .body(ApiResponse.builder()
                        .success(false)
                        .message(messageService.get("auth.forbidden", "Bạn không có quyền thực hiện thao tác này!"))
                        .build());
    }

    // Lỗi 500: Bắt tất cả lỗi chưa được xử lý
    @ExceptionHandler(Exception.class)
    public ResponseEntity<ApiResponse> handleGenericException(Exception e) {
        log.error("Internal Server Error: ", e);
        return ResponseEntity.status(HttpStatus.INTERNAL_SERVER_ERROR)
                .body(ApiResponse.builder()
                        .success(false)
                        .message(messageService.get("system.internal_error", "Hệ thống đang bận, vui lòng thử lại sau!"))
                        .build());
    }
}