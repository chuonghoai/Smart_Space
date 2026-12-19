import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:mobile_shared/mobile_shared.dart';
import 'package:smartspace_client/features/chat/providers/client_conversations_provider.dart';
import 'package:smartspace_client/features/notifications/providers/notification_provider.dart';
import 'package:smartspace_client/features/reports/models/feed_sort.dart';
import 'package:smartspace_client/features/reports/models/my_reports_page_model.dart';
import 'package:smartspace_client/features/reports/models/report_date_range.dart';
import 'package:smartspace_client/features/reports/models/report_feed_model.dart';
import 'package:smartspace_client/features/reports/models/report_model.dart';
import 'package:smartspace_client/features/reports/providers/my_reports_provider.dart';
import 'package:smartspace_client/features/reports/providers/report_feed_provider.dart';
import 'package:smartspace_client/features/reports/repositories/report_repo.dart';
import 'package:smartspace_client/features/reports/services/report_service.dart';
import 'package:smartspace_client/features/sos/providers/sos_provider.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/routes/router_path.dart';
import 'package:smartspace_client/ui/mobile/home/home_controller.dart';
import 'package:smartspace_client/ui/mobile/home/home_screen.dart';
import 'package:smartspace_client/ui/mobile/reports/feed/report_feed_screen.dart';
import 'package:smartspace_client/ui/mobile/reports/my_reports_screen.dart';

class _FakeHomeController extends StateNotifier<HomeState>
    implements HomeController {
  @override
  final Ref ref;

  _FakeHomeController(this.ref)
      : super(
          HomeState(
            isLoading: false,
            user: UserModel(
              id: 'user-1',
              email: 'resident@example.com',
              fullname: 'Resident User',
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

class _FakeReportRepo implements ReportRepo {
  @override
  Future<ApiResponse<ReportFeedPage>> getFeed({
    String? status,
    EReportSeverity? severity,
    ReportDateRange? dateRange,
    String? search,
    FeedSort sort = FeedSort.latest,
    int page = 1,
    int size = 10,
    double? lat,
    double? lng,
  }) async {
    return ApiResponse(
      success: true,
      message: 'OK',
      data: const ReportFeedPage(
        items: [],
        totalPages: 1,
        totalElements: 0,
      ),
    );
  }

  @override
  Future<ApiResponse<MyReportsPage>> getMyReports({
    String? status,
    EReportSeverity? severity,
    ReportDateRange? dateRange,
    String? search,
    bool overdueOnly = false,
    int page = 1,
    int size = 20,
  }) async {
    return ApiResponse(
      success: true,
      message: 'OK',
      data: const MyReportsPage(
        items: [],
        totalPages: 1,
        totalElements: 0,
      ),
    );
  }

  @override
  Future<ApiResponse<MyReportsSummary>> getMyReportsSummary() async {
    return ApiResponse(
      success: true,
      message: 'OK',
      data: const MyReportsSummary(),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

GoRouter _buildTestRouter() {
  return GoRouter(
    initialLocation: RouterPath.home,
    routes: [
      GoRoute(
        path: RouterPath.home,
        builder: (context, state) => const MobileHomeScreen(),
      ),
      GoRoute(
        path: RouterPath.communityFeed,
        builder: (context, state) => const ReportFeedScreen(),
      ),
      GoRoute(
        path: RouterPath.myReports,
        builder: (context, state) => const MyReportsScreen(),
      ),
      GoRoute(
        path: RouterPath.news,
        builder: (context, state) => Scaffold(
          appBar: AppBar(title: const Text('NEWS_ROUTE')),
          body: const SizedBox.shrink(),
        ),
      ),
    ],
  );
}

Widget _buildTestApp(GoRouter router) {
  final fakeRepo = _FakeReportRepo();
  final fakeReportService = ReportService(reportRepo: fakeRepo);
  return ProviderScope(
    overrides: [
      homeControllerProvider.overrideWith((ref) => _FakeHomeController(ref)),
      sosProvider.overrideWith((ref) => _FakeSosNotifier()),
      notificationProvider.overrideWith((ref) => _FakeNotificationNotifier()),
      clientChatTotalUnreadProvider.overrideWith((ref) => 0),
      latestNewsProvider.overrideWith((ref) async => <NewsModel>[]),
      reportFeedProvider.overrideWith(
        (ref) => ReportFeedNotifier(
          fakeReportService,
          getPosition: () async => null,
        ),
      ),
      myReportsProvider.overrideWith(
        (ref) => MyReportsNotifier(fakeReportService),
      ),
    ],
    child: MaterialApp.router(
      routerConfig: router,
      locale: const Locale('vi'),
      localizationsDelegates: const [
        AppLocalizations.delegate,
        SharedLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [Locale('vi'), Locale('en')],
    ),
  );
}

void main() {
  group('I-SMP-019 HomeScreen Recent Reports View All navigation', () {
    // Test Case ID: SMP-742
    // Description: Nút Tất cả ở Phản ánh gần đây mở /community-feed và Quay lại về trang chủ (I-SMP-019).
    testWidgets('tapping View All in Recent Reports pushes /community-feed (ReportFeedScreen) and Back returns to HomeScreen',
      (tester) async {
        final router = _buildTestRouter();
        addTearDown(router.dispose);

        await tester.pumpWidget(_buildTestApp(router));
        await tester.pumpAndSettle();

        final context = tester.element(find.byType(MobileHomeScreen));
        final l10n = AppLocalizations.of(context)!;

        final recentReportsHeaderRow = find
            .ancestor(
              of: find.text(l10n.recentReports),
              matching: find.byType(Row),
            )
            .first;
        final recentViewAllButton = find.descendant(
          of: recentReportsHeaderRow,
          matching: find.byType(TextButton),
        );

        await tester.ensureVisible(recentViewAllButton);
        await tester.pumpAndSettle();
        await tester.tap(recentViewAllButton);
        await tester.pumpAndSettle();

        expect(
          router.routerDelegate.currentConfiguration.last.matchedLocation,
          RouterPath.communityFeed,
        );
        expect(find.byType(ReportFeedScreen), findsOneWidget);
        expect(find.text(l10n.routeCommunityFeed), findsOneWidget);
        expect(find.byType(MyReportsScreen), findsNothing);

        // Back button pops cleanly back to HomeScreen
        final backButton = find.byType(BackButton);
        expect(backButton, findsOneWidget);
        await tester.tap(backButton);
        await tester.pumpAndSettle();

        expect(
          router.routerDelegate.currentConfiguration.last.matchedLocation,
          RouterPath.home,
        );
        expect(find.byType(MobileHomeScreen), findsOneWidget);
      },
    );

    // Test Case ID: SMP-743
    // Description: Lối tắt Phản ánh của tôi vẫn mở /my-reports và Quay lại về trang chủ (I-SMP-019).
    testWidgets('tapping My Reports Quick Action still pushes /my-reports (MyReportsScreen) and Back returns to HomeScreen',
      (tester) async {
        final router = _buildTestRouter();
        addTearDown(router.dispose);

        await tester.pumpWidget(_buildTestApp(router));
        await tester.pumpAndSettle();

        final context = tester.element(find.byType(MobileHomeScreen));
        final l10n = AppLocalizations.of(context)!;

        final myReportsQuickAction = find.text(l10n.myReports);
        await tester.ensureVisible(myReportsQuickAction);
        await tester.pumpAndSettle();
        await tester.tap(myReportsQuickAction);
        await tester.pumpAndSettle();

        expect(
          router.routerDelegate.currentConfiguration.last.matchedLocation,
          RouterPath.myReports,
        );
        expect(find.byType(MyReportsScreen), findsOneWidget);
        expect(find.byType(ReportFeedScreen), findsNothing);

        final backButton = find.byType(BackButton);
        expect(backButton, findsOneWidget);
        await tester.tap(backButton);
        await tester.pumpAndSettle();

        expect(
          router.routerDelegate.currentConfiguration.last.matchedLocation,
          RouterPath.home,
        );
        expect(find.byType(MobileHomeScreen), findsOneWidget);
      },
    );

    // Test Case ID: SMP-744
    // Description: Nút Tất cả ở Tin tức mới nhất vẫn mở /news (I-SMP-019).
    testWidgets('tapping View All in Latest News still pushes /news',
      (tester) async {
        final router = _buildTestRouter();
        addTearDown(router.dispose);

        await tester.pumpWidget(_buildTestApp(router));
        await tester.pumpAndSettle();

        final context = tester.element(find.byType(MobileHomeScreen));
        final l10n = AppLocalizations.of(context)!;

        final newsHeaderRow = find
            .ancestor(
              of: find.text(l10n.latestNews),
              matching: find.byType(Row),
            )
            .first;
        final newsViewAllButton = find.descendant(
          of: newsHeaderRow,
          matching: find.byType(TextButton),
        );

        await tester.ensureVisible(newsViewAllButton);
        await tester.pumpAndSettle();
        await tester.tap(newsViewAllButton);
        await tester.pumpAndSettle();

        expect(
          router.routerDelegate.currentConfiguration.last.matchedLocation,
          RouterPath.news,
        );
        expect(find.text('NEWS_ROUTE'), findsOneWidget);
      },
    );
  });
}
