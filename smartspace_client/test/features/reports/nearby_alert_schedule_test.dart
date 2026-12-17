import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shared/core/api/api_response.dart';
import 'package:smartspace_client/features/reports/models/nearby_reports_alert_model.dart';
import 'package:smartspace_client/features/reports/providers/nearby_reports_alert_provider.dart';
import 'package:smartspace_client/features/reports/repositories/report_repo.dart';
import 'package:smartspace_client/features/reports/services/report_service.dart';

class _CountingReportRepo implements ReportRepo {
  final List<({double lat, double lng, double radius})> calls = [];

  @override
  Future<ApiResponse<NearbyReportsAlertResponse>> getNearbyAlerts({
    required double lat,
    required double lng,
    double radius = 200.0,
    bool notify = true,
  }) async {
    calls.add((lat: lat, lng: lng, radius: radius));
    return ApiResponse(
      success: true,
      message: 'OK',
      data: NearbyReportsAlertResponse(count: 0, nearestDistance: 0, reports: const []),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

const _geolocatorChannel = MethodChannel('flutter.baseflow.com/geolocator');

// Giả lập thiết bị đã bật định vị, cấp quyền và đứng yên tại một tọa độ
void _mockGeolocator(WidgetTester tester) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_geolocatorChannel, (call) async {
    switch (call.method) {
      case 'isLocationServiceEnabled':
        return true;
      case 'checkPermission':
      case 'requestPermission':
        return 2;
      case 'getCurrentPosition':
      case 'getLastKnownPosition':
        return <String, dynamic>{'latitude': 10.85, 'longitude': 106.772, 'accuracy': 5.0};
    }
    return null;
  });
}

void main() {
  group('Nearby reports alert schedule (US-16)', () {
    // Test Case ID: SMP-437
    // Description: nearbyAlertTimerProvider không phát tín hiệu trước 15 phút và phát đúng một lần khi tròn mỗi chu kỳ 15 phút.
    testWidgets('SMP-437: bộ hẹn giờ cảnh báo phát tín hiệu đúng mỗi 15 phút', (tester) async {
      final container = ProviderContainer();
      final ticks = <DateTime>[];
      final sub = container.listen<AsyncValue<DateTime>>(nearbyAlertTimerProvider, (_, next) {
        if (next.hasValue) ticks.add(next.value!);
      });

      await tester.pump(const Duration(minutes: 14, seconds: 59));
      expect(ticks, isEmpty);

      await tester.pump(const Duration(seconds: 1));
      expect(ticks, hasLength(1));

      await tester.pump(const Duration(minutes: 15));
      expect(ticks, hasLength(2));

      // Huỷ provider trong thân test để Timer.periodic dừng trước bước kiểm tra timer của testWidgets
      sub.close();
      container.dispose();
    });

    // Test Case ID: SMP-438
    // Description: Khi đến chu kỳ 15 phút, NearbyReportsAlertNotifier tự kiểm tra sự cố quanh vị trí hiện tại với bán kính 200 m; chưa tới chu kỳ thì không gọi API.
    testWidgets('SMP-438: mỗi chu kỳ 15 phút tự kiểm tra sự cố trong bán kính 200 m', (tester) async {
      _mockGeolocator(tester);
      final repo = _CountingReportRepo();
      final provider = StateNotifierProvider<NearbyReportsAlertNotifier, NearbyAlertsState>(
        (ref) => NearbyReportsAlertNotifier(ReportService(reportRepo: repo), ref),
      );
      final container = ProviderContainer();
      final sub = container.listen(provider, (_, _) {});

      await tester.pump(const Duration(minutes: 10));
      expect(repo.calls, isEmpty);

      await tester.pump(const Duration(minutes: 5));
      await tester.pump();
      expect(repo.calls, hasLength(1));
      expect(repo.calls.single.radius, 200.0);
      expect(repo.calls.single.lat, 10.85);
      expect(repo.calls.single.lng, 106.772);
      expect(sub.read().lastCheckedTime, isNotNull);

      sub.close();
      container.dispose();
    });
  });
}
