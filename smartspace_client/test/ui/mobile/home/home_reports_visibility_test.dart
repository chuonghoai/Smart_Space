import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:mobile_shared/mobile_shared.dart';
import 'package:smartspace_client/features/chat/providers/client_conversations_provider.dart';
import 'package:smartspace_client/features/notifications/providers/notification_provider.dart';
import 'package:smartspace_client/features/reports/models/report_model.dart';
import 'package:smartspace_client/features/sos/providers/sos_provider.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/routes/router_path.dart';
import 'package:smartspace_client/ui/components/dangerous_reports_slider.dart';
import 'package:smartspace_client/ui/mobile/home/home_controller.dart';
import 'package:smartspace_client/ui/mobile/home/home_screen.dart';

class _FakeHomeController extends StateNotifier<HomeState>
    implements HomeController {
  @override
  final Ref ref;

  _FakeHomeController(
    this.ref, {
    List<ReportModel> dangerousReports = const [],
    List<ReportModel> recentReports = const [],
  }) : super(
          HomeState(
            isLoading: false,
            user: UserModel(
              id: 'user-c4',
              email: 'resident@example.com',
              fullname: 'Nguyễn Văn An',
              avatarUrl: '',
              role: ERole.client,
            ),
            dangerousReports: dangerousReports,
            recentReports: recentReports,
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

ReportModel _makeReport({
  required String id,
  required String title,
  EReportSeverity severity = EReportSeverity.low,
  ReportStatus status = ReportStatus.processing,
}) {
  return ReportModel(
    id: id,
    title: title,
    description: 'Mô tả chi tiết $title',
    imageUrl: '',
    latitude: 10.77,
    longitude: 106.70,
    status: status,
    severity: severity,
    createdAt: DateTime(2026, 4, 2),
  );
}

Widget _buildHomeTestApp({
  required List<ReportModel> dangerousReports,
  required List<ReportModel> recentReports,
  Locale locale = const Locale('vi'),
  ThemeData? theme,
}) {
  final router = GoRouter(
    initialLocation: RouterPath.home,
    routes: [
      GoRoute(
        path: RouterPath.home,
        builder: (_, _) => const MobileHomeScreen(),
      ),
      GoRoute(
        path: RouterPath.reportDetail,
        builder: (_, _) => const Scaffold(body: Text('DETAIL')),
      ),
      GoRoute(
        path: RouterPath.communityFeed,
        builder: (_, _) => const Scaffold(body: Text('FEED')),
      ),
      GoRoute(
        path: RouterPath.map,
        builder: (_, _) => const Scaffold(body: Text('MAP')),
      ),
      GoRoute(
        path: RouterPath.news,
        builder: (_, _) => const Scaffold(body: Text('NEWS')),
      ),
    ],
  );

  return ProviderScope(
    overrides: [
      homeControllerProvider.overrideWith(
        (ref) => _FakeHomeController(
          ref,
          dangerousReports: dangerousReports,
          recentReports: recentReports,
        ),
      ),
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
  group('C4 Home featured & recent reports above-the-fold visibility', () {
    // Test Case ID: SMP-638
    // Description: Trên màn hình 390x844 không cần cuộn, cả khối Phản ánh nguy hiểm nổi bật lẫn tiêu đề và thẻ Phản ánh gần đây đầu tiên đều hiện rõ trong khung nhìn (C4).
    testWidgets('Featured dangerous slider and Recent Reports are visible above the fold on 390x844', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final dangerous = [
        _makeReport(
          id: 'd-1',
          title: 'Rò rỉ điện hành lang tầng 3',
          severity: EReportSeverity.critical,
        ),
      ];
      final recent = [
        _makeReport(
          id: 'r-1',
          title: 'Đèn thang máy tầng B1 nhấp nháy',
          status: ReportStatus.pending,
        ),
      ];

      await tester.pumpWidget(
        _buildHomeTestApp(dangerousReports: dangerous, recentReports: recent),
      );
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(MobileHomeScreen));
      final l10n = AppLocalizations.of(context)!;

      final sliderFinder = find.byType(DangerousReportsSlider);
      final recentHeaderFinder = find.text(l10n.recentReports);
      final firstRecentTitleFinder = find.text('Đèn thang máy tầng B1 nhấp nháy');

      expect(sliderFinder, findsOneWidget);
      expect(recentHeaderFinder, findsOneWidget);
      expect(firstRecentTitleFinder, findsOneWidget);

      final sliderRect = tester.getRect(sliderFinder);
      final recentHeaderRect = tester.getRect(recentHeaderFinder);
      final firstRecentRect = tester.getRect(firstRecentTitleFinder);

      // All three must lie inside the 844dp mobile viewport without scrolling
      expect(sliderRect.top, greaterThanOrEqualTo(0));
      expect(sliderRect.bottom, lessThanOrEqualTo(844));
      expect(recentHeaderRect.top, greaterThanOrEqualTo(0));
      expect(recentHeaderRect.bottom, lessThanOrEqualTo(844));
      expect(firstRecentRect.top, greaterThanOrEqualTo(0));
      expect(firstRecentRect.bottom, lessThanOrEqualTo(844));
      expect(tester.takeException(), isNull);
    });

    // Test Case ID: SMP-639
    // Description: Khi không có cảnh báo nguy hiểm, khối Phản ánh gần đây hiện cao hơn và 4 lối tắt nhanh nằm gọn trên cùng 1 hàng ngang không tràn khung (C4).
    testWidgets('Compact 4-item Quick Actions align on one row and Recent Reports stays prominent when no dangerous alerts', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final recent = [
        _makeReport(id: 'r-1', title: 'Nước đọng sảnh tòa B'),
        _makeReport(id: 'r-2', title: 'Cổng hầm xe kêu to'),
      ];

      await tester.pumpWidget(
        _buildHomeTestApp(dangerousReports: const [], recentReports: recent),
      );
      await tester.pumpAndSettle();

      final context = tester.element(find.byType(MobileHomeScreen));
      final l10n = AppLocalizations.of(context)!;

      expect(find.byType(DangerousReportsSlider), findsNothing);

      // Verify all 4 quick actions sit on the same horizontal row
      final myReportsTop = tester.getTopLeft(find.text(l10n.myReports)).dy;
      final mapTop = tester.getTopLeft(find.text(l10n.incidentMap)).dy;
      final newsTop = tester.getTopLeft(find.text(l10n.news)).dy;
      final instructionsTop = tester.getTopLeft(find.text(l10n.instructions)).dy;

      expect((myReportsTop - mapTop).abs(), lessThan(8));
      expect((mapTop - newsTop).abs(), lessThan(8));
      expect((newsTop - instructionsTop).abs(), lessThan(8));

      // Recent reports header and both recent items fit cleanly above the fold
      final recentHeaderRect = tester.getRect(find.text(l10n.recentReports));
      final secondReportRect = tester.getRect(find.text('Cổng hầm xe kêu to'));
      expect(recentHeaderRect.bottom, lessThan(600));
      expect(secondReportRect.bottom, lessThanOrEqualTo(844));
      expect(tester.takeException(), isNull);
    });

    // Test Case ID: SMP-640
    // Description: Bố cục trang chủ mới hiển thị ổn định trên cả Light Mode (VI) và Dark Mode (EN) không lỗi tràn hay ngoại lệ (C4).
    testWidgets('Redesigned Home layout renders cleanly in Light VI and Dark EN', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final dangerous = [
        _makeReport(
          id: 'd-2',
          title: 'Cảnh báo trượt ngã cầu thang bộ',
          severity: EReportSeverity.high,
        ),
      ];
      final recent = [
        _makeReport(id: 'r-3', title: 'Rác tồn đọng khu vực sân chơi'),
      ];

      for (final mode in [
        (theme: AppTheme.lightTheme, locale: const Locale('vi'), recentLabel: 'Gần đây'),
        (theme: AppTheme.darkTheme, locale: const Locale('en'), recentLabel: 'Recent'),
      ]) {
        await tester.pumpWidget(
          _buildHomeTestApp(
            dangerousReports: dangerous,
            recentReports: recent,
            theme: mode.theme,
            locale: mode.locale,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(DangerousReportsSlider), findsOneWidget);
        expect(find.text(mode.recentLabel), findsOneWidget);
        expect(find.text('Rác tồn đọng khu vực sân chơi'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
