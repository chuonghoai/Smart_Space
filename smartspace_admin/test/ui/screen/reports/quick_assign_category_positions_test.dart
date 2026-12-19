import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shared/core/theme/app_theme.dart';
import 'package:smartspace_admin/features/category/application/category_providers.dart';
import 'package:smartspace_admin/features/category/models/category_model.dart';
import 'package:smartspace_admin/features/position/application/position_providers.dart';
import 'package:smartspace_admin/features/position/models/position_model.dart';
import 'package:smartspace_admin/features/reports/application/report_providers.dart';
import 'package:smartspace_admin/features/reports/models/auto_assign_models.dart';
import 'package:smartspace_admin/features/reports/models/report_detail_model.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/ui/screen/reports/widgets/assign_report_category_dialog.dart';
import 'package:smartspace_admin/ui/screen/reports/widgets/auto_assign_widgets.dart';
import 'package:smartspace_admin/ui/screen/reports/widgets/quick_assign_category_positions_dialog.dart';

Widget _wrapApp({
  required Widget child,
  List<Override> overrides = const [],
  ThemeData? theme,
  Locale locale = const Locale('vi'),
}) {
  return ProviderScope(
    key: UniqueKey(),
    overrides: overrides,
    child: MaterialApp(
      theme: theme ?? AppTheme.lightTheme,
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      home: Scaffold(body: child),
    ),
  );
}

ReportDetailModel _pendingReport({String? categoryId = 'cat-1'}) {
  final now = DateTime(2026, 12, 19);
  return ReportDetailModel(
    id: 'rep-1',
    title: 'Đèn đường hỏng',
    description: 'Đèn trước cổng bị tắt',
    status: 'PENDING',
    severity: 'medium',
    images: const [],
    isAnonymous: false,
    createdAt: now,
    updatedAt: now,
    categoryId: categoryId,
  );
}

void main() {
  // Test Case ID: SMP-589
  // Description: Hộp thoại gán chức vụ nhanh hiển thị chức vụ đang hoạt động, giữ lại chức vụ cũ ngừng hoạt động, khóa nút Xác nhận khi chưa chọn và gửi đúng positionIds.
  testWidgets('QuickAssignCategoryPositionsDialog preserves inactive position, validates selection, and saves positionIds', (tester) async {
      List<String>? savedIds;
      final category = const CategoryModel(
        id: 'cat-1',
        code: 'LIGHTING',
        nameVi: 'Chiếu sáng',
        nameEn: 'Lighting',
        positions: [
          CategoryPositionRef(
            id: 'pos-old',
            code: 'OLD',
            name: 'Đội cũ (tạm ngưng)',
            active: false,
          ),
        ],
      );

      final activePositions = [
        PositionModel(id: 'pos-1', name: 'Kỹ thuật điện', code: 'ELEC', active: true),
        PositionModel(id: 'pos-2', name: 'Hạ tầng', code: 'INFRA', active: true),
      ];

      await tester.pumpWidget(
        _wrapApp(
          overrides: [
            activePositionsProvider.overrideWith((ref) async => activePositions),
          ],
          child: QuickAssignCategoryPositionsDialog(
            category: category,
            reportId: 'rep-1',
            onSaveOverride: (ids) async {
              savedIds = ids;
              return CategoryModel(
                id: category.id,
                code: category.code,
                nameVi: category.nameVi,
                nameEn: category.nameEn,
                positions: [
                  for (final id in ids)
                    CategoryPositionRef(id: id, code: id, name: id),
                ],
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Đội cũ (tạm ngưng)'), findsOneWidget);
      expect(find.text('Kỹ thuật điện'), findsOneWidget);
      expect(find.text('Hạ tầng'), findsOneWidget);

      // Deselect existing inactive position -> confirm button must become disabled
      await tester.tap(find.widgetWithText(FilterChip, 'Đội cũ (tạm ngưng)'));
      await tester.pumpAndSettle();

      final disabledConfirm = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Xác nhận'),
      );
      expect(disabledConfirm.onPressed, isNull);

      // Select active position -> confirm button enables and sends updated positionIds
      await tester.tap(find.widgetWithText(FilterChip, 'Kỹ thuật điện'));
      await tester.pumpAndSettle();

      final enabledConfirm = tester.widget<FilledButton>(
        find.widgetWithText(FilledButton, 'Xác nhận'),
      );
      expect(enabledConfirm.onPressed, isNotNull);

      await tester.tap(find.widgetWithText(FilledButton, 'Xác nhận'));
      await tester.pumpAndSettle();

      expect(savedIds, equals(['pos-1']));
    },
  );

  // Test Case ID: SMP-590
  // Description: SmartRecommendationPanel hiển thị nút Gán chức vụ nhanh khi fallback là no_mapped_positions và giữ nút Gán danh mục cho NO_CATEGORY.
  testWidgets('SmartRecommendationPanel shows quick assign positions only for no_mapped_positions fallback', (tester) async {
      var assignPositionsTapped = 0;
      var assignCategoryTapped = 0;

      final noMappedRecs = const AutoAssignRecommendationModel(
        reportId: 'rep-1',
        categoryId: 'cat-1',
        currentMode: 'AUTO',
        maxRadiusKm: 15,
        maxConcurrentTasks: 10,
        totalEligibleCandidates: 0,
        fallbackReason: 'auto_assign.fallback.no_mapped_positions',
        fallbackMessage: 'Danh mục phản ánh chưa được gán chức vụ phụ trách',
      );

      await tester.pumpWidget(
        _wrapApp(
          overrides: [
            reportRecommendationsProvider('rep-1')
                .overrideWith((ref) async => noMappedRecs),
          ],
          child: SingleChildScrollView(
            child: SmartRecommendationPanel(
              report: _pendingReport(categoryId: 'cat-1'),
              selectedStaffId: null,
              isSubmitting: false,
              onSelectCandidate: (_) {},
              onAssignNow: (_) {},
              onAutoAssign: () {},
              onAssignCategory: () => assignCategoryTapped++,
              onAssignPositions: () => assignPositionsTapped++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Gán chức vụ nhanh'), findsOneWidget);
      await tester.tap(find.text('Gán chức vụ nhanh'));
      await tester.pump();
      expect(assignPositionsTapped, 1);
      expect(assignCategoryTapped, 0);

      // Now verify NO_CATEGORY still shows assign category button, not quick assign positions
      final noCategoryRecs = const AutoAssignRecommendationModel(
        reportId: 'rep-2',
        currentMode: 'AUTO',
        maxRadiusKm: 15,
        maxConcurrentTasks: 10,
        totalEligibleCandidates: 0,
        fallbackReason: 'NO_CATEGORY',
        fallbackMessage: 'Phản ánh chưa có danh mục',
      );

      final noCategoryReport = ReportDetailModel(
        id: 'rep-2',
        title: 'Đèn đường hỏng',
        description: 'Đèn trước cổng bị tắt',
        status: 'PENDING',
        severity: 'medium',
        images: const [],
        isAnonymous: false,
        createdAt: DateTime(2026, 12, 19),
        updatedAt: DateTime(2026, 12, 19),
        categoryId: null,
      );

      await tester.pumpWidget(
        _wrapApp(
          overrides: [
            reportRecommendationsProvider('rep-2')
                .overrideWith((ref) async => noCategoryRecs),
          ],
          child: SingleChildScrollView(
            child: SmartRecommendationPanel(
              report: noCategoryReport,
              selectedStaffId: null,
              isSubmitting: false,
              onSelectCandidate: (_) {},
              onAssignNow: (_) {},
              onAutoAssign: () {},
              onAssignCategory: () => assignCategoryTapped++,
              onAssignPositions: () => assignPositionsTapped++,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Gán chức vụ nhanh'), findsNothing);
      expect(find.text('Gán danh mục thủ công'), findsOneWidget);
    },
  );

  // Test Case ID: SMP-591
  // Description: AssignReportCategoryDialog hiển thị cảnh báo chưa gán chức vụ kèm nút Gán chức vụ nhanh cho danh mục trống chức vụ và ẩn nút ở danh mục đã có chức vụ.
  testWidgets('AssignReportCategoryDialog shows quick assign positions action only for unmapped categories', (tester) async {
      final categories = const [
        CategoryModel(
          id: 'cat-unmapped',
          code: 'WATER',
          nameVi: 'Cấp thoát nước',
          nameEn: 'Water',
          positions: [],
        ),
        CategoryModel(
          id: 'cat-mapped',
          code: 'ELEC',
          nameVi: 'Chiếu sáng',
          nameEn: 'Lighting',
          positions: [
            CategoryPositionRef(id: 'pos-1', code: 'ELEC', name: 'Kỹ thuật điện'),
          ],
        ),
      ];

      await tester.pumpWidget(
        _wrapApp(
          overrides: [
            activeCategoriesProvider.overrideWith((ref) async => categories),
          ],
          child: const AssignReportCategoryDialog(reportId: 'rep-1'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Chưa gán chức vụ'), findsOneWidget);
      expect(find.text('Gán chức vụ nhanh'), findsOneWidget);
      expect(find.text('Kỹ thuật điện'), findsOneWidget);
    },
  );

  // Test Case ID: SMP-592
  // Description: QuickAssignCategoryPositionsDialog hiển thị ổn định ở cả Light Mode và Dark Mode không phát sinh ngoại lệ.
  testWidgets('QuickAssignCategoryPositionsDialog renders cleanly in Light and Dark mode', (tester) async {
      final category = const CategoryModel(
        id: 'cat-1',
        code: 'LIGHTING',
        nameVi: 'Chiếu sáng',
        nameEn: 'Lighting',
      );
      final positions = [
        PositionModel(id: 'pos-1', name: 'Kỹ thuật điện', code: 'ELEC', active: true),
      ];

      for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
        await tester.pumpWidget(
          _wrapApp(
            theme: theme,
            overrides: [
              activePositionsProvider.overrideWith((ref) async => positions),
            ],
            child: QuickAssignCategoryPositionsDialog(
              category: category,
              reportId: 'rep-1',
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Gán chức vụ cho Chiếu sáng'), findsOneWidget);
        expect(find.text('Kỹ thuật điện'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    },
  );
}
