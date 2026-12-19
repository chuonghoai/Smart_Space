import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shared/core/theme/app_theme.dart';
import 'package:smartspace_admin/features/reports/application/report_list_providers.dart';
import 'package:smartspace_admin/features/reports/application/report_providers.dart';
import 'package:smartspace_admin/features/reports/models/staff_model.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/ui/screen/reports/widgets/report_filter_bar.dart';

class _FakeStaffsNotifier extends StaffsNotifier {
  @override
  Future<List<StaffModel>> build() async => const [];
}

Widget _wrapFilterBar({
  ProviderContainer? container,
  ThemeData? theme,
}) {
  final app = MaterialApp(
    theme: theme ?? AppTheme.lightTheme,
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    locale: const Locale('vi'),
    home: const Scaffold(
      body: Padding(
        padding: EdgeInsets.all(16),
        child: ReportFilterBar(),
      ),
    ),
  );
  if (container != null) {
    return UncontrolledProviderScope(container: container, child: app);
  }
  return ProviderScope(
    key: UniqueKey(),
    overrides: [
      staffsProvider.overrideWith(_FakeStaffsNotifier.new),
    ],
    child: app,
  );
}

void main() {
  // Test Case ID: SMP-614
  // Description: ReportFilterBar mặc định thu gọn nhóm lọc nâng cao, chỉ hiển thị chip trạng thái nhanh và nút Bộ lọc.
  testWidgets('ReportFilterBar starts collapsed showing only status chips and filter toggle', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_wrapFilterBar());
    await tester.pumpAndSettle();

    expect(find.widgetWithText(ChoiceChip, 'Tất cả'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Bộ lọc'), findsOneWidget);
    expect(find.text('Chi tiết'), findsNothing);
    expect(find.text('Tình trạng hạn xử lý'), findsNothing);
    expect(find.byType(FilterChip), findsNothing);
  });

  // Test Case ID: SMP-615
  // Description: Mở rộng nút Bộ lọc trong ReportFilterBar hiển thị đầy đủ nhóm Chi tiết và SLA; chọn Quá hạn cập nhật provider và đổi nhãn thành Bộ lọc (1).
  testWidgets('expanding filters reveals advanced groups and selecting Overdue updates badge count', (tester) async {
    final container = ProviderContainer(
      overrides: [
        staffsProvider.overrideWith(_FakeStaffsNotifier.new),
      ],
    );
    addTearDown(container.dispose);

    await tester.binding.setSurfaceSize(const Size(1100, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_wrapFilterBar(container: container));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(OutlinedButton, 'Bộ lọc'));
    await tester.pumpAndSettle();

    expect(find.text('Chi tiết'), findsOneWidget);
    expect(find.text('Tình trạng hạn xử lý'), findsOneWidget);
    expect(find.byType(FilterChip), findsNWidgets(3));

    await tester.tap(find.byType(FilterChip).first);
    await tester.pumpAndSettle();

    expect(container.read(reportFilterProvider).overdueOnly, isTrue);
    expect(find.widgetWithText(OutlinedButton, 'Bộ lọc (1)'), findsOneWidget);
  });

  // Test Case ID: SMP-616
  // Description: Khi thu gọn lúc đang bật lọc Quá hạn, ReportFilterBar hiện chip gỡ nhanh (InputChip) và nút Xóa bộ lọc; bấm xóa trên chip sẽ tắt overdueOnly.
  testWidgets('collapsing with active Overdue filter shows removable InputChip', (tester) async {
    final container = ProviderContainer(
      overrides: [
        staffsProvider.overrideWith(_FakeStaffsNotifier.new),
      ],
    );
    addTearDown(container.dispose);

    await tester.binding.setSurfaceSize(const Size(1100, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(_wrapFilterBar(container: container));
    await tester.pumpAndSettle();

    // Expand, select overdue, then collapse
    await tester.tap(find.widgetWithText(OutlinedButton, 'Bộ lọc'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FilterChip).first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(OutlinedButton, 'Bộ lọc (1)'));
    await tester.pumpAndSettle();

    expect(find.byType(InputChip), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Xóa bộ lọc'), findsOneWidget);

    final chip = tester.widget<InputChip>(find.byType(InputChip));
    chip.onDeleted?.call();
    await tester.pumpAndSettle();

    expect(container.read(reportFilterProvider).overdueOnly, isFalse);
    expect(find.byType(InputChip), findsNothing);
    expect(find.widgetWithText(OutlinedButton, 'Bộ lọc'), findsOneWidget);
  });

  // Test Case ID: SMP-617
  // Description: ReportFilterBar (trạng thái mở rộng) hiển thị ổn định ở cả Light Mode và Dark Mode không phát sinh ngoại lệ.
  testWidgets('ReportFilterBar renders cleanly in Light and Dark mode', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1100, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      await tester.pumpWidget(_wrapFilterBar(theme: theme));
      await tester.pumpAndSettle();

      await tester.tap(find.widgetWithText(OutlinedButton, 'Bộ lọc'));
      await tester.pumpAndSettle();

      expect(find.text('Chi tiết'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
