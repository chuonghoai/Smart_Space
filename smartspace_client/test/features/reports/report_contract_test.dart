import 'package:flutter_test/flutter_test.dart';
import 'package:smartspace_client/features/reports/models/report_detail_model.dart';
import 'package:smartspace_client/features/reports/models/report_model.dart';

void main() {
  group('I-SMP-013 Report API contract', () {
    // Test Case ID: SMP-710
    // Description: ReportModel.fromJson lấy ảnh đầu tiên từ danh sách image_urls khi thiếu image_url (I-SMP-013).
    test('ReportModel.fromJson falls back to image_urls list when image_url is absent', () {
      final model = ReportModel.fromJson({
        'id': 'rep-1',
        'title': 'Broken light',
        'description': 'Hallway B2',
        'image_urls': [
          'https://cdn.example.com/1.jpg',
          'https://cdn.example.com/2.jpg',
        ],
        'latitude': 10.85,
        'longitude': 106.77,
        'status': 'pending',
        'created_at': '2026-12-19T10:00:00Z',
      });

      expect(model.imageUrl, 'https://cdn.example.com/1.jpg');
    });

    // Test Case ID: SMP-711
    // Description: ReportModel.fromJson tách chuỗi image_urls ngăn cách bởi dấu phẩy (I-SMP-013).
    test('ReportModel.fromJson falls back to comma-separated image_urls string', () {
      final model = ReportModel.fromJson({
        'id': 'rep-2',
        'title': 'Water leak',
        'description': 'Floor 5',
        'image_urls': ' https://cdn.example.com/a.jpg , https://cdn.example.com/b.jpg ',
        'latitude': 10.85,
        'longitude': 106.77,
        'status': 'pending',
        'created_at': '2026-12-19T10:00:00Z',
      });

      expect(model.imageUrl, 'https://cdn.example.com/a.jpg');
    });

    // Test Case ID: SMP-712
    // Description: ReportDetailModel.fromJson lấy imageUrl từ image_urls và đọc số điện thoại nhân viên (I-SMP-013).
    test('ReportDetailModel.fromJson populates imageUrl from image_urls', () {
      final detail = ReportDetailModel.fromJson({
        'id': 'rep-3',
        'title': 'Elevator stuck',
        'description': 'Block A',
        'image_urls': ['https://cdn.example.com/first.jpg'],
        'latitude': 10.85,
        'longitude': 106.77,
        'status': 'processing',
        'severity': 'high',
        'is_anonymous': false,
        'assigned_staff_phone': '0901234567',
        'created_at': '2026-12-19T10:00:00Z',
      });

      expect(detail.imageUrl, 'https://cdn.example.com/first.jpg');
      expect(detail.assignedStaffPhone, '0901234567');
    });

    // Test Case ID: SMP-713
    // Description: ReportDetailModel.copyWith giữ nguyên và cập nhật được assignedStaffPhone (I-SMP-013).
    test('ReportDetailModel.copyWith preserves and updates assignedStaffPhone', () {
      final original = ReportDetailModel(
        id: 'rep-4',
        title: 'Gate broken',
        description: 'North gate',
        latitude: 10.85,
        longitude: 106.77,
        status: ReportStatus.processing,
        createdAt: DateTime(2026, 12, 19),
        severity: EReportSeverity.medium,
        imageUrls: const ['https://cdn.example.com/gate.jpg'],
        isAnonymous: false,
        assignedStaffPhone: '0909998888',
      );

      final preserved = original.copyWith(title: 'Gate fixed');
      expect(preserved.assignedStaffPhone, '0909998888');
      expect(preserved.title, 'Gate fixed');

      final updated = original.copyWith(assignedStaffPhone: '0911222333');
      expect(updated.assignedStaffPhone, '0911222333');
    });
  });
}
