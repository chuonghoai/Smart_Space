import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shared/core/theme/app_theme.dart';
import 'package:smartspace_client/features/reports/models/map_report_filter.dart';
import 'package:smartspace_client/features/reports/models/report_model.dart';
import 'package:smartspace_client/features/reports/models/report_timeframe.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/ui/components/map_controls.dart';
import 'package:smartspace_client/ui/components/map_density_legend.dart';
import 'package:smartspace_client/ui/components/map_settings_bottom_sheet.dart';
import 'package:smartspace_client/ui/components/report_info_sheet.dart';

Widget createLocalizedApp(
  Widget child, {
  Locale locale = const Locale('vi'),
  ThemeData? theme,
}) {
  return MaterialApp(
    theme: theme ?? AppTheme.lightTheme,
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    supportedLocales: const [
      Locale('vi'),
      Locale('en'),
    ],
    locale: locale,
    home: Scaffold(body: child),
  );
}

void main() {
  group('Map Density UI Components Tests', () {
    // Test Case ID: SMP-052
    // Description: Kiểm tra MapDensityLegend hiển thị đúng icon layers, tiêu đề "Mật độ phản ánh" và 3 mốc chú giải Thấp, Trung bình, Cao.
    testWidgets('MapDensityLegend renders correct elements', (tester) async {
      await tester.pumpWidget(createLocalizedApp(const MapDensityLegend()));
      await tester.pumpAndSettle();

      expect(find.byType(MapDensityLegend), findsOneWidget);
      expect(find.byIcon(Icons.layers_rounded), findsOneWidget);
      expect(find.text('Mật độ phản ánh'), findsOneWidget);
      expect(find.text('1–2 phản ánh (Thấp)'), findsOneWidget);
      expect(find.text('3–5 phản ánh (Trung bình)'), findsOneWidget);
      expect(find.text('Trên 5 phản ánh (Cao)'), findsOneWidget);
    });

    // Test Case ID: SMP-053
    // Description: Kiểm tra MapSettingsBottomSheet hiển thị đầy đủ Switch mật độ, chip bộ lọc và khoảng thời gian, đồng thời kích hoạt các callback khi tương tác.
    testWidgets('MapSettingsBottomSheet renders, triggers toggle, and selects filter and timeframe', (tester) async {
      bool toggledValue = false;
      MapReportFilter selectedFilter = MapReportFilter.all;
      ReportTimeframe selectedTimeframe = ReportTimeframe.all;

      await tester.pumpWidget(
        createLocalizedApp(
          MapSettingsBottomSheet(
            isDensityEnabled: false,
            currentFilter: MapReportFilter.all,
            currentTimeframe: ReportTimeframe.all,
            onDensityToggle: (val) {
              toggledValue = val;
            },
            onFilterSelected: (filter) {
              selectedFilter = filter;
            },
            onTimeframeSelected: (tf) {
              selectedTimeframe = tf;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Cài đặt bản đồ'), findsOneWidget);
      expect(find.text('Hiển thị mật độ phản ánh'), findsOneWidget);
      expect(find.text('Bộ lọc báo cáo'), findsOneWidget);
      expect(find.text('Khoảng thời gian'), findsOneWidget);
      expect(find.byType(Switch), findsOneWidget);

      // Verify status filter chips exist
      expect(find.text('Tất cả'), findsNWidgets(2)); // Status 'Tất cả' and Timeframe 'Tất cả'
      expect(find.text('Phản ánh của tôi'), findsOneWidget);
      expect(find.text('Đang chờ'), findsOneWidget);
      expect(find.text('Đang xử lý'), findsOneWidget);
      expect(find.text('Đã xử lý'), findsOneWidget);

      // Verify timeframe chips exist
      expect(find.text('1 tháng'), findsOneWidget);
      expect(find.text('3 tháng'), findsOneWidget);
      expect(find.text('6 tháng'), findsOneWidget);
      expect(find.text('9 tháng'), findsOneWidget);
      expect(find.text('12 tháng'), findsOneWidget);

      // Toggle switch
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      expect(toggledValue, isTrue);

      // Tap filter chip
      await tester.tap(find.text('Đang chờ'));
      await tester.pumpAndSettle();
      expect(selectedFilter, equals(MapReportFilter.pending));

      // Tap timeframe chip
      await tester.tap(find.text('3 tháng'));
      await tester.pumpAndSettle();
      expect(selectedTimeframe, equals(ReportTimeframe.month3));
    });

    // Test Case ID: SMP-054
    // Description: Kiểm tra MapControls hiển thị nút cài đặt (icon tune_rounded) và gọi callback onSettingsPressed khi chạm.
    testWidgets('MapControls includes settings button and fires callback', (tester) async {
      bool settingsClicked = false;

      await tester.pumpWidget(
        createLocalizedApp(
          Stack(
            children: [
              MapControls(
                showDangerous: true,
                showNormal: true,
                hasActiveFilters: true,
                onSettingsPressed: () {
                  settingsClicked = true;
                },
                onMyLocationPressed: () {},
                onFilterChanged: ({showDangerous, showNormal}) {},
                onRefreshPressed: () {},
              ),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.tune_rounded), findsOneWidget);

      await tester.tap(find.byIcon(Icons.tune_rounded));
      await tester.pumpAndSettle();

      expect(settingsClicked, isTrue);
    });

    // Test Case ID: SMP-055
    // Description: Kiểm tra ReportInfoSheet hiển thị tiêu đề, mô tả, icon điều hướng và kích hoạt onViewDetail khi chạm.
    testWidgets('ReportInfoSheet renders and triggers onViewDetail when tapped', (tester) async {
      bool detailClicked = false;
      final report = ReportModel(
        id: 'test-report-123',
        title: 'Hố ga mất nắp',
        description: 'Đường Nguyễn Huệ hố ga nguy hiểm',
        imageUrl: '',
        latitude: 10.7769,
        longitude: 106.7009,
        status: ReportStatus.pending,
        createdAt: DateTime(2026, 1, 1),
      );

      await tester.pumpWidget(
        createLocalizedApp(
          ReportInfoSheet(
            report: report,
            onViewDetail: () {
              detailClicked = true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Hố ga mất nắp'), findsOneWidget);
      expect(find.text('Đường Nguyễn Huệ hố ga nguy hiểm'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_forward_ios_rounded), findsOneWidget);

      // Tap on the sheet
      await tester.tap(find.byType(ReportInfoSheet));
      await tester.pumpAndSettle();

      expect(detailClicked, isTrue);
    });

    // Test Case ID: SMP-631
    // Description: Nút bật lớp mật độ trên thanh công cụ bản đồ hiển thị nhãn rõ ràng, đổi trạng thái trực quan và phản hồi sau 1 chạm (C2).
    testWidgets('MapDensityToolbarButton displays label, toggles active state on 1 tap', (tester) async {
      bool isEnabled = false;
      int tapCount = 0;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return createLocalizedApp(
              Center(
                child: MapDensityToolbarButton(
                  isEnabled: isEnabled,
                  onPressed: () {
                    tapCount++;
                    setState(() => isEnabled = !isEnabled);
                  },
                ),
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(MapDensityToolbarButton.buttonKey), findsOneWidget);
      expect(find.text('Mật độ'), findsOneWidget);
      expect(find.byIcon(Icons.layers_outlined), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsNothing);

      final inactiveMaterial = tester.widget<Material>(
        find.byKey(MapDensityToolbarButton.buttonKey),
      );
      expect(inactiveMaterial.color, AppTheme.lightTheme.colorScheme.surface);

      // 1-tap toggle ON
      await tester.tap(find.byKey(MapDensityToolbarButton.buttonKey));
      await tester.pumpAndSettle();

      expect(tapCount, 1);
      expect(isEnabled, isTrue);
      expect(find.byIcon(Icons.layers_rounded), findsOneWidget);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

      final activeMaterial = tester.widget<Material>(
        find.byKey(MapDensityToolbarButton.buttonKey),
      );
      expect(
        activeMaterial.color,
        AppTheme.lightTheme.colorScheme.primaryContainer,
      );
    });

    // Test Case ID: SMP-632
    // Description: MapDensityToolbarButton hiển thị chỉ báo tải khi isLoading=true và đồng bộ hiển thị chú giải MapDensityLegend khi bật/tắt (C2).
    testWidgets('MapDensityToolbarButton shows loading indicator and syncs MapDensityLegend', (tester) async {
      bool isEnabled = false;
      bool isLoading = false;

      await tester.pumpWidget(
        StatefulBuilder(
          builder: (context, setState) {
            return createLocalizedApp(
              Stack(
                children: [
                  Positioned(
                    top: 12,
                    left: 12,
                    child: MapDensityToolbarButton(
                      isEnabled: isEnabled,
                      isLoading: isLoading,
                      onPressed: () {
                        setState(() {
                          isEnabled = !isEnabled;
                          isLoading = isEnabled;
                        });
                      },
                    ),
                  ),
                  if (isEnabled)
                    const Positioned(
                      bottom: 12,
                      left: 12,
                      child: MapDensityLegend(),
                    ),
                ],
              ),
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(MapDensityLegend), findsNothing);
      expect(find.byType(CircularProgressIndicator), findsNothing);

      // Enable density layer -> loading indicator + legend appear
      await tester.tap(find.byKey(MapDensityToolbarButton.buttonKey));
      await tester.pump();

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(MapDensityLegend), findsOneWidget);

      // Disable density layer -> legend & spinner disappear
      await tester.tap(find.byKey(MapDensityToolbarButton.buttonKey));
      await tester.pumpAndSettle();

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(MapDensityLegend), findsNothing);
    });

    // Test Case ID: SMP-633
    // Description: MapDensityToolbarButton và MapControls hiển thị ổn định trên cả Light Mode (VI) và Dark Mode (EN) (C2).
    testWidgets('MapDensityToolbarButton and MapControls render cleanly in Light VI and Dark EN', (tester) async {
      for (final mode in [
        (theme: AppTheme.lightTheme, locale: const Locale('vi'), expectedLabel: 'Mật độ'),
        (theme: AppTheme.darkTheme, locale: const Locale('en'), expectedLabel: 'Density'),
      ]) {
        await tester.pumpWidget(
          createLocalizedApp(
            Stack(
              children: [
                Positioned(
                  top: 12,
                  left: 12,
                  child: MapDensityToolbarButton(
                    isEnabled: true,
                    onPressed: () {},
                  ),
                ),
                MapControls(
                  showDangerous: true,
                  showNormal: true,
                  hasActiveFilters: false,
                  onSettingsPressed: () {},
                  onMyLocationPressed: () {},
                  onFilterChanged: ({showDangerous, showNormal}) {},
                  onRefreshPressed: () {},
                ),
              ],
            ),
            locale: mode.locale,
            theme: mode.theme,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(mode.expectedLabel), findsOneWidget);
        expect(find.byIcon(Icons.layers_rounded), findsOneWidget);
        expect(find.byIcon(Icons.tune_rounded), findsOneWidget);
        expect(tester.takeException(), isNull);

        final mat = tester.widget<Material>(
          find.byKey(MapDensityToolbarButton.buttonKey),
        );
        expect(mat.color, mode.theme.colorScheme.primaryContainer);
      }
    });
  });
}
