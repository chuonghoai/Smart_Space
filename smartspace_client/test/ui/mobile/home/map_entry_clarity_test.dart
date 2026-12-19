import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:mobile_shared/mobile_shared.dart';
import 'package:smartspace_client/features/chat/providers/client_conversations_provider.dart';
import 'package:smartspace_client/features/notifications/providers/notification_provider.dart';
import 'package:smartspace_client/features/sos/providers/sos_provider.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/routes/router_path.dart';
import 'package:smartspace_client/ui/components/sidebar.dart';
import 'package:smartspace_client/ui/mobile/home/home_controller.dart';
import 'package:smartspace_client/ui/mobile/home/home_screen.dart';

class _FakeHomeController extends StateNotifier<HomeState>
    implements HomeController {
  @override
  final Ref ref;

  _FakeHomeController(this.ref)
      : super(
          HomeState(
            isLoading: false,
            user: UserModel(
              id: 'user-c5',
              email: 'resident@example.com',
              fullname: 'Trần Minh Quân',
              avatarUrl: '',
              role: ERole.client,
            ),
          ),
        );

  @override
  Future<void> manualRefresh() async {}
}

class _FakeSosNotifier extends StateNotifier<SosState> implements SosNotifier {
  _FakeSosNotifier() : super(const SosState(isLoaded: true));

  @override
  Future<void> loadActive() async {}

  @override
  Future<void> ensureTracking({
    required String notificationTitle,
    required String notificationText,
  }) async {}

  @override
  SosAlertModel? consumeAdminCompletion() => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeNotificationNotifier extends StateNotifier<NotificationState>
    implements NotificationNotifier {
  _FakeNotificationNotifier() : super(NotificationState());

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

GoRouter _buildRouter() {
  return GoRouter(
    initialLocation: RouterPath.home,
    routes: [
      GoRoute(
        path: RouterPath.home,
        builder: (_, _) => const MobileHomeScreen(),
      ),
      GoRoute(
        path: RouterPath.map,
        builder: (_, _) => const Scaffold(body: Text('INCIDENT_MAP_ROUTE')),
      ),
      GoRoute(
        path: RouterPath.news,
        builder: (_, _) => const Scaffold(body: Text('NEWS_ROUTE')),
      ),
    ],
  );
}

Widget _buildApp(
  GoRouter router, {
  Locale locale = const Locale('vi'),
  ThemeData? theme,
}) {
  return ProviderScope(
    overrides: [
      homeControllerProvider.overrideWith((ref) => _FakeHomeController(ref)),
      sosProvider.overrideWith((ref) => _FakeSosNotifier()),
      notificationProvider.overrideWith((ref) => _FakeNotificationNotifier()),
      clientChatTotalUnreadProvider.overrideWith((ref) => 0),
      latestNewsProvider.overrideWith((ref) async => <NewsModel>[]),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      theme: theme ?? AppTheme.lightTheme,
      locale: locale,
      supportedLocales: const [Locale('vi'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        SharedLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    ),
  );
}

void main() {
  group('C5 Incident Map entry clarity vs News', () {
    // Test Case ID: SMP-641
    // Description: Trên Trang chủ, lối vào Bản đồ sự cố đặt đầu tiên, nổi bật với nền primaryContainer khác biệt Tin tức và điều hướng đúng tới /map (C5).
    testWidgets('Home highlights Incident Map first, distinct from News, and navigates to /map', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final router = _buildRouter();
      addTearDown(router.dispose);

      await tester.pumpWidget(_buildApp(router));
      await tester.pumpAndSettle();

      final mapTileFinder = find.byKey(const ValueKey('home_quick_action_incident_map'));
      final newsTileFinder = find.byKey(const ValueKey('home_quick_action_news'));

      expect(mapTileFinder, findsOneWidget);
      expect(newsTileFinder, findsOneWidget);
      expect(find.text('Bản đồ sự cố'), findsOneWidget);

      // Incident Map sits to the left of News (separated by My Reports)
      final mapRect = tester.getRect(mapTileFinder);
      final newsRect = tester.getRect(newsTileFinder);
      expect(mapRect.left, lessThan(newsRect.left));

      // Visually distinguished surface colors (primaryContainer vs surface)
      final mapMaterial = tester.widget<Material>(
        find.descendant(of: mapTileFinder, matching: find.byType(Material)).first,
      );
      final newsMaterial = tester.widget<Material>(
        find.descendant(of: newsTileFinder, matching: find.byType(Material)).first,
      );
      expect(mapMaterial.color, AppTheme.lightTheme.colorScheme.primaryContainer);
      expect(newsMaterial.color, AppTheme.lightTheme.colorScheme.surface);
      expect(mapMaterial.color, isNot(equals(newsMaterial.color)));

      // Tapping Incident Map navigates directly to /map, not /news
      await tester.tap(mapTileFinder);
      await tester.pumpAndSettle();

      expect(
        router.routerDelegate.currentConfiguration.last.matchedLocation,
        RouterPath.map,
      );
      expect(find.text('INCIDENT_MAP_ROUTE'), findsOneWidget);
    });

    // Test Case ID: SMP-642
    // Description: Trong Sidebar, Bản đồ sự cố nằm trong nhóm Sự cố & Bản đồ tách biệt với Tin tức (nhóm Tin tức & Hỗ trợ) và điều hướng đúng tới /map (C5).
    testWidgets('Sidebar groups Incident Map separately from News and navigates to /map', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final router = _buildRouter();
      addTearDown(router.dispose);

      await tester.pumpWidget(_buildApp(router));
      await tester.pumpAndSettle();

      // Open drawer
      final scaffoldState = tester.firstState<ScaffoldState>(find.byType(Scaffold));
      scaffoldState.openDrawer();
      await tester.pumpAndSettle();

      expect(find.byType(Sidebar), findsOneWidget);
      expect(find.text('Sự cố & Bản đồ'), findsOneWidget);

      final sidebarMapFinder = find.byKey(const ValueKey('sidebar_incident_map_item'));
      expect(sidebarMapFinder, findsOneWidget);
      expect(
        find.descendant(of: sidebarMapFinder, matching: find.byIcon(Icons.map_rounded)),
        findsOneWidget,
      );

      final sidebarMapTop = tester.getTopLeft(sidebarMapFinder).dy;

      // Scroll slightly if needed on compact screens to verify the separate Info group below
      await tester.scrollUntilVisible(
        find.byKey(const ValueKey('sidebar_news_item')),
        150,
        scrollable: find.descendant(
          of: find.byType(Sidebar),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Tin tức & Hỗ trợ'), findsOneWidget);
      final sidebarNewsFinder = find.byKey(const ValueKey('sidebar_news_item'));
      expect(sidebarNewsFinder, findsOneWidget);

      // Incident Map appears clearly above News in a separate section
      await tester.scrollUntilVisible(
        sidebarMapFinder,
        -150,
        scrollable: find.descendant(
          of: find.byType(Sidebar),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        sidebarMapTop,
        lessThan(tester.getTopLeft(find.text('Tin tức & Hỗ trợ')).dy),
      );

      await tester.tap(sidebarMapFinder);
      await tester.pumpAndSettle();

      expect(
        router.routerDelegate.currentConfiguration.last.matchedLocation,
        RouterPath.map,
      );
      expect(find.text('INCIDENT_MAP_ROUTE'), findsOneWidget);
    });

    // Test Case ID: SMP-643
    // Description: Lối vào Bản đồ sự cố trên Trang chủ và Sidebar hiển thị chuẩn Light Mode (VI) và Dark Mode (EN) không lỗi tương phản hay ngoại lệ (C5).
    testWidgets('Incident Map entries render cleanly in Light VI and Dark EN on Home and Sidebar', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      for (final mode in [
        (
          theme: AppTheme.lightTheme,
          locale: const Locale('vi'),
          mapLabel: 'Bản đồ sự cố',
          groupLabel: 'Sự cố & Bản đồ',
        ),
        (
          theme: AppTheme.darkTheme,
          locale: const Locale('en'),
          mapLabel: 'Incident Map',
          groupLabel: 'Incidents & Map',
        ),
      ]) {
        final router = _buildRouter();
        addTearDown(router.dispose);

        await tester.pumpWidget(
          _buildApp(router, theme: mode.theme, locale: mode.locale),
        );
        await tester.pumpAndSettle();

        expect(find.text(mode.mapLabel), findsOneWidget);
        final mapMat = tester.widget<Material>(
          find
              .descendant(
                of: find.byKey(const ValueKey('home_quick_action_incident_map')),
                matching: find.byType(Material),
              )
              .first,
        );
        expect(mapMat.color, mode.theme.colorScheme.primaryContainer);
        expect(tester.takeException(), isNull);

        final scaffoldState = tester.firstState<ScaffoldState>(find.byType(Scaffold));
        scaffoldState.openDrawer();
        await tester.pumpAndSettle();

        expect(find.text(mode.groupLabel), findsOneWidget);
        expect(find.byKey(const ValueKey('sidebar_incident_map_item')), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
