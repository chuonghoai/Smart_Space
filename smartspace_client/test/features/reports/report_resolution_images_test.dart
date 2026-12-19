import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shared/core/api/api_response.dart';
import 'package:mobile_shared/core/theme/app_theme.dart';
import 'package:mobile_shared/core/widgets/fullscreen_image_viewer.dart';
import 'package:smartspace_client/features/reports/models/report_detail_model.dart';
import 'package:smartspace_client/features/reports/models/report_model.dart';
import 'package:smartspace_client/features/reports/providers/current_user_provider.dart';
import 'package:smartspace_client/features/reports/providers/report_detail_provider.dart';
import 'package:smartspace_client/features/reports/repositories/report_repo_mock.dart';
import 'package:smartspace_client/features/reports/services/report_service.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/ui/mobile/reports/presentation/report_detail_screen.dart';
import 'package:smartspace_client/ui/mobile/reports/presentation/widgets/report_resolution_card.dart';

class _DynamicDetailRepo extends ReportRepoMock {
  ReportDetailModel currentDetail;
  int fetchCount = 0;

  _DynamicDetailRepo(this.currentDetail);

  @override
  Future<ApiResponse<ReportDetailModel>> getReportDetail(String reportId) async {
    fetchCount++;
    return ApiResponse(success: true, message: 'ok', data: currentDetail);
  }
}

ReportDetailModel _buildProcessedDetail({
  required bool? isReviewResolved,
  List<String> resolvedImageUrls = const [
    'https://cdn.example.com/resolved-1.jpg',
    'https://cdn.example.com/resolved-2.jpg',
  ],
  String? resolvedNote = 'Đã thay bóng đèn hành lang tầng 3',
  List<String> reviewImageUrls = const [],
  String? reviewNote,
}) {
  return ReportDetailModel(
    id: 'rep-done-1',
    title: 'Đèn hành lang hỏng',
    description: 'Bóng đèn bị cháy từ tối qua',
    latitude: 10.85,
    longitude: 106.77,
    status: ReportStatus.processed,
    createdAt: DateTime(2026, 12, 18, 9, 0),
    severity: EReportSeverity.medium,
    imageUrls: const [],
    isAnonymous: false,
    assignedStaffId: 'staff-1',
    assignedStaffName: 'Kỹ thuật A',
    resolvedNote: resolvedNote,
    resolvedImageUrls: resolvedImageUrls,
    resolvedAt: DateTime(2026, 12, 19, 10, 30),
    isReviewResolved: isReviewResolved,
    rating: isReviewResolved == true ? 5 : null,
    reviewNote: reviewNote,
    reviewImageUrls: reviewImageUrls,
    reviewedAt: isReviewResolved != null ? DateTime(2026, 12, 19, 11, 0) : null,
    userId: 'client-1',
  );
}

void main() {
  group('I-SMP-017 Staff resolution images on DONE reports', () {
    // Test Case ID: SMP-735
    // Description: ReportDetailModel.fromJson đọc resolved_image_urls dạng snake_case, camelCase và chuỗi CSV (I-SMP-017).
    test('ReportDetailModel.fromJson parses snake_case, camelCase, and trimmed CSV resolved_image_urls', () {
      final fromList = ReportDetailModel.fromJson({
        'id': 'r1',
        'title': 'T',
        'description': 'D',
        'status': 'processed',
        'severity': 'low',
        'is_anonymous': false,
        'resolved_image_urls': [' https://cdn.example.com/1.jpg ', '', null, 'https://cdn.example.com/2.jpg'],
        'resolved_note': 'Fixed',
        'created_at': '2026-12-19T08:00:00Z',
      });
      expect(fromList.resolvedImageUrls, [
        'https://cdn.example.com/1.jpg',
        'https://cdn.example.com/2.jpg',
      ]);

      final fromCamelCsv = ReportDetailModel.fromJson({
        'id': 'r2',
        'title': 'T',
        'description': 'D',
        'status': 'processed',
        'severity': 'low',
        'is_anonymous': false,
        'resolvedImageUrls': ' https://cdn.example.com/a.jpg , https://cdn.example.com/b.jpg ',
        'resolvedNote': 'Done',
        'isReviewResolved': true,
        'created_at': '2026-12-19T08:00:00Z',
      });
      expect(fromCamelCsv.resolvedImageUrls, [
        'https://cdn.example.com/a.jpg',
        'https://cdn.example.com/b.jpg',
      ]);
      expect(fromCamelCsv.resolvedNote, 'Done');
      expect(fromCamelCsv.isReviewResolved, isTrue);
    });

    // Test Case ID: SMP-736
    // Description: reportDetailProvider tự hủy để mở lại sau khi nhân viên hoàn tất lấy được ảnh kết quả mới (I-SMP-017).
    test('reportDetailProvider auto-disposes so reopening after Staff completes fetches fresh resolvedImageUrls', () async {
      final initialProcessing = _buildProcessedDetail(
        isReviewResolved: null,
        resolvedImageUrls: const [],
        resolvedNote: null,
      ).copyWith(status: ReportStatus.processing);

      final repo = _DynamicDetailRepo(initialProcessing);
      final container = ProviderContainer(
        overrides: [
          reportDetailServiceProvider.overrideWithValue(ReportService(reportRepo: repo)),
        ],
      );
      addTearDown(container.dispose);

      // 1. First visit while report is still processing
      final sub1 = container.listen(reportDetailProvider('rep-done-1'), (_, _) {});
      final first = await container.read(reportDetailProvider('rep-done-1').future);
      expect(first.status, ReportStatus.processing);
      expect(first.resolvedImageUrls, isEmpty);
      sub1.close();

      // Allow autoDispose to clear cached entry
      await Future<void>.delayed(Duration.zero);

      // 2. Staff completes report with resolution photos
      repo.currentDetail = _buildProcessedDetail(isReviewResolved: null);

      // 3. Resident re-opens report detail -> must fetch fresh DONE data with resolvedImageUrls
      final sub2 = container.listen(reportDetailProvider('rep-done-1'), (_, _) {});
      final second = await container.read(reportDetailProvider('rep-done-1').future);
      sub2.close();

      expect(repo.fetchCount, 2);
      expect(second.status, ReportStatus.processed);
      expect(second.resolvedImageUrls, hasLength(2));
    });

    Widget buildScreen({
      required ReportDetailModel detail,
      ThemeData? theme,
    }) {
      return ProviderScope(
        overrides: [
          reportDetailServiceProvider.overrideWithValue(
            ReportService(reportRepo: _DynamicDetailRepo(detail)),
          ),
          reportDistanceProvider(detail.id).overrideWith((ref) async => 42.0),
          currentUserProvider.overrideWith((ref) async => null),
        ],
        child: MaterialApp(
          theme: theme ?? AppTheme.lightTheme,
          locale: const Locale('vi'),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: ReportDetailScreen(reportId: detail.id),
        ),
      );
    }

    // Test Case ID: SMP-737
    // Description: Hiển thị ReportResolutionCard và mở FullscreenImageViewer ở từng trạng thái hoàn tất (I-SMP-017).
    for (final stateCase in <(String, bool?)>[
      ('DONE unreviewed (isReviewResolved == null)', null),
      ('DONE satisfied (isReviewResolved == true)', true),
      ('DONE unsatisfactory (isReviewResolved == false)', false),
    ]) {
      testWidgets('displays ReportResolutionCard and opens FullscreenImageViewer for ${stateCase.$1}', (tester) async {
        final detail = _buildProcessedDetail(
          isReviewResolved: stateCase.$2,
          reviewNote: stateCase.$2 == false ? 'Đèn vẫn nhấp nháy' : null,
          reviewImageUrls: stateCase.$2 == false
              ? const ['https://cdn.example.com/review-evidence.jpg']
              : const [],
        );

        await tester.pumpWidget(
          buildScreen(
            detail: detail,
            theme: stateCase.$2 == false ? AppTheme.darkTheme : AppTheme.lightTheme,
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));

        // If unreviewed review dialog auto-opened, close it first so we verify the detail screen card itself
        if (stateCase.$2 == null) {
          final closeIcon = find.byIcon(Icons.close);
          if (closeIcon.evaluate().isNotEmpty) {
            await tester.tap(closeIcon.first);
            await tester.pumpAndSettle();
          }
        }

        final cardFinder = find.byType(ReportResolutionCard);
        expect(cardFinder, findsOneWidget);

        // Scroll to card and verify images count text and fullscreen viewer on tap
        await tester.ensureVisible(cardFinder);
        await tester.pump();

        expect(find.textContaining('(2)'), findsWidgets);

        final firstThumb = find.descendant(
          of: cardFinder,
          matching: find.byType(GestureDetector),
        );
        expect(firstThumb, findsNWidgets(2));

        await tester.tap(firstThumb.first);
        await tester.pumpAndSettle();

        final viewer = tester.widget<FullscreenImageViewer>(find.byType(FullscreenImageViewer));
        expect(viewer.imageUrls, detail.resolvedImageUrls);
        expect(viewer.initialIndex, 0);
      });
    }
  });
}
