import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shared/mobile_shared.dart';
import 'package:smartspace_client/features/reports/models/report_model.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/ui/components/dangerous_reports_slider.dart';

ReportModel _makeDangerousOverdueReport({
  String id = 'rep-c7-1',
  String title = 'Bồn chứa nước mái Tòa A báo mực thấp dù bơm cấp đang chạy',
  double? distanceInMeters = 3600,
  bool isOverdue = true,
}) {
  return ReportModel(
    id: id,
    title: title,
    description: 'Áp lực nước tầng trên giảm mạnh.',
    imageUrl: '',
    latitude: 10.77,
    longitude: 106.70,
    status: ReportStatus.processing,
    severity: EReportSeverity.critical,
    createdAt: DateTime(2026, 12, 17),
    distanceInMeters: distanceInMeters,
    deadline: DateTime(2026, 12, 18),
    serverIsOverdue: isOverdue,
  );
}

Widget _wrapSlider(
  List<ReportModel> reports, {
  Locale locale = const Locale('vi'),
  ThemeData? theme,
  double textScaleFactor = 1.0,
}) {
  return MaterialApp(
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
    home: MediaQuery(
      data: MediaQueryData(
        textScaler: TextScaler.linear(textScaleFactor),
      ),
      child: Scaffold(
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: DangerousReportsSlider(reports: reports),
        ),
      ),
    ),
  );
}

void main() {
  group('C7 DangerousReportsSlider non-overlapping badge & content layout', () {
    // Test Case ID: SMP-759
    // Description: Tái hiện đúng trường hợp 3 nhãn (NGUY HIỂM, Đang xử lý, Quá hạn) + tiêu đề 2 dòng + khoảng cách + dấu chấm phân trang trên màn hình 390px: không có thành phần nào đè lên nhau (C7).
    testWidgets('Danger, status, overdue badges, 2-line title, distance, and dots never overlap on 390px width', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final reports = [
        _makeDangerousOverdueReport(id: 'rep-1'),
        _makeDangerousOverdueReport(id: 'rep-2', title: 'Rò rỉ điện hành lang tầng 3'),
        _makeDangerousOverdueReport(id: 'rep-3', title: 'Thang máy Tòa B kẹt cửa'),
      ];

      await tester.pumpWidget(_wrapSlider(reports));
      await tester.pump();

      final dangerFinder = find.byKey(DangerousReportsSlider.dangerBadgeKey);
      final statusFinder = find.byKey(DangerousReportsSlider.statusBadgeKey);
      final overdueFinder = find.byKey(DangerousReportsSlider.overdueBadgeKey);
      final titleFinder = find.byKey(DangerousReportsSlider.titleKey);
      final distanceFinder = find.byKey(DangerousReportsSlider.distanceKey);
      final dotsFinder = find.byKey(DangerousReportsSlider.paginationKey);

      expect(dangerFinder, findsOneWidget);
      expect(statusFinder, findsOneWidget);
      expect(overdueFinder, findsOneWidget);
      expect(titleFinder, findsOneWidget);
      expect(distanceFinder, findsOneWidget);
      expect(dotsFinder, findsOneWidget);

      final dangerRect = tester.getRect(dangerFinder);
      final statusRect = tester.getRect(statusFinder);
      final overdueRect = tester.getRect(overdueFinder);
      final titleRect = tester.getRect(titleFinder);
      final distanceRect = tester.getRect(distanceFinder);
      final dotsRect = tester.getRect(dotsFinder);

      // Zero overlap between the 3 badges
      expect(dangerRect.overlaps(statusRect), isFalse);
      expect(dangerRect.overlaps(overdueRect), isFalse);
      expect(statusRect.overlaps(overdueRect), isFalse);

      // All 3 badges sit strictly above the 2-line report title
      expect(dangerRect.bottom, lessThanOrEqualTo(titleRect.top));
      expect(statusRect.bottom, lessThanOrEqualTo(titleRect.top));
      expect(overdueRect.bottom, lessThanOrEqualTo(titleRect.top));

      // Title sits above distance, and distance sits strictly above pagination dots
      expect(titleRect.bottom, lessThanOrEqualTo(distanceRect.top));
      expect(distanceRect.bottom, lessThanOrEqualTo(dotsRect.top));
      expect(tester.takeException(), isNull);
    });

    // Test Case ID: SMP-760
    // Description: Trên màn hình hẹp 360px với cỡ chữ phóng to 1.3x, DangerousReportsSlider tự giãn chiều cao hợp lý, không đè badge và không phát sinh RenderFlex overflow (C7).
    testWidgets('Narrow 360px screen with 1.3x text scale keeps badges separated from title with zero overflow', (tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final reports = [
        _makeDangerousOverdueReport(id: 'rep-scale-1'),
        _makeDangerousOverdueReport(id: 'rep-scale-2', title: 'Cảnh báo trượt ngã cầu thang bộ'),
      ];

      await tester.pumpWidget(_wrapSlider(reports, textScaleFactor: 1.3));
      await tester.pump();

      final dangerRect = tester.getRect(find.byKey(DangerousReportsSlider.dangerBadgeKey));
      final statusRect = tester.getRect(find.byKey(DangerousReportsSlider.statusBadgeKey));
      final overdueRect = tester.getRect(find.byKey(DangerousReportsSlider.overdueBadgeKey));
      final titleRect = tester.getRect(find.byKey(DangerousReportsSlider.titleKey));
      final distanceRect = tester.getRect(find.byKey(DangerousReportsSlider.distanceKey));
      final dotsRect = tester.getRect(find.byKey(DangerousReportsSlider.paginationKey));

      expect(dangerRect.overlaps(statusRect), isFalse);
      expect(dangerRect.overlaps(overdueRect), isFalse);
      expect(statusRect.overlaps(overdueRect), isFalse);
      expect(dangerRect.bottom, lessThanOrEqualTo(titleRect.top));
      expect(statusRect.bottom, lessThanOrEqualTo(titleRect.top));
      expect(overdueRect.bottom, lessThanOrEqualTo(titleRect.top));
      expect(distanceRect.bottom, lessThanOrEqualTo(dotsRect.top));
      expect(tester.takeException(), isNull);
    });

    // Test Case ID: SMP-761
    // Description: DangerousReportsSlider hiển thị rõ nhãn L10n và tương phản chuẩn trên cả Light Mode (VI) và Dark Mode (EN) (C7).
    testWidgets('DangerousReportsSlider renders localized badges with high contrast in Light VI and Dark EN', (tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final reports = [_makeDangerousOverdueReport()];

      for (final mode in [
        (
          theme: AppTheme.lightTheme,
          locale: const Locale('vi'),
          danger: 'NGUY HIỂM',
          status: 'Đang xử lý',
          overdue: 'Quá hạn',
        ),
        (
          theme: AppTheme.darkTheme,
          locale: const Locale('en'),
          danger: 'DANGEROUS',
          status: 'Processing',
          overdue: 'Overdue',
        ),
      ]) {
        await tester.pumpWidget(
          _wrapSlider(reports, theme: mode.theme, locale: mode.locale),
        );
        await tester.pump();

        expect(find.text(mode.danger), findsOneWidget);
        expect(find.text(mode.status), findsOneWidget);
        expect(find.text(mode.overdue), findsOneWidget);

        final dangerRect = tester.getRect(find.byKey(DangerousReportsSlider.dangerBadgeKey));
        final statusRect = tester.getRect(find.byKey(DangerousReportsSlider.statusBadgeKey));
        final overdueRect = tester.getRect(find.byKey(DangerousReportsSlider.overdueBadgeKey));
        expect(dangerRect.overlaps(statusRect), isFalse);
        expect(dangerRect.overlaps(overdueRect), isFalse);
        expect(statusRect.overlaps(overdueRect), isFalse);

        // Status text on amber/yellow uses dark high-contrast onWarning color in both modes
        final statusText = tester.widget<Text>(find.text(mode.status));
        final expectedOnWarning = mode.theme.brightness == Brightness.dark
            ? AppSemanticColors.dark.onWarning
            : AppSemanticColors.light.onWarning;
        expect(statusText.style?.color, expectedOnWarning);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
