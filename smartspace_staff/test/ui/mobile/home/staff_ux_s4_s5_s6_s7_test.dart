import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shared/mobile_shared.dart';
import 'package:smartspace_staff/features/chat/providers/conversations_provider.dart';
import 'package:smartspace_staff/features/delegation/models/delegation_model.dart';
import 'package:smartspace_staff/features/delegation/providers/delegation_providers.dart';
import 'package:smartspace_staff/features/reports/models/report_detail_model.dart';
import 'package:smartspace_staff/features/reports/models/report_model.dart';
import 'package:smartspace_staff/features/reports/models/report_statistics_model.dart';
import 'package:smartspace_staff/features/reports/providers/report_detail_provider.dart';
import 'package:smartspace_staff/l10n/app_localizations.dart';
import 'package:smartspace_staff/ui/mobile/home/home_controller.dart';
import 'package:smartspace_staff/ui/mobile/home/home_screen.dart';
import 'package:smartspace_staff/ui/mobile/reports/all_reports_screen.dart';
import 'package:smartspace_staff/ui/mobile/reports/presentation/report_detail_screen.dart';

class _FakeHomeController extends HomeController {
  _FakeHomeController(super.ref, HomeState initial)
      : super(initialState: initial, autoInit: false);

  @override
  Future<void> manualRefresh() async {}
}

class _FakeDelegationListNotifier extends DelegationListNotifier {
  final List<DelegationModel> received;
  final List<DelegationModel> sent;
  _FakeDelegationListNotifier(this.received, this.sent);

  @override
  PagedState<DelegationModel> build(DelegationBox arg) {
    return PagedState(
      items: arg == DelegationBox.received ? received : sent,
      isLoading: false,
    );
  }
}

class _FakeConversationsNotifier extends ConversationsNotifier {
  _FakeConversationsNotifier() : super();

  @override
  Future<void> loadInitial(String role, {String? query, List<String>? positionIds}) async {}

  @override
  Future<void> refreshUnreadCount() async {}
}

class _FakeReportDetailNotifier extends ReportDetailNotifier {
  final ReportDetailModel report;
  _FakeReportDetailNotifier(this.report);

  @override
  Future<ReportDetailModel> build(String arg) async => report;
}

DelegationModel _delegation(String id, DelegationStatus status) => DelegationModel(
      id: id,
      status: status,
      reportId: 'r-$id',
      reportTitle: 'Báo cáo $id',
      severity: ReportSeverity.medium,
      requester: const ColleagueModel(id: 'u1', fullName: 'Nguyễn A'),
      helper: const ColleagueModel(id: 'u2', fullName: 'Trần B'),
    );

ReportModel _report(String id) => ReportModel(
      id: id,
      title: 'Sự cố $id',
      description: 'Mô tả sự cố $id',
      imageUrl: '',
      latitude: 10.85,
      longitude: 106.77,
      status: ReportStatus.processing,
      createdAt: DateTime(2026, 12, 19, 8, 0),
    );

HomeState _baseHomeState({bool isReportsLoading = false, List<ReportModel> reports = const []}) {
  return HomeState(
    isLoading: false,
    isReportsLoading: isReportsLoading,
    assignedReports: reports,
    statistics: ReportStatisticsModel(
      total: 10,
      byStatus: const {
        'processing': 4,
        'rehandling': 1,
        'resolved': 5,
      },
    ),
  );
}

Widget _wrapHome({
  required HomeState homeState,
  List<DelegationModel> received = const [],
  List<DelegationModel> sent = const [],
  ThemeData? theme,
}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      homeControllerProvider.overrideWith((ref) => _FakeHomeController(ref, homeState)),
      delegationListProvider.overrideWith(
        () => _FakeDelegationListNotifier(received, sent),
      ),
      latestNewsProvider.overrideWith((ref) async => const []),
      conversationsProvider.overrideWith((ref) => _FakeConversationsNotifier()),
    ],
    child: MaterialApp(
      theme: theme ?? AppTheme.lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('vi'),
      home: const MobileHomeScreen(),
    ),
  );
}

void main() {
  // Test Case ID: SMP-618
  // Description: MobileHomeScreen và AllReportsScreen hiển thị chip Tất cả được giao đầu tiên, Đã xử lý cuối cùng, và lưới thống kê xếp Đang xử lý trước Đã xử lý.
  testWidgets('S4: filter chips clarify All assigned and statistics grid orders Processing before Processed', (tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_wrapHome(homeState: _baseHomeState()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.widgetWithText(ChoiceChip, 'Tất cả được giao'), findsOneWidget);
    final allChipDx = tester.getTopLeft(find.widgetWithText(ChoiceChip, 'Tất cả được giao')).dx;
    final procChipDx = tester.getTopLeft(find.widgetWithText(ChoiceChip, 'Đang xử lý')).dx;
    final resolvedChipDx = tester.getTopLeft(find.widgetWithText(ChoiceChip, 'Đã xử lý')).dx;
    expect(allChipDx, lessThan(procChipDx));
    expect(procChipDx, lessThan(resolvedChipDx));

    // In stats grid, Processing card appears on row 1 (smaller dy) than Processed card (row 2)
    final processingStatPos = tester.getTopLeft(find.text('Đang xử lý').first);
    final processedStatPos = tester.getTopLeft(find.text('Đã xử lý').first);
    expect(processingStatPos.dy, lessThan(processedStatPos.dy));

    // Also verify AllReportsScreen chip label
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('vi'),
        home: const AllReportsScreen(initialFilter: 'all'),
      ),
    );
    await tester.pump();
    expect(find.widgetWithText(ChoiceChip, 'Tất cả được giao'), findsOneWidget);
  });

  // Test Case ID: SMP-619
  // Description: MobileHomeScreen khi isReportsLoading=true và đã có danh sách báo cáo cũ sẽ hiển thị LinearProgressIndicator và làm mờ danh sách với AnimatedOpacity(0.45).
  testWidgets('S5: switching filter shows linear progress bar and dims existing reports list', (tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _wrapHome(
        homeState: _baseHomeState(
          isReportsLoading: true,
          reports: [_report('1')],
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    final animatedOpacity = tester.widget<AnimatedOpacity>(find.byType(AnimatedOpacity));
    expect(animatedOpacity.opacity, closeTo(0.45, 0.01));
  });

  // Test Case ID: SMP-620
  // Description: ReportDetailScreen hiển thị locationDescription trong callout có icon pin_drop_outlined và chữ bodyMedium in đậm.
  testWidgets('S6: ReportDetailScreen highlights locationDescription with pin icon and bold bodyMedium', (tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 1100));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final report = ReportDetailModel(
      id: 'rep-620',
      title: 'Hố ga mở nắp',
      description: 'Cần đậy nắp gấp',
      latitude: 10.85,
      longitude: 106.77,
      status: ReportStatus.processing,
      createdAt: DateTime(2026, 12, 19, 8, 0),
      severity: ReportSeverity.high,
      isAnonymous: false,
      imageUrls: const [],
      address: '1 Võ Văn Ngân',
      locationDescription: 'Ngay sát cổng sau tòa A',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          reportDetailProvider.overrideWith(() => _FakeReportDetailNotifier(report)),
          currentStaffIdProvider.overrideWith((ref) async => 'staff-1'),
          delegationReportStateProvider.overrideWith(
            (ref, id) async => const DelegationReportStateModel(canRequest: false),
          ),
          reportDistanceProvider.overrideWith((ref, id) async => 50.0),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('vi'),
          home: const ReportDetailScreen(reportId: 'rep-620'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.pin_drop_outlined), findsOneWidget);
    final descTextFinder = find.textContaining('Ngay sát cổng sau tòa A');
    expect(descTextFinder, findsOneWidget);
    final descWidget = tester.widget<Text>(descTextFinder);
    expect(descWidget.style?.fontWeight, FontWeight.w600);
  });

  // Test Case ID: SMP-621
  // Description: MobileHomeScreen hiển thị banner Việc nhờ làm hộ với số lượng yêu cầu đến/đi và badge 1 khi có dữ liệu, ẩn banner khi cả hai đều bằng 0.
  testWidgets('S7: home dashboard shows delegation banner with counts and hides when empty', (tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _wrapHome(
        homeState: _baseHomeState(),
        received: [_delegation('d1', DelegationStatus.pending)],
        sent: [
          _delegation('d2', DelegationStatus.pending),
          _delegation('d3', DelegationStatus.accepted),
        ],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    // Quick access button + delegation banner both use "Việc nhờ làm hộ"
    expect(find.text('Việc nhờ làm hộ'), findsNWidgets(2));
    expect(find.textContaining('1 yêu cầu được nhờ'), findsOneWidget);
    expect(find.textContaining('2 việc đang nhờ'), findsOneWidget);
    expect(find.text('1'), findsWidgets);

    // Hide banner when no pending received or active sent delegations (only quick access label remains)
    await tester.pumpWidget(
      _wrapHome(
        homeState: _baseHomeState(),
        received: const [],
        sent: const [],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Việc nhờ làm hộ'), findsOneWidget);
    expect(find.textContaining('yêu cầu được nhờ'), findsNothing);
    expect(find.textContaining('việc đang nhờ'), findsNothing);
  });

  // Test Case ID: SMP-622
  // Description: MobileHomeScreen với banner nhờ làm hộ và trạng thái đang tải hiển thị ổn định ở cả Light Mode và Dark Mode.
  testWidgets('MobileHomeScreen delegation banner and filter loading render cleanly in Light and Dark mode', (tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      await tester.pumpWidget(
        _wrapHome(
          theme: theme,
          homeState: _baseHomeState(
            isReportsLoading: true,
            reports: [_report('1')],
          ),
          received: [_delegation('d1', DelegationStatus.pending)],
        ),
      );
      await tester.pump();

      expect(find.text('Việc nhờ làm hộ'), findsNWidgets(2));
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
