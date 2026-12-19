import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shared/core/theme/app_theme.dart';
import 'package:smartspace_admin/features/home/models/admin_overview_model.dart';
import 'package:smartspace_admin/features/reports/application/report_dashboard_providers.dart';
import 'package:smartspace_admin/features/reports/models/report_statistics_model.dart';
import 'package:smartspace_admin/features/reports/models/report_trend_model.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/ui/screen/home/widgets/smart_alerts_section.dart';
import 'package:smartspace_admin/ui/screen/reports/widgets/report_severity_chart.dart';
import 'package:smartspace_admin/ui/screen/reports/widgets/report_stat_cards.dart';
import 'package:smartspace_admin/ui/screen/reports/widgets/report_trend_chart.dart';

class _FakeReportStatisticsNotifier extends ReportStatisticsNotifier {
  final ReportStatisticsModel? data;
  final Object? error;
  _FakeReportStatisticsNotifier({this.data, this.error});

  @override
  Future<ReportStatisticsModel> build() async {
    if (error != null) throw error!;
    return data!;
  }
}

class _FakeReportTrendDataNotifier extends ReportTrendDataNotifier {
  final ReportTrendData data;
  _FakeReportTrendDataNotifier(this.data);

  @override
  Future<ReportTrendData> build(String arg) async => data;
}

const _sampleStats = ReportStatisticsModel(
  total: 10,
  byStatus: {
    'pending': 2,
    'processing': 3,
    'resolved': 4,
    'rejected': 1,
    'rehandling': 0,
    'overdue': 1,
  },
  bySeverity: {
    'low': 2,
    'medium': 3,
    'high': 4,
    'critical': 1,
  },
  atRiskCount: 2,
  bottleneckCount: 1,
);

Widget _wrap(Widget child, {List<Override> overrides = const [], ThemeData? theme}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: overrides,
    child: MaterialApp(
      theme: theme ?? AppTheme.lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('vi'),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ),
  );
}

void main() {
  // Test Case ID: SMP-623
  // Description: ReportStatCards gắn Tooltip giải thích cho thẻ Quá hạn, Sắp đến hạn, Xử lý chậm và hiển thị lỗi bản địa hóa thay vì chuỗi Error thô.
  testWidgets('ReportStatCards shows plain-language tooltips and localized error message', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      _wrap(
        const ReportStatCards(),
        overrides: [
          reportStatisticsProvider.overrideWith(
            () => _FakeReportStatisticsNotifier(data: _sampleStats),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byTooltip('Phản ánh xử lý lâu hơn 90% các trường hợp trước đây'),
      findsOneWidget,
    );
    expect(find.byTooltip('Phản ánh sắp đến hạn xử lý'), findsOneWidget);
    expect(
      find.byTooltip('Phản ánh chưa xong nhưng đã quá hạn xử lý'),
      findsOneWidget,
    );

    // Error state shows localized text instead of raw "Error: ..."
    await tester.pumpWidget(
      _wrap(
        const ReportStatCards(),
        overrides: [
          reportStatisticsProvider.overrideWith(
            () => _FakeReportStatisticsNotifier(error: Exception('boom')),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Không tải được thống kê'), findsOneWidget);
    expect(find.textContaining('Error:'), findsNothing);
  });

  // Test Case ID: SMP-624
  // Description: ReportSeverityChart hiển thị chú giải gồm nhãn, số lượng và phần trăm cho từng mức độ.
  testWidgets('ReportSeverityChart legend displays count and percentage', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const ReportSeverityChart(),
        overrides: [
          reportStatisticsProvider.overrideWith(
            () => _FakeReportStatisticsNotifier(data: _sampleStats),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Thấp: 2 (20%)'), findsOneWidget);
    expect(find.text('Trung bình: 3 (30%)'), findsOneWidget);
    expect(find.text('Cao: 4 (40%)'), findsOneWidget);
    expect(find.text('Nghiêm trọng: 1 (10%)'), findsOneWidget);
  });

  // Test Case ID: SMP-625
  // Description: ReportTrendChart hiển thị dòng phụ đề giải thích xu hướng phản ánh và điểm tăng bất thường.
  testWidgets('ReportTrendChart renders explanatory subtitle', (tester) async {
    await tester.pumpWidget(
      _wrap(
        const ReportTrendChart(),
        overrides: [
          reportTrendDataProvider.overrideWith(
            () => _FakeReportTrendDataNotifier(
              const ReportTrendData(
                items: [
                  ReportTrendItem(label: '18/12', count: 3),
                  ReportTrendItem(label: '19/12', count: 8, anomaly: true),
                ],
                anomalyCount: 1,
              ),
            ),
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Theo dõi lượng phản ánh theo thời gian; điểm nổi bật là ngày tăng bất thường.',
      ),
      findsOneWidget,
    );
  });

  // Test Case ID: SMP-626
  // Description: SmartAlertsSection hiển thị phụ đề biểu đồ 7 ngày và nhãn cảnh báo Tăng đột biến (Z=...) dễ hiểu hơn.
  testWidgets('SmartAlertsSection renders pulse7d subtitle and plain-language spike badge', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const overview = AdminOverviewModel(
      userCount: 100,
      staffCount: 10,
      adminCount: 3,
      issueCount: 25,
      volumeSpike: VolumeSpikeAlert(
        isSpike: true,
        insufficientData: false,
        todayCount: 12,
        baselineAvg14d: 3.0,
        zScore: 2.5,
      ),
      pulse7Days: [
        DailyPulseItem(date: '2026-12-18', inflow: 4, outflow: 3),
        DailyPulseItem(date: '2026-12-19', inflow: 6, outflow: 2),
      ],
    );

    await tester.pumpWidget(
      _wrap(const SmartAlertsSection(overview: overview, isDesktop: true)),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'So sánh phản ánh mới tiếp nhận và đã hoàn thành mỗi ngày (7 ngày qua)',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Tăng đột biến (Z='), findsOneWidget);
  });

  // Test Case ID: SMP-627
  // Description: Các thành phần KPI và biểu đồ (ReportStatCards, ReportSeverityChart, SmartAlertsSection) hiển thị ổn định ở cả Light Mode và Dark Mode.
  testWidgets('dashboard metric widgets render cleanly in Light and Dark mode', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1280, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    const overview = AdminOverviewModel(
      userCount: 50,
      staffCount: 5,
      adminCount: 2,
      issueCount: 10,
      pulse7Days: [
        DailyPulseItem(date: '2026-12-19', inflow: 3, outflow: 2),
      ],
    );

    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      await tester.pumpWidget(
        _wrap(
          const Column(
            children: [
              ReportStatCards(),
              SizedBox(height: 12),
              ReportSeverityChart(),
              SizedBox(height: 12),
              SmartAlertsSection(overview: overview, isDesktop: true),
            ],
          ),
          theme: theme,
          overrides: [
            reportStatisticsProvider.overrideWith(
              () => _FakeReportStatisticsNotifier(data: _sampleStats),
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Thấp: 2 (20%)'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
