import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shared/core/api/api_response.dart';
import 'package:mobile_shared/util/distance_updater_provider.dart';
import 'package:smartspace_client/features/reports/models/report_model.dart';
import 'package:smartspace_client/features/reports/providers/report_providers.dart';
import 'package:smartspace_client/features/reports/repositories/report_repo_mock.dart';
import 'package:smartspace_client/features/reports/services/report_service.dart';

class _MixedDangerousRepo extends ReportRepoMock {
  List<ReportModel> stubbed;

  _MixedDangerousRepo(this.stubbed);

  @override
  Future<ApiResponse<List<ReportModel>>> getDangerousReports() async {
    return ApiResponse(success: true, message: 'ok', data: stubbed);
  }

  @override
  Future<ApiResponse<List<ReportModel>>> getRecentReports() async {
    return ApiResponse(success: true, message: 'ok', data: const []);
  }
}

ReportModel _makeReport(String id, ReportStatus status, EReportSeverity severity) {
  return ReportModel(
    id: id,
    title: 'Report $id',
    description: 'Desc',
    imageUrl: '',
    latitude: 10.85,
    longitude: 106.77,
    status: status,
    severity: severity,
    createdAt: DateTime(2026, 12, 19),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('I-SMP-018 Dangerous reports banner status filter', () {
    // Test Case ID: SMP-740
    // Description: fetchDangerousReports chỉ giữ phản ánh đang xử lý (I-SMP-018).
    test('ReportsNotifier.fetchDangerousReports keeps only processing reports', () async {
      final repo = _MixedDangerousRepo([
        _makeReport('1', ReportStatus.processing, EReportSeverity.critical),
        _makeReport('2', ReportStatus.processed, EReportSeverity.high),
        _makeReport('3', ReportStatus.pending, EReportSeverity.critical),
        _makeReport('4', ReportStatus.rejected, EReportSeverity.high),
        _makeReport('5', ReportStatus.processing, EReportSeverity.high),
      ]);

      final container = ProviderContainer(
        overrides: [
          distanceUpdaterProvider.overrideWith((ref) => const Stream.empty()),
          reportsProvider.overrideWith(
            (ref) => ReportsNotifier(ReportService(reportRepo: repo), ref),
          ),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(reportsProvider.notifier);
      await notifier.fetchDangerousReports(forceRefresh: true);

      final state = container.read(reportsProvider);
      expect(state.dangerousReports.map((r) => r.id).toList(), ['1', '5']);
      expect(
        state.dangerousReports.every((r) => r.status == ReportStatus.processing),
        isTrue,
      );
    });

    // Test Case ID: SMP-741
    // Description: Danh sách phản ánh nguy hiểm rỗng khi không còn phản ánh đang xử lý (I-SMP-018).
    test('dangerousReports becomes empty when no processing dangerous reports remain', () async {
      final repo = _MixedDangerousRepo([
        _makeReport('1', ReportStatus.processed, EReportSeverity.critical),
        _makeReport('2', ReportStatus.pending, EReportSeverity.high),
      ]);

      final container = ProviderContainer(
        overrides: [
          distanceUpdaterProvider.overrideWith((ref) => const Stream.empty()),
          reportsProvider.overrideWith(
            (ref) => ReportsNotifier(ReportService(reportRepo: repo), ref),
          ),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(reportsProvider.notifier);
      await notifier.fetchDangerousReports(forceRefresh: true);

      expect(container.read(reportsProvider).dangerousReports, isEmpty);
    });
  });
}
