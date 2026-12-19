import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/core/api/api_response.dart';
import 'package:mobile_shared/core/theme/app_theme.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:mobile_shared/features/sos/services/sos_ws_service.dart';
import 'package:smartspace_client/features/sos/providers/sos_provider.dart';
import 'package:smartspace_client/features/sos/repositories/sos_repo_mock.dart';
import 'package:smartspace_client/features/sos/services/sos_location_tracker.dart';
import 'package:smartspace_client/features/sos/services/sos_service.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/routes/router_path.dart';
import 'package:smartspace_client/ui/mobile/sos/sos_countdown_controller.dart';
import 'package:smartspace_client/ui/mobile/sos/sos_countdown_screen.dart';

class _SilentSosWsService extends SosWsService {
  final _ctrl = StreamController<SosRealtimeEvent>.broadcast();

  @override
  Stream<SosRealtimeEvent> get events => _ctrl.stream;

  @override
  void dispose() {
    _ctrl.close();
    super.dispose();
  }
}

/// Ghi lại lần gọi start để kiểm tra tín hiệu SOS gửi kèm vị trí.
class _RecordingSosNotifier extends SosNotifier {
  final List<({double lat, double lng, double? accuracy})> starts = [];

  _RecordingSosNotifier()
      : super(
          SosService(repo: SosRepoMock()),
          SosLocationTracker(),
          _SilentSosWsService(),
        );

  @override
  Future<ApiResponse<SosAlertModel>> start({
    required double latitude,
    required double longitude,
    double? accuracy,
  }) async {
    starts.add((lat: latitude, lng: longitude, accuracy: accuracy));
    return ApiResponse<SosAlertModel>(success: true, message: 'ok');
  }
}

const _geolocatorChannel = MethodChannel('flutter.baseflow.com/geolocator');

// Giả lập kênh định vị: dịch vụ bật, quyền whileInUse và trả về một vị trí cố định
void _mockGeolocator(WidgetTester tester) {
  tester.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(_geolocatorChannel, (call) async {
    switch (call.method) {
      case 'isLocationServiceEnabled':
        return true;
      case 'checkPermission':
        return 2;
      case 'getCurrentPosition':
        return <String, dynamic>{
          'latitude': 10.8506,
          'longitude': 106.772,
          'accuracy': 8.0,
          'timestamp': DateTime(2026, 12, 17).millisecondsSinceEpoch,
        };
    }
    return null;
  });
}

Widget _buildCountdownApp({
  required _RecordingSosNotifier notifier,
  required GoRouter router,
  ThemeData? theme,
  Locale locale = const Locale('vi'),
}) {
  return ProviderScope(
    overrides: [sosProvider.overrideWith((_) => notifier)],
    child: MaterialApp.router(
      routerConfig: router,
      theme: theme ?? AppTheme.lightTheme,
      locale: locale,
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('vi'), Locale('en')],
    ),
  );
}

GoRouter _buildCountdownRouter() {
  return GoRouter(
    initialLocation: RouterPath.home,
    routes: [
      GoRoute(
        path: RouterPath.home,
        builder: (context, _) => Scaffold(
          body: Center(
            child: ElevatedButton(
              key: const Key('open_sos_countdown'),
              onPressed: () => context.push(RouterPath.sosCountdown),
              child: const Text('OPEN_COUNTDOWN'),
            ),
          ),
        ),
      ),
      GoRoute(
        path: RouterPath.sosCountdown,
        builder: (_, _) => const MobileSosCountdownScreen(),
      ),
      GoRoute(
        path: RouterPath.sosActive,
        builder: (_, _) => const Scaffold(body: Text('SOS_ACTIVE_ROUTE')),
      ),
    ],
  );
}

void main() {
  group('SOS countdown (US-18 / C1)', () {
    // Test Case ID: SMP-435
    // Description: Nhấn SOS bắt đầu đếm ngược từ 10 giây, mỗi giây giảm 1; hết 10 giây thì tín hiệu SOS được gửi kèm vị trí hiện tại và trạng thái chuyển sang sent.
    testWidgets('SMP-435: đếm ngược 10 giây rồi gửi SOS kèm vị trí', (tester) async {
      _mockGeolocator(tester);
      final notifier = _RecordingSosNotifier();
      final container = ProviderContainer(
        overrides: [sosProvider.overrideWith((_) => notifier)],
      );
      addTearDown(container.dispose);
      final sub = container.listen(sosCountdownControllerProvider, (_, _) {});
      addTearDown(sub.close);

      expect(sub.read().phase, SosCountdownPhase.counting);
      expect(sub.read().secondsLeft, 10);

      for (final expected in [9, 8, 7, 6, 5, 4, 3, 2, 1]) {
        await tester.pump(const Duration(seconds: 1));
        expect(sub.read().secondsLeft, expected);
        expect(notifier.starts, isEmpty);
      }

      await tester.pump(const Duration(seconds: 1));
      await tester.pump();

      expect(notifier.starts, hasLength(1));
      expect(notifier.starts.single.lat, 10.8506);
      expect(notifier.starts.single.lng, 106.772);
      expect(notifier.starts.single.accuracy, 8.0);
      expect(sub.read().phase, SosCountdownPhase.sent);
    });

    // Test Case ID: SMP-436
    // Description: Hủy trong lúc đếm ngược 10 giây (đóng màn hình làm controller bị dispose) thì bộ đếm dừng và không có tín hiệu SOS nào được gửi.
    testWidgets('SMP-436: hủy trong lúc đếm ngược thì không gửi SOS', (tester) async {
      _mockGeolocator(tester);
      final notifier = _RecordingSosNotifier();
      final container = ProviderContainer(
        overrides: [sosProvider.overrideWith((_) => notifier)],
      );
      addTearDown(container.dispose);
      final sub = container.listen(sosCountdownControllerProvider, (_, _) {});

      await tester.pump(const Duration(seconds: 4));
      expect(sub.read().secondsLeft, 6);

      sub.close();
      await tester.pump();
      await tester.pump(const Duration(seconds: 15));

      expect(notifier.starts, isEmpty);
    });

    // Test Case ID: SMP-628
    // Description: Màn hình đếm ngược SOS hiển thị 10 giây với nút Hủy gửi SOS nổi bật đặt trên nút Gửi ngay và bấm Hủy sau 6 giây quay về trang chủ mà không gửi SOS.
    testWidgets('SMP-628: nút Hủy gửi SOS đặt nổi bật phía trên nút Gửi ngay và hủy an toàn sau 6 giây', (tester) async {
      _mockGeolocator(tester);
      final notifier = _RecordingSosNotifier();
      final router = _buildCountdownRouter();
      addTearDown(router.dispose);

      await tester.pumpWidget(_buildCountdownApp(notifier: notifier, router: router));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_sos_countdown')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.byType(MobileSosCountdownScreen), findsOneWidget);
      expect(find.text('10'), findsOneWidget);

      final cancelFinder = find.byKey(const Key('sos_cancel_countdown_button'));
      final sendNowFinder = find.byKey(const Key('sos_send_now_button'));
      expect(cancelFinder, findsOneWidget);
      expect(sendNowFinder, findsOneWidget);

      // Cancel button must be positioned above Send Now for accidental-trigger safety
      final cancelRect = tester.getRect(cancelFinder);
      final sendNowRect = tester.getRect(sendNowFinder);
      expect(cancelRect.top, lessThan(sendNowRect.top));
      expect(cancelRect.height, greaterThanOrEqualTo(56));

      // Wait 6 seconds (previously would have already sent at 5s!) — still counting at 4s
      await tester.pump(const Duration(seconds: 6));
      expect(find.text('4'), findsOneWidget);
      expect(notifier.starts, isEmpty);

      // Tap Cancel SOS -> returns to Home without sending SOS
      await tester.tap(cancelFinder);
      await tester.pumpAndSettle();

      expect(find.byType(MobileSosCountdownScreen), findsNothing);
      expect(find.text('OPEN_COUNTDOWN'), findsOneWidget);

      await tester.pump(const Duration(seconds: 12));
      expect(notifier.starts, isEmpty);
    });

    // Test Case ID: SMP-629
    // Description: Bấm nút Gửi SOS ngay trong lúc đếm ngược 10 giây gửi tín hiệu lập tức và chuyển sang màn hình SOS đang hoạt động.
    testWidgets('SMP-629: bấm Gửi SOS ngay gửi lập tức bỏ qua phần đếm ngược còn lại', (tester) async {
      _mockGeolocator(tester);
      final notifier = _RecordingSosNotifier();
      final router = _buildCountdownRouter();
      addTearDown(router.dispose);

      await tester.pumpWidget(_buildCountdownApp(notifier: notifier, router: router));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('open_sos_countdown')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const Key('sos_send_now_button')));
      await tester.pumpAndSettle();

      expect(notifier.starts, hasLength(1));
      expect(find.text('SOS_ACTIVE_ROUTE'), findsOneWidget);
    });

    // Test Case ID: SMP-630
    // Description: Màn hình đếm ngược SOS 10 giây hiển thị ổn định, đầy đủ nhãn L10n (VI/EN) ở cả Light Mode và Dark Mode.
    testWidgets('SMP-630: MobileSosCountdownScreen hiển thị ổn định ở Light Mode và Dark Mode', (tester) async {
      _mockGeolocator(tester);

      for (final variant in [
        (theme: AppTheme.lightTheme, locale: const Locale('vi'), expectedCancel: 'Hủy gửi SOS'),
        (theme: AppTheme.darkTheme, locale: const Locale('en'), expectedCancel: 'Cancel SOS'),
      ]) {
        final notifier = _RecordingSosNotifier();
        final router = _buildCountdownRouter();
        addTearDown(router.dispose);

        await tester.pumpWidget(
          _buildCountdownApp(
            notifier: notifier,
            router: router,
            theme: variant.theme,
            locale: variant.locale,
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('open_sos_countdown')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(find.text('10'), findsOneWidget);
        expect(find.text(variant.expectedCancel), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const Key('sos_cancel_countdown_button')));
        await tester.pumpAndSettle();
      }
    });
  });
}
