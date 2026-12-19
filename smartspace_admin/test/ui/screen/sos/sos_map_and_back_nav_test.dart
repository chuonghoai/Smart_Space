import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/core/theme/app_theme.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:smartspace_admin/features/sos/application/sos_admin_providers.dart';
import 'package:smartspace_admin/features/sos/models/sos_statistics_model.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/routes/router_path.dart';
import 'package:smartspace_admin/ui/screen/sos/sos_center_screen.dart';
import 'package:smartspace_admin/ui/screen/sos/sos_detail_screen.dart';
import 'package:smartspace_admin/ui/screen/sos/sos_map_screen.dart';
import 'package:smartspace_admin/ui/screen/sos/widgets/sos_mapbox_map.dart';

SosAlertModel _sampleSos({String id = 'sos-1'}) {
  return SosAlertModel(
    id: id,
    status: ESosStatus.active,
    user: const SosUserModel(id: 'u-1', fullName: 'Nguyễn Văn B'),
    latitude: 10.85,
    longitude: 106.77,
    accuracy: 12,
    createdAt: DateTime(2026, 12, 19, 10, 0),
  );
}

class _FakeSosDetailNotifier extends SosDetailNotifier {
  final SosAlertModel sos;
  _FakeSosDetailNotifier(this.sos);

  @override
  Future<SosAlertModel> build(String arg) async => sos;
}

class _FakeSosListNotifier extends SosListNotifier {
  _FakeSosListNotifier(super.filter);

  @override
  Future<void> refresh() async {
    state = const SosListState(isLoading: false);
  }
}

Widget _wrapRouter({
  required String initialLocation,
  required List<RouteBase> routes,
  List<Override> overrides = const [],
  ThemeData? theme,
}) {
  final router = GoRouter(
    initialLocation: initialLocation,
    routes: routes,
  );
  return ProviderScope(
    key: UniqueKey(),
    overrides: overrides,
    child: MaterialApp.router(
      theme: theme ?? AppTheme.lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('vi'),
      routerConfig: router,
    ),
  );
}

void main() {
  // Test Case ID: SMP-593
  // Description: SosMapboxCard khi truyền onTap sẽ hiển thị PointerInterceptor, InkWell, biểu tượng mở rộng và gọi callback khi bấm.
  testWidgets('SosMapboxCard with onTap renders expand badge and triggers callback', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('vi'),
          home: Scaffold(
            body: SosMapboxCard(
              sos: _sampleSos(),
              height: 240,
              onTap: () => tapped++,
              tapTooltip: 'Mở bản đồ',
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byIcon(Icons.open_in_full_rounded), findsOneWidget);
    expect(find.byType(PointerInterceptor), findsOneWidget);

    await tester.tap(find.byType(InkWell));
    await tester.pump();
    expect(tapped, 1);
  });

  // Test Case ID: SMP-594
  // Description: SosDetailScreen hiển thị nút quay lại quay về /sos khi không thể pop và căn đều 2 nút bản đồ trên màn hình rộng (Row) lẫn màn hình hẹp (Column).
  testWidgets('SosDetailScreen renders back button fallback and aligns map action buttons responsively', (tester) async {
    final sos = _sampleSos();
    final overrides = [
      sosDetailProvider.overrideWith(() => _FakeSosDetailNotifier(sos)),
      currentAdminIdProvider.overrideWith((ref) async => 'admin-1'),
      sosCountsProvider.overrideWith((ref) async => const SosCountsModel()),
    ];

    // Wide screen (>= 460px): buttons side-by-side in a Row with equal width
    await tester.binding.setSurfaceSize(const Size(900, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _wrapRouter(
        initialLocation: RouterPath.sosDetailWithId('sos-1'),
        overrides: overrides,
        routes: [
          GoRoute(
            path: RouterPath.sosDetail,
            builder: (_, state) =>
                SosDetailScreen(sosId: state.pathParameters['id']!),
          ),
          GoRoute(
            path: RouterPath.sosCenter,
            builder: (_, _) => const Scaffold(body: Text('SOS_CENTER_ROUTE')),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    final openMapWide = tester.getSize(find.widgetWithText(FilledButton, 'Mở bản đồ'));
    final directionsWide = tester.getSize(
      find.widgetWithText(OutlinedButton, 'Chỉ đường bằng Google Maps'),
    );
    expect(openMapWide.width, closeTo(directionsWide.width, 1.0));
    expect(openMapWide.height, greaterThanOrEqualTo(44));
    expect(directionsWide.height, greaterThanOrEqualTo(44));

    // Narrow screen (360px): buttons stacked full-width with equal width
    await tester.binding.setSurfaceSize(const Size(360, 1200));
    await tester.pumpAndSettle();

    final openMapNarrow = tester.getSize(find.widgetWithText(FilledButton, 'Mở bản đồ'));
    final directionsNarrow = tester.getSize(
      find.widgetWithText(OutlinedButton, 'Chỉ đường bằng Google Maps'),
    );
    expect(openMapNarrow.width, closeTo(directionsNarrow.width, 1.0));

    // Tap back button when !canPop -> navigates to /sos
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('SOS_CENTER_ROUTE'), findsOneWidget);
  });

  // Test Case ID: SMP-595
  // Description: SosCenterScreen hiển thị AppBar có nút quay lại và tiêu đề Tín hiệu SOS; bấm quay lại khi không thể pop sẽ về Trang chủ.
  testWidgets('SosCenterScreen shows back button and navigates home when cannot pop', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _wrapRouter(
        initialLocation: RouterPath.sosCenter,
        overrides: [
          sosCountsProvider.overrideWith((ref) async => const SosCountsModel()),
          sosListProvider.overrideWith(
            (ref, filter) => _FakeSosListNotifier(filter),
          ),
        ],
        routes: [
          GoRoute(
            path: RouterPath.sosCenter,
            builder: (_, _) => const SosCenterScreen(),
          ),
          GoRoute(
            path: RouterPath.home,
            builder: (_, _) => const Scaffold(body: Text('HOME_ROUTE')),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Tín hiệu SOS'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pumpAndSettle();
    expect(find.text('HOME_ROUTE'), findsOneWidget);
  });

  // Test Case ID: SMP-596
  // Description: SosMapScreen hiển thị nút quay lại tường minh kể cả khi mở trực tiếp (không có history) và điều hướng về chi tiết SOS.
  testWidgets('SosMapScreen shows explicit back button fallback to SOS detail when cannot pop', (tester) async {
    final sos = _sampleSos();
    await tester.pumpWidget(
      _wrapRouter(
        initialLocation: RouterPath.sosMapWithId('sos-1'),
        overrides: [
          sosDetailProvider.overrideWith(() => _FakeSosDetailNotifier(sos)),
        ],
        routes: [
          GoRoute(
            path: RouterPath.sosMap,
            builder: (_, state) => SosMapScreen(
              sosId: state.pathParameters['id']!,
              initialSos: sos,
            ),
          ),
          GoRoute(
            path: RouterPath.sosDetail,
            builder: (_, _) => const Scaffold(body: Text('SOS_DETAIL_ROUTE')),
          ),
        ],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byIcon(Icons.arrow_back), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('SOS_DETAIL_ROUTE'), findsOneWidget);
  });

  // Test Case ID: SMP-597
  // Description: AppBar có nút quay lại và các nút hành động bản đồ trong SosDetailScreen hiển thị ổn định ở cả Light Mode và Dark Mode.
  testWidgets('SosDetailScreen AppBar and map actions render cleanly in Light and Dark mode', (tester) async {
    final sos = _sampleSos();
    await tester.binding.setSurfaceSize(const Size(900, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      await tester.pumpWidget(
        _wrapRouter(
          theme: theme,
          initialLocation: RouterPath.sosDetailWithId('sos-1'),
          overrides: [
            sosDetailProvider.overrideWith(() => _FakeSosDetailNotifier(sos)),
            currentAdminIdProvider.overrideWith((ref) async => 'admin-1'),
            sosCountsProvider.overrideWith((ref) async => const SosCountsModel()),
          ],
          routes: [
            GoRoute(
              path: RouterPath.sosDetail,
              builder: (_, state) =>
                  SosDetailScreen(sosId: state.pathParameters['id']!),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chi tiết tín hiệu SOS'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
