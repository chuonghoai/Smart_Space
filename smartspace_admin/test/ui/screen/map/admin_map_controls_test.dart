import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:smartspace_admin/features/map/application/map_providers.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/ui/screen/map/widgets/map_controls.dart';
import 'package:smartspace_admin/ui/screen/map/widgets/map_density_legend.dart';
import 'package:smartspace_admin/ui/screen/map/widgets/map_filter_bottom_sheet.dart';
import 'package:smartspace_admin/ui/screen/map/widgets/map_legend.dart';
import 'package:smartspace_admin/ui/screen/map/widgets/map_settings_bottom_sheet.dart';

Widget _buildTestApp(Widget child) {
  return ProviderScope(
    overrides: [
      mapStaffListProvider.overrideWith((ref) => Future.value([])),
    ],
    child: MaterialApp(
      localizationsDelegates: const [
        AppLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      locale: const Locale('vi'),
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  // Test Case ID: SMP-129
  // Description: Kiểm tra MapDensityLegend hiển thị icon, tiêu đề và 3 mức chú giải mật độ phản ánh.
  testWidgets('MapDensityLegend renders 3 density levels and title', (tester) async {
    await tester.pumpWidget(_buildTestApp(const MapDensityLegend()));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.layers_rounded), findsOneWidget);
    expect(find.text('Mật độ phản ánh'), findsOneWidget);
    expect(find.text('1–2 phản ánh (Thấp)'), findsOneWidget);
    expect(find.text('3–5 phản ánh (Trung bình)'), findsOneWidget);
    expect(find.text('Trên 5 phản ánh (Cao)'), findsOneWidget);
  });

  // Test Case ID: SMP-130
  // Description: Kiểm tra MapLegend hiển thị đủ 4 nhãn trạng thái phản ánh bằng tiếng Việt.
  testWidgets('MapLegend renders 4 status colors without exception', (tester) async {
    await tester.pumpWidget(_buildTestApp(const MapLegend()));
    await tester.pumpAndSettle();

    expect(find.text('Đang chờ'), findsOneWidget);
    expect(find.text('Đang xử lý'), findsOneWidget);
    expect(find.text('Đã xử lý'), findsOneWidget);
    expect(find.text('Từ chối'), findsOneWidget);
  });

  // Test Case ID: SMP-131
  // Description: Kiểm tra MapControls hiển thị 3 nút điều khiển, badge số bộ lọc và kích hoạt callback khi nhấn.
  testWidgets('MapControls renders settings, my location, and filter buttons', (tester) async {
    bool settingsTapped = false;
    bool locationTapped = false;
    bool filterTapped = false;

    await tester.pumpWidget(_buildTestApp(
      Stack(
        children: [
          MapControls(
            isDensityActive: true,
            onSettingsPressed: () => settingsTapped = true,
            onMyLocationPressed: () => locationTapped = true,
            onFilterPressed: () => filterTapped = true,
            isFilterActive: true,
            activeFilterCount: 2,
          ),
        ],
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.layers_outlined), findsOneWidget);
    expect(find.byIcon(Icons.my_location), findsOneWidget);
    expect(find.byIcon(Icons.filter_list_rounded), findsOneWidget);
    expect(find.text('2'), findsOneWidget); // badge count

    await tester.tap(find.byIcon(Icons.layers_outlined));
    expect(settingsTapped, isTrue);

    await tester.tap(find.byIcon(Icons.my_location));
    expect(locationTapped, isTrue);

    await tester.tap(find.byIcon(Icons.filter_list_rounded));
    expect(filterTapped, isTrue);
  });

  // Test Case ID: SMP-132
  // Description: Kiểm tra MapSettingsBottomSheet chỉ hiển thị công tắc mật độ và gọi đúng callback (không lặp bộ lọc trạng thái/thời gian).
  testWidgets('MapSettingsBottomSheet renders density toggle without duplicate filters', (tester) async {
    bool? densityValue;

    await tester.pumpWidget(_buildTestApp(
      MapSettingsBottomSheet(
        isDensityEnabled: true,
        onDensityToggle: (val) => densityValue = val,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Cài đặt bản đồ'), findsOneWidget);
    expect(find.text('Mật độ phản ánh'), findsOneWidget);
    expect(find.byType(Switch), findsOneWidget);

    // Toggle switch
    await tester.tap(find.byType(Switch));
    expect(densityValue, isFalse);

    // Duplicate status/timeframe filters removed
    expect(find.byType(FilterChip), findsNothing);
    expect(find.text('Đang chờ'), findsNothing);
    expect(find.text('3 tháng'), findsNothing);
  });

  // Test Case ID: SMP-133
  // Description: Kiểm tra MapFilterBottomSheet hiển thị đầy đủ các nhóm bộ lọc (1 tiêu đề Khoảng thời gian duy nhất) và nút Xóa bộ lọc / Áp dụng.
  testWidgets('MapFilterBottomSheet renders all filter sections and clear/apply buttons', (tester) async {
    await tester.pumpWidget(_buildTestApp(const MapFilterBottomSheet()));
    await tester.pumpAndSettle();

    expect(find.text('Lọc phản ánh'), findsOneWidget);
    expect(find.text('Trạng thái'), findsOneWidget);
    expect(find.text('Mức độ'), findsOneWidget);
    expect(find.text('Khoảng thời gian'), findsOneWidget);
    expect(find.text('Chọn khoảng ngày tùy chỉnh'), findsOneWidget);
    expect(find.text('Người được giao'), findsOneWidget);
    expect(find.text('Xóa bộ lọc'), findsOneWidget);
    expect(find.text('Áp dụng'), findsOneWidget);
  });
}
