import 'dart:async';
import 'dart:developer';
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:mobile_shared/core/auth/token_storage.dart';
import 'package:mobile_shared/core/auth/user_storage_service.dart';
import 'package:mobile_shared/features/auth/services/auth_service.dart';
import 'package:mobile_shared/core/api/dio_client.dart';

class ErrorInterceptor extends Interceptor {
  static final StreamController<String> unauthenticatedStream =
      StreamController<String>.broadcast();

  static bool _isHandlingUnauthenticated = false;

  final AuthService? _authServiceOverride;
  final Dio? _dioOverride;

  ErrorInterceptor({
    AuthService? authServiceOverride,
    Dio? dioOverride,
  })  : _authServiceOverride = authServiceOverride,
        _dioOverride = dioOverride;

  AuthService get _authService => _authServiceOverride ?? authService;
  Dio get _dio => _dioOverride ?? dioInstance;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final status = err.response?.statusCode;
    final requestUrl = err.requestOptions.path;

    if (status == 401 &&
        !requestUrl.contains('/auth/login') &&
        !requestUrl.contains('/auth/refresh-token') &&
        !requestUrl.contains('/auth/logout') &&
        !(requestUrl.contains('/devices/fcm-token') &&
            err.requestOptions.method.toUpperCase() == 'DELETE') &&
        err.requestOptions.extra['isRetry'] != true) {
      final data = err.requestOptions.data;
      final isFinalizedFormData = data is FormData && data.isFinalized;

      final failedAuthHeader =
          err.requestOptions.headers['Authorization']?.toString();
      if (!AuthService.isRefreshing &&
          failedAuthHeader != null &&
          failedAuthHeader.isNotEmpty) {
        String? currentAccessToken;
        try {
          currentAccessToken = await TokenStorage.getAccessToken();
        } catch (_) {}
        if (currentAccessToken != null &&
            currentAccessToken.isNotEmpty &&
            'Bearer $currentAccessToken' != failedAuthHeader) {
          if (isFinalizedFormData) {
            return handler.next(err);
          }
          try {
            err.requestOptions.headers['Authorization'] =
                'Bearer $currentAccessToken';
            err.requestOptions.extra['isRetry'] = true;
            final response = await _dio.fetch(err.requestOptions);
            return handler.resolve(response);
          } on DioException catch (retryErr) {
            return handler.next(retryErr);
          } catch (_) {
            return handler.next(err);
          }
        }
      }

      String? refreshToken;
      try {
        refreshToken = await TokenStorage.getRefreshToken();
      } catch (_) {
        refreshToken = null;
      }

      String reason = 'unauthorized';
      if (refreshToken != null && refreshToken.isNotEmpty) {
        final refreshTokenSuccess = await _authService.refreshToken(refreshToken);

        if (refreshTokenSuccess) {
          if (isFinalizedFormData) {
            return handler.next(err);
          }
          try {
            final newAccessToken = await TokenStorage.getAccessToken();
            err.requestOptions.headers['Authorization'] =
                'Bearer $newAccessToken';
            err.requestOptions.extra['isRetry'] = true;
            final response = await _dio.fetch(err.requestOptions);
            debugPrint("Refreshed token success");
            return handler.resolve(response);
          } on DioException catch (retryErr) {
            return handler.next(retryErr);
          } catch (_) {
            return handler.next(err);
          }
        }

        reason = 'expired';
      }

      if (!_isHandlingUnauthenticated) {
        _isHandlingUnauthenticated = true;
        try {
          try {
            await _authService.logout();
          } catch (_) {
            await TokenStorage.clearAuth();
            await userStorageService.clear();
          }
          unauthenticatedStream.add(reason);
        } finally {
          _isHandlingUnauthenticated = false;
        }
      }
      return handler.next(err);
    }

    if (status == 403) {
      log('Forbidden');
    }

    if (status == 500) {
      log('Server error');
    }

    super.onError(err, handler);
  }
}
