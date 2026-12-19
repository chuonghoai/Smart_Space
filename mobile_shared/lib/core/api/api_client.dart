import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'api_response.dart';
import 'dio_client.dart';
import '../localization/locale_provider.dart';
import '../../l10n/generated/shared_localizations.dart';

class ApiClient {
  final Dio? _dio;

  ApiClient({Dio? dio}) : _dio = dio;

  Dio get _client => _dio ?? dioInstance;

  ApiResponse<T> _parseResponse<T>(
    Response<dynamic> response,
    T Function(dynamic)? decoder,
  ) {
    final rawData = response.data;
    if (rawData == null || (rawData is String && rawData.trim().isEmpty)) {
      final statusCode = response.statusCode ?? 0;
      final isSuccess = statusCode >= 200 && statusCode < 300;
      final l10n = lookupSharedLocalizations(localeProvider.locale);
      return ApiResponse<T>(
        success: isSuccess,
        message: isSuccess ? '' : l10n.genericError,
        data: null,
      );
    }

    if (rawData is Map<String, dynamic>) {
      return ApiResponse.fromJson(
        rawData,
        decoder ?? (json) => json as T,
      );
    }

    if (rawData is Map) {
      return ApiResponse.fromJson(
        Map<String, dynamic>.from(rawData),
        decoder ?? (json) => json as T,
      );
    }

    final l10n = lookupSharedLocalizations(localeProvider.locale);
    return ApiResponse<T>(
      success: false,
      message: l10n.genericError,
      data: null,
    );
  }

  String _handleDioError(DioException e) {
    debugPrint('╔══════════════════════════════════════');
    debugPrint('║ DIO EXCEPTION DETAILS');
    debugPrint('╠══════════════════════════════════════');
    debugPrint('║ TYPE: ${e.type}');
    debugPrint('║ MESSAGE: ${e.message}');
    debugPrint('║ URI: ${e.requestOptions.uri}');
    debugPrint('║ METHOD: ${e.requestOptions.method}');
    debugPrint('║ HEADERS: ${e.requestOptions.headers}');
    debugPrint('║ DATA: ${e.requestOptions.data}');
    debugPrint('║ RESPONSE STATUS: ${e.response?.statusCode}');
    debugPrint('║ RESPONSE DATA: ${e.response?.data}');
    debugPrint('║ ORIGINAL ERROR: ${e.error}');
    debugPrint('║ ORIGINAL ERROR TYPE: ${e.error?.runtimeType}');
    debugPrint('║ STACKTRACE: ${e.stackTrace}');
    debugPrint('╚══════════════════════════════════════');

    final l10n = lookupSharedLocalizations(localeProvider.locale);

    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.sendTimeout) {
      return l10n.connectionTimeoutError;
    } else if (e.type == DioExceptionType.connectionError) {
      return l10n.noInternetError;
    }
    
    if (e.response?.data != null && e.response?.data is Map) {
      final data = e.response!.data as Map;
      if (data['message'] != null) {
        return data['message'].toString();
      }
    }
    return e.message ?? l10n.genericError;
  }

  Future<ApiResponse<T>> get<T>(
    String url, {
    Options? options,
    Map<String, dynamic>? queryParameters,
    T Function(dynamic)? decoder,
  }) async {
    try {
      final response = await _client.get<dynamic>(
        url,
        options: options,
        queryParameters: queryParameters,
      );
      return _parseResponse<T>(response, decoder);
    } on DioException catch (e) {
      return ApiResponse<T>(
        success: false,
        message: _handleDioError(e),
        data: null,
      );
    } catch (e, stackTrace) {
      debugPrint('╔══ NON-DIO ERROR ══════════════════');
      debugPrint('║ ERROR: $e');
      debugPrint('║ TYPE: ${e.runtimeType}');
      debugPrint('║ STACKTRACE: $stackTrace');
      debugPrint('╚══════════════════════════════════════');
      return ApiResponse<T>(
        success: false,
        message: e.toString(),
        data: null,
      );
    }
  }

  Future<ApiResponse<T>> post<T>(
    String url, {
    dynamic data,
    Options? options,
    T Function(dynamic)? decoder,
  }) async {
    try {
      final response = await _client.post<dynamic>(
        url,
        data: data,
        options: options,
      );
      return _parseResponse<T>(response, decoder);
    } on DioException catch (e) {
      return ApiResponse<T>(
        success: false,
        message: _handleDioError(e),
        data: null,
      );
    } catch (e, stackTrace) {
      debugPrint('╔══ NON-DIO ERROR ══════════════════');
      debugPrint('║ ERROR: $e');
      debugPrint('║ TYPE: ${e.runtimeType}');
      debugPrint('║ STACKTRACE: $stackTrace');
      debugPrint('╚══════════════════════════════════════');
      return ApiResponse<T>(
        success: false,
        message: e.toString(),
        data: null,
      );
    }
  }

  Future<ApiResponse<T>> put<T>(
    String url, {
    dynamic data,
    Options? options,
    T Function(dynamic)? decoder,
  }) async {
    try {
      final response = await _client.put<dynamic>(
        url,
        data: data,
        options: options,
      );
      return _parseResponse<T>(response, decoder);
    } on DioException catch (e) {
      return ApiResponse<T>(
        success: false,
        message: _handleDioError(e),
        data: null,
      );
    } catch (e, stackTrace) {
      debugPrint('╔══ NON-DIO ERROR ══════════════════');
      debugPrint('║ ERROR: $e');
      debugPrint('║ TYPE: ${e.runtimeType}');
      debugPrint('║ STACKTRACE: $stackTrace');
      debugPrint('╚══════════════════════════════════════');
      return ApiResponse<T>(
        success: false,
        message: e.toString(),
        data: null,
      );
    }
  }

  Future<ApiResponse<T>> patch<T>(
    String url, {
    dynamic data,
    Options? options,
    T Function(dynamic)? decoder,
  }) async {
    try {
      final response = await _client.patch<dynamic>(
        url,
        data: data,
        options: options,
      );
      return _parseResponse<T>(response, decoder);
    } on DioException catch (e) {
      return ApiResponse<T>(
        success: false,
        message: _handleDioError(e),
        data: null,
      );
    } catch (e, stackTrace) {
      debugPrint('╔══ NON-DIO ERROR ══════════════════');
      debugPrint('║ ERROR: $e');
      debugPrint('║ TYPE: ${e.runtimeType}');
      debugPrint('║ STACKTRACE: $stackTrace');
      debugPrint('╚══════════════════════════════════════');
      return ApiResponse<T>(
        success: false,
        message: e.toString(),
        data: null,
      );
    }
  }

  Future<ApiResponse<T>> delete<T>(
    String url, {
    Options? options,
    Map<String, dynamic>? queryParameters,
    T Function(dynamic)? decoder,
  }) async {
    try {
      final response = await _client.delete<dynamic>(
        url,
        options: options,
        queryParameters: queryParameters,
      );
      return _parseResponse<T>(response, decoder);
    } on DioException catch (e) {
      return ApiResponse<T>(
        success: false,
        message: _handleDioError(e),
        data: null,
      );
    } catch (e, stackTrace) {
      debugPrint('╔══ NON-DIO ERROR ══════════════════');
      debugPrint('║ ERROR: $e');
      debugPrint('║ TYPE: ${e.runtimeType}');
      debugPrint('║ STACKTRACE: $stackTrace');
      debugPrint('╚══════════════════════════════════════');
      return ApiResponse<T>(
        success: false,
        message: e.toString(),
        data: null,
      );
    }
  }
}

final apiClient = ApiClient();
