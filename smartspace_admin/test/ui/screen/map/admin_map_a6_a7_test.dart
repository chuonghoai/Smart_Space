import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shared/core/theme/app_theme.dart';
import 'package:smartspace_admin/features/map/application/map_providers.dart';
import 'package:smartspace_admin/features/map/models/map_report_model.dart';
import 'package:smartspace_admin/features/reports/models/report_filter_model.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/ui/screen/map/widgets/map_filter_bottom_sheet.dart';
import 'package:smartspace_admin/ui/screen/map/widgets/map_report_sheet.dart';
import 'package:smartspace_admin/ui/screen/map/widgets/map_settings_bottom_sheet.dart';

Widget _wrapApp(Widget child, {ThemeData? theme, List<Override> overrides = const []}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: overrides,
    child: MaterialApp(
      theme: theme ?? AppTheme.lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('vi'),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  // Test Case ID: SMP-611
  // Description: MapReportSheet hiển thị nhãn mức độ tiếng Việt (Thấp/Trung bình/Cao/Nghiêm trọng) thay vì chuỗi tiếng Anh thô LOW/MEDIUM/HIGH/CRITICAL.
  testWidgets('MapReportSheet renders localized Vietnamese severity labels', (tester) async {
    final cases = {
      'low': ('Thấp', 'LOW'),
      'medium': ('Trung bình', 'MEDIUM'),
      'high': ('Cao', 'HIGH'),
      'critical': ('Nghiêm trọng', 'CRITICAL'),
    };

    for (final entry in cases.entries) {
      await tester.pumpWidget(
        _wrapApp(
          MapReportSheet(
            report: MapReportModel(
              id: 'r-${entry.key}',
              title: 'Báo cáo test',
              status: 'pending',
              severity: entry.key,
              latitude: 10.85,
              longitude: 106.77,
              createdAt: DateTime(2026, 12, 19, 10, 0),
            ),
            onViewDetail: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text(entry.value.$1), findsOneWidget);
      expect(find.text(entry.value.$2), findsNothing);
    }
  });

  // Test Case ID: SMP-612
  // Description: MapFilterBottomSheet chỉ có 1 mục Khoảng thời gian và tự xóa khoảng ngày tùy chỉnh (from/to) khi người dùng chọn chip mốc thời gian có sẵn.
  testWidgets('MapFilterBottomSheet merges timeframe heading and clears custom dates when preset selected', (tester) async {
    final container = ProviderContainer(
      overrides: [
        mapStaffListProvider.overrideWith((ref) async => const []),
      ],
    );
    addTearDown(container.dispose);

    container.read(mapFilterProvider.notifier).state = ReportFilter(
      size: 500,
      from: DateTime(2026, 11, 1),
      to: DateTime(2026, 11, 30),
    );

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('vi'),
          home: const Scaffold(body: MapFilterBottomSheet()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Khoảng thời gian'), findsOneWidget);
    expect(find.text('01/11/2026 - 30/11/2026'), findsOneWidget);

    await tester.tap(find.text('3 tháng'));
    await tester.pumpAndSettle();

    final updated = container.read(mapFilterProvider);
    expect(updated.timeframe, '3m');
    expect(updated.from, isNull);
    expect(updated.to, isNull);
    expect(find.text('Chọn khoảng ngày tùy chỉnh'), findsOneWidget);
  });

  // Test Case ID: SMP-613
  // Description: MapSettingsBottomSheet và MapFilterBottomSheet hiển thị ổn định với theme tokens ở cả Light Mode và Dark Mode.
  testWidgets('MapSettingsBottomSheet and MapFilterBottomSheet render cleanly in Light and Dark mode', (tester) async {
    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      await tester.pumpWidget(
        _wrapApp(
          Column(
            children: [
              MapSettingsBottomSheet(
                isDensityEnabled: false,
                onDensityToggle: (_) {},
              ),
              const Expanded(child: MapFilterBottomSheet()),
            ],
          ),
          theme: theme,
          overrides: [
            mapStaffListProvider.overrideWith((ref) async => const []),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Cài đặt bản đồ'), findsOneWidget);
      expect(find.text('Lọc phản ánh'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
