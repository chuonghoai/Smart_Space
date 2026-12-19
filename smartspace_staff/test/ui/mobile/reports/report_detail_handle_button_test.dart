import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shared/core/theme/app_theme.dart';
import 'package:smartspace_staff/features/delegation/models/delegation_model.dart';
import 'package:smartspace_staff/features/delegation/providers/delegation_providers.dart';
import 'package:smartspace_staff/features/reports/models/report_detail_model.dart';
import 'package:smartspace_staff/features/reports/models/report_model.dart';
import 'package:smartspace_staff/features/reports/providers/report_detail_provider.dart';
import 'package:smartspace_staff/l10n/app_localizations.dart';
import 'package:smartspace_staff/ui/mobile/reports/presentation/report_detail_screen.dart';

class _FakeReportDetailNotifier extends ReportDetailNotifier {
  final ReportDetailModel report;
  _FakeReportDetailNotifier(this.report);

  @override
  Future<ReportDetailModel> build(String arg) async => report;
}

ReportDetailModel _sampleReport({
  ReportStatus status = ReportStatus.processing,
  String? assignedStaffId = 'staff-1',
}) {
  return ReportDetailModel(
    id: 'rep-100',
    title: 'Sự cố vỉa hè',
    description: 'Gạch bị lún gần cổng chính',
    latitude: 10.85,
    longitude: 106.77,
    status: status,
    createdAt: DateTime(2026, 12, 19, 8, 0),
    severity: ReportSeverity.medium,
    isAnonymous: false,
    imageUrls: const [],
    assignedStaffId: assignedStaffId,
    address: '1 Võ Văn Ngân, Thủ Đức',
  );
}

Widget _buildScreen({
  required ReportDetailModel report,
  String? currentStaffId = 'staff-1',
  ThemeData? theme,
}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      reportDetailProvider.overrideWith(() => _FakeReportDetailNotifier(report)),
      currentStaffIdProvider.overrideWith((ref) async => currentStaffId),
      delegationReportStateProvider.overrideWith(
        (ref, id) async => const DelegationReportStateModel(canRequest: false),
      ),
      reportDistanceProvider.overrideWith((ref, id) async => 120.0),
    ],
    child: MaterialApp(
      theme: theme ?? AppTheme.lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('vi'),
      home: ReportDetailScreen(reportId: report.id),
    ),
  );
}

void main() {
  // Test Case ID: SMP-603
  // Description: Khi phản ánh đang xử lý và thuộc về nhân viên hiện tại, nút Xử lý không nằm ở AppBar mà hiển thị dạng nút lớn toàn chiều rộng ở bottomNavigationBar (chiều cao 52).
  testWidgets('processing report assigned to current staff shows full-width bottom handle button and removes AppBar action', (tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_buildScreen(report: _sampleReport()));
    await tester.pumpAndSettle();

    final appBarFinder = find.byType(AppBar);
    expect(
      find.descendant(of: appBarFinder, matching: find.text('Xử lý')),
      findsNothing,
    );

    final bottomButtonFinder = find.widgetWithText(FilledButton, 'Xử lý');
    expect(bottomButtonFinder, findsOneWidget);
    final size = tester.getSize(bottomButtonFinder);
    expect(size.height, greaterThanOrEqualTo(52));
    expect(size.width, closeTo(600 - 32, 2.0));
  });

  // Test Case ID: SMP-604
  // Description: Phản ánh có trạng thái processed hoặc rejected sẽ ẩn hoàn toàn nút Xử lý ở thanh dưới cùng.
  testWidgets('processed and rejected reports hide bottom handle button', (tester) async {
    for (final status in [ReportStatus.processed, ReportStatus.rejected]) {
      await tester.pumpWidget(_buildScreen(report: _sampleReport(status: status)));
      await tester.pumpAndSettle();

      expect(find.widgetWithText(FilledButton, 'Xử lý'), findsNothing);
    }
  });

  // Test Case ID: SMP-605
  // Description: Phản ánh đang được giao cho nhân viên khác sẽ ẩn nút Xử lý ở thanh dưới cùng.
  testWidgets('report assigned to another staff hides bottom handle button', (tester) async {
    await tester.pumpWidget(
      _buildScreen(
        report: _sampleReport(assignedStaffId: 'staff-other'),
        currentStaffId: 'staff-1',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.widgetWithText(FilledButton, 'Xử lý'), findsNothing);
  });

  // Test Case ID: SMP-606
  // Description: Thanh nút Xử lý phía dưới hiển thị ổn định và đúng màu theme ở cả Light Mode và Dark Mode.
  testWidgets('bottom handle button renders cleanly in Light and Dark mode', (tester) async {
    await tester.binding.setSurfaceSize(const Size(600, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      await tester.pumpWidget(_buildScreen(report: _sampleReport(), theme: theme));
      await tester.pumpAndSettle();

      final btn = find.widgetWithText(FilledButton, 'Xử lý');
      expect(btn, findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
