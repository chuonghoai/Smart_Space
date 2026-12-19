import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shared/core/api/api_client.dart';
import 'package:mobile_shared/core/notification/firebase_service.dart';

class _StubAdapter implements HttpClientAdapter {
  final ResponseBody Function(RequestOptions options) handler;

  _StubAdapter(this.handler);

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    return handler(options);
  }
}

void main() {
  group('I-SMP-013 ApiClient null/empty body handling', () {
    // Test Case ID: SMP-704
    // Description: ApiClient xử lý 204 No Content không ném TypeError với mọi phương thức HTTP (I-SMP-013).
    test('handles 204 No Content without throwing TypeError across all HTTP verbs', () async {
      final dio = Dio();
      dio.httpClientAdapter = _StubAdapter(
        (_) => ResponseBody.fromString('', 204),
      );
      final client = ApiClient(dio: dio);

      final getRes = await client.get<dynamic>('/test');
      final postRes = await client.post<dynamic>('/test');
      final putRes = await client.put<dynamic>('/test');
      final patchRes = await client.patch<dynamic>('/test');
      final deleteRes = await client.delete<dynamic>('/test');

      for (final res in [getRes, postRes, putRes, patchRes, deleteRes]) {
        expect(res.success, isTrue);
        expect(res.data, isNull);
      }
    });

    // Test Case ID: SMP-705
    // Description: ApiClient xử lý 200 OK với body rỗng (I-SMP-013).
    test('handles 200 OK with empty body gracefully', () async {
      final dio = Dio();
      dio.httpClientAdapter = _StubAdapter(
        (_) => ResponseBody.fromString('', 200),
      );
      final client = ApiClient(dio: dio);

      final res = await client.post<Map<String, dynamic>>('/empty');
      expect(res.success, isTrue);
      expect(res.data, isNull);
    });

    // Test Case ID: SMP-706
    // Description: ApiClient giải mã ApiResponse JSON chuẩn như bình thường (I-SMP-013).
    test('decodes standard JSON ApiResponse normally', () async {
      final dio = Dio();
      dio.httpClientAdapter = _StubAdapter(
        (_) => ResponseBody.fromString(
          jsonEncode({
            'success': true,
            'message': 'ok',
            'data': {'id': '123'},
          }),
          200,
          headers: {
            Headers.contentTypeHeader: [Headers.jsonContentType],
          },
        ),
      );
      final client = ApiClient(dio: dio);

      final res = await client.get<String>(
        '/item',
        decoder: (json) => (json as Map<String, dynamic>)['id'] as String,
      );
      expect(res.success, isTrue);
      expect(res.data, '123');
    });
  });

  group('I-SMP-013 FirebaseService platform detection', () {
    // Test Case ID: SMP-707
    // Description: resolvePlatform trả về web khi chạy trên web (I-SMP-013).
    test('returns web when kIsWeb is true', () {
      expect(
        FirebaseService.resolvePlatform(isWeb: true, targetPlatform: TargetPlatform.iOS),
        'web',
      );
    });

    // Test Case ID: SMP-708
    // Description: resolvePlatform trả về ios trên iOS (I-SMP-013).
    test('returns ios on TargetPlatform.iOS', () {
      expect(
        FirebaseService.resolvePlatform(isWeb: false, targetPlatform: TargetPlatform.iOS),
        'ios',
      );
    });

    // Test Case ID: SMP-709
    // Description: resolvePlatform trả về android trên Android (I-SMP-013).
    test('returns android on TargetPlatform.android', () {
      expect(
        FirebaseService.resolvePlatform(isWeb: false, targetPlatform: TargetPlatform.android),
        'android',
      );
    });
  });
}
