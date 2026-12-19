import 'package:flutter_test/flutter_test.dart';
import 'package:smartspace_client/features/reports/models/report_dto.dart';
import 'package:smartspace_client/features/reports/models/report_model.dart';
import 'package:smartspace_client/features/reports/models/report_detail_model.dart';
import 'package:smartspace_client/features/reports/repositories/report_repo_mock.dart';
import 'package:smartspace_client/features/reports/services/report_service.dart';

void main() {
  group('ReportModel & ReportDetailModel userId test', () {
    // Test Case ID: SMP-035
    // Description: Kiểm tra ReportModel.fromJson parse đúng id, user_id và status từ JSON.
    test('ReportModel parses user_id from json correctly', () {
      final json = {
        'id': 'rep-1',
        'title': 'Ổ gà lớn',
        'description': 'Đường bị lún sụt',
        'image_url': 'https://example.com/img.jpg',
        'latitude': 10.7769,
        'longitude': 106.7009,
        'status': 'pending',
        'created_at': '2026-10-27T10:00:00Z',
        'user_id': 'user-123',
      };

      final model = ReportModel.fromJson(json);
      expect(model.id, 'rep-1');
      expect(model.userId, 'user-123');
      expect(model.status, ReportStatus.pending);
    });

    // Test Case ID: SMP-036
    // Description: Kiểm tra ReportDetailModel.fromJson parse đúng id, user_id và status từ JSON.
    test('ReportDetailModel parses user_id from json correctly', () {
      final json = {
        'id': 'rep-2',
        'title': 'Đèn đường hỏng',
        'description': 'Đèn không sáng',
        'image_urls': ['https://example.com/img1.jpg'],
        'latitude': 10.7769,
        'longitude': 106.7009,
        'status': 'processing',
        'severity': 'low',
        'created_at': '2026-10-27T10:00:00Z',
        'user_id': 'user-456',
        'is_anonymous': false,
      };

      final detail = ReportDetailModel.fromJson(json);
      expect(detail.id, 'rep-2');
      expect(detail.userId, 'user-456');
      expect(detail.status, ReportStatus.processing);
    });
  });

  group('Report Edit & Cancel Business Rules', () {
    ReportModel buildReport(ReportStatus status, {String? userId = 'user-1'}) =>
        ReportModel(
          id: 'rep-${status.name}',
          title: 'T1',
          description: 'D1',
          imageUrl: '',
          latitude: 10.77,
          longitude: 106.70,
          status: status,
          createdAt: DateTime(2026, 12, 18),
          userId: userId,
        );

    // Test Case ID: SMP-037
    // Description: Kiểm tra canBeEditedBy chỉ trả về true khi báo cáo thuộc chủ sở hữu và ở trạng thái pending.
    test('Only pending reports owned by current user are allowed to be edited', () {
      expect(buildReport(ReportStatus.pending).canBeEditedBy('user-1'), isTrue);
      expect(buildReport(ReportStatus.processing).canBeEditedBy('user-1'), isFalse);
      expect(buildReport(ReportStatus.processed).canBeEditedBy('user-1'), isFalse);
      expect(buildReport(ReportStatus.rejected).canBeEditedBy('user-1'), isFalse);
      expect(buildReport(ReportStatus.pending).canBeEditedBy('user-2'), isFalse);
      expect(buildReport(ReportStatus.pending).canBeEditedBy(null), isFalse);
      expect(buildReport(ReportStatus.pending, userId: null).canBeEditedBy('user-1'), isFalse);
    });

    // Test Case ID: SMP-038
    // Description: Kiểm tra canBeCancelledBy chỉ trả về true khi báo cáo thuộc chủ sở hữu và ở trạng thái pending.
    test('Only pending reports owned by current user are allowed to be cancelled', () {
      expect(buildReport(ReportStatus.pending).canBeCancelledBy('user-1'), isTrue);
      expect(buildReport(ReportStatus.processing).canBeCancelledBy('user-1'), isFalse);
      expect(buildReport(ReportStatus.processed).canBeCancelledBy('user-1'), isFalse);
      expect(buildReport(ReportStatus.rejected).canBeCancelledBy('user-1'), isFalse);
      expect(buildReport(ReportStatus.pending).canBeCancelledBy('user-2'), isFalse);
      expect(buildReport(ReportStatus.pending).canBeCancelledBy(null), isFalse);
      expect(buildReport(ReportStatus.pending, userId: null).canBeCancelledBy('user-1'), isFalse);
    });

    // Test Case ID: SMP-039
    // Description: Kiểm tra ReportService.updateReport và cancelReport với ReportRepoMock cập nhật tiêu đề và trạng thái rejected.
    test('ReportService updateReport and cancelReport with ReportRepoMock', () async {
      final mockRepo = ReportRepoMock();
      final service = ReportService(reportRepo: mockRepo);

      final updateDto = ReportDto(
        title: 'Updated Title',
        description: 'Updated Description',
        imageUrls: ['https://example.com/updated.jpg'],
        latitude: 10.8,
        longitude: 106.8,
        isAnonymous: false,
      );

      final updateRes = await service.updateReport('rep-1', updateDto);
      expect(updateRes.success, isTrue);
      expect(updateRes.data?.title, 'Updated Title');
      expect(updateRes.data?.status, ReportStatus.pending);

      final cancelRes = await service.cancelReport('rep-1');
      expect(cancelRes.success, isTrue);
      expect(cancelRes.data?.status, ReportStatus.rejected);
    });
  });
}
