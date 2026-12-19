import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shared/features/auth/models/token_model.dart';
import 'package:mobile_shared/features/auth/repositories/auth_repo_mock.dart';
import 'package:mobile_shared/features/auth/services/auth_service.dart';
import 'package:mobile_shared/mobile_shared.dart';

class _CountingAuthRepo extends AuthRepoMock {
  int refreshCalls = 0;
  bool shouldThrow = false;
  Completer<void>? gate;

  @override
  Future<ApiResponse<TokenModel>> refreshToken(String refreshToken) async {
    refreshCalls++;
    if (gate != null) {
      await gate!.future;
    }
    if (shouldThrow) {
      throw Exception('network refresh error');
    }
    return ApiResponse(
      success: true,
      message: 'ok',
      data: TokenModel(
        accessToken: 'new-access-$refreshCalls',
        refreshToken: 'new-refresh-$refreshCalls',
      ),
    );
  }
}

class _StubAdapter implements HttpClientAdapter {
  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final auth = options.headers['Authorization']?.toString();
    if (auth == 'Bearer new-access-1') {
      return ResponseBody.fromString(
        jsonEncode({'ok': true, 'path': options.path}),
        200,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode({'message': 'expired'}),
      401,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() async {
    FlutterSecureStorage.setMockInitialValues({});
    await TokenStorage.init(AppScope.client);
    await TokenStorage.saveAccessToken('expired-access');
    await TokenStorage.saveRefreshToken('rt-initial');
  });

  group('Refresh token concurrency (I-SMP-011)', () {
    // Test Case ID: SMP-695
    // Description: 10 request song song bị 401 chỉ kích hoạt 1 lần refresh, tất cả thử lại đạt 200 và không đăng xuất nhầm (I-SMP-011).
    test('10 parallel 401 requests trigger only 1 refresh and all retry to 200 without false logout', () async {
      final repo = _CountingAuthRepo();
      repo.gate = Completer<void>();
      final testAuthService = AuthService(authRepo: repo);

      final dio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      dio.httpClientAdapter = _StubAdapter();
      dio.interceptors.add(
        InterceptorsWrapper(
          onRequest: (options, handler) async {
            final token = await TokenStorage.getAccessToken();
            options.headers['Authorization'] ??= 'Bearer $token';
            handler.next(options);
          },
        ),
      );
      dio.interceptors.add(
        ErrorInterceptor(
          authServiceOverride: testAuthService,
          dioOverride: dio,
        ),
      );

      final unauthEvents = <String>[];
      final sub = ErrorInterceptor.unauthenticatedStream.stream.listen(unauthEvents.add);
      addTearDown(sub.cancel);

      final futures = List.generate(10, (i) => dio.get('/api/items/$i'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      repo.gate!.complete();

      final responses = await Future.wait(futures);
      expect(repo.refreshCalls, 1);
      expect(responses.every((r) => r.statusCode == 200), isTrue);
      expect(unauthEvents, isEmpty);
    });

    // Test Case ID: SMP-696
    // Description: Các nơi gọi refreshToken đồng thời (HTTP, WebSocket, Timer) dùng chung một lần xoay vòng (I-SMP-011).
    test('concurrent refreshToken callers (HTTP + WS + Timer) share single rotation', () async {
      final repo = _CountingAuthRepo();
      repo.gate = Completer<void>();
      final testAuthService = AuthService(authRepo: repo);

      final resultsFuture = Future.wait([
        testAuthService.refreshToken('rt-initial'),
        testAuthService.refreshToken('rt-initial'),
        testAuthService.refreshToken('rt-initial'),
      ]);
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(AuthService.isRefreshing, isTrue);
      repo.gate!.complete();

      final results = await resultsFuture;
      expect(results, [true, true, true]);
      expect(repo.refreshCalls, 1);
      expect(AuthService.isRefreshing, isFalse);
      expect(await TokenStorage.getAccessToken(), 'new-access-1');
    });

    // Test Case ID: SMP-697
    // Description: Ngoại lệ khi refresh giải phóng khóa single-flight, không gây deadlock (I-SMP-011).
    test('exception during refresh releases single-flight lock cleanly (no deadlock)', () async {
      final repo = _CountingAuthRepo()..shouldThrow = true;
      final testAuthService = AuthService(authRepo: repo);

      final firstResult = await testAuthService.refreshToken('rt-initial');
      expect(firstResult, isFalse);
      expect(AuthService.isRefreshing, isFalse);

      repo.shouldThrow = false;
      final secondResult = await testAuthService.refreshToken('rt-initial');
      expect(secondResult, isTrue);
      expect(repo.refreshCalls, 2);
    });

    // Test Case ID: SMP-698
    // Description: FormData đã finalize gặp 401 không ném StateError khi xử lý sau refresh (I-SMP-011).
    test('finalized FormData on 401 does not throw StateError when retried after refresh', () async {
      final repo = _CountingAuthRepo();
      final testAuthService = AuthService(authRepo: repo);
      final dio = Dio(BaseOptions(baseUrl: 'https://test.local'));
      dio.httpClientAdapter = _StubAdapter();
      final interceptor = ErrorInterceptor(
        authServiceOverride: testAuthService,
        dioOverride: dio,
      );

      final formData = FormData.fromMap({'note': 'upload'});
      // Finalize the FormData stream just as Dio does during initial transmission
      await formData.finalize().drain<void>();
      expect(formData.isFinalized, isTrue);

      final opts = RequestOptions(
        path: '/api/reports',
        method: 'POST',
        data: formData,
        headers: {'Authorization': 'Bearer expired-access'},
      );
      final err = DioException(
        requestOptions: opts,
        response: Response(requestOptions: opts, statusCode: 401),
        type: DioExceptionType.badResponse,
      );

      final handler = _RecordingErrorHandler();
      await interceptor.onError(err, handler);

      expect(repo.refreshCalls, 1);
      expect(handler.forwardedError, same(err));
      expect(handler.resolvedResponse, isNull);
    });
  });
}

class _RecordingErrorHandler extends ErrorInterceptorHandler {
  DioException? forwardedError;
  Response<dynamic>? resolvedResponse;

  @override
  void next(DioException err) {
    forwardedError = err;
  }

  @override
  void resolve(Response<dynamic> response) {
    resolvedResponse = response;
  }
}
