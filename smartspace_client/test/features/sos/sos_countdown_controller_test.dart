import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shared/core/api/api_response.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:mobile_shared/features/sos/services/sos_ws_service.dart';
import 'package:smartspace_client/features/sos/providers/sos_provider.dart';
import 'package:smartspace_client/features/sos/repositories/sos_repo_mock.dart';
import 'package:smartspace_client/features/sos/services/sos_location_tracker.dart';
import 'package:smartspace_client/features/sos/services/sos_service.dart';
import 'package:smartspace_client/ui/mobile/sos/sos_countdown_controller.dart';

class _SilentSosWsService extends SosWsService {
  final _ctrl = StreamController<SosRealtimeEvent>.broadcast();

  @override
  Stream<SosRealtimeEvent> get events => _ctrl.stream;

  @override
  void dispose() {
    _ctrl.close();
    super.dispose();
  }
}

/// Ghi lại lần gọi start để kiểm tra tín hiệu SOS gửi kèm vị trí.
class _RecordingSosNotifier extends SosNotifier {
  final List<({double lat, double lng, double? accuracy})> starts = [];

  _RecordingSosNotifier() : super(SosService(repo: SosRepoMock()), SosLocationTracker(), _SilentSosWsService());

  @override
  Future<ApiResponse<SosAlertModel>> start({required double latitude, required double longitude, double? accuracy}) async {
    starts.add((lat: latitude, lng: longitude, accuracy: accuracy));
    return ApiResponse<SosAlertModel>(success: true, message: 'ok');
  }
}

const _geolocatorChannel = MethodChannel('flutter.baseflow.com/geolocator');

// Giả lập kênh định vị: dịch vụ bật, quyền whileInUse và trả về một vị trí cố định
void _mockGeolocator(WidgetTester tester) {
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(_geolocatorChannel, (call) async {
    switch (call.method) {
      case 'isLocationServiceEnabled':
        return true;
      case 'checkPermission':
        return 2;
      case 'getCurrentPosition':
        return <String, dynamic>{
          'latitude': 10.8506,
          'longitude': 106.772,
          'accuracy': 8.0,
          'timestamp': DateTime(2026, 12, 17).millisecondsSinceEpoch,
        };
    }
    return null;
  });
}

void main() {
  group('SOS countdown (US-18)', () {
    // Test Case ID: SMP-435
    // Description: Nhấn SOS bắt đầu đếm ngược từ 5 giây, mỗi giây giảm 1; hết 5 giây thì tín hiệu SOS được gửi kèm vị trí hiện tại và trạng thái chuyển sang sent.
    testWidgets('SMP-435: đếm ngược 5 giây rồi gửi SOS kèm vị trí', (tester) async {
      _mockGeolocator(tester);
      final notifier = _RecordingSosNotifier();
      final container = ProviderContainer(overrides: [sosProvider.overrideWith((_) => notifier)]);
      addTearDown(container.dispose);
      final sub = container.listen(sosCountdownControllerProvider, (_, _) {});
      addTearDown(sub.close);

      expect(sub.read().phase, SosCountdownPhase.counting);
      expect(sub.read().secondsLeft, 5);

      for (final expected in [4, 3, 2, 1]) {
        await tester.pump(const Duration(seconds: 1));
        expect(sub.read().secondsLeft, expected);
        expect(notifier.starts, isEmpty);
      }

      await tester.pump(const Duration(seconds: 1));
      await tester.pump();

      expect(notifier.starts, hasLength(1));
      expect(notifier.starts.single.lat, 10.8506);
      expect(notifier.starts.single.lng, 106.772);
      expect(notifier.starts.single.accuracy, 8.0);
      expect(sub.read().phase, SosCountdownPhase.sent);
    });

    // Test Case ID: SMP-436
    // Description: Hủy trong lúc đếm ngược (đóng màn hình làm controller bị dispose) thì bộ đếm dừng và không có tín hiệu SOS nào được gửi.
    testWidgets('SMP-436: hủy trong lúc đếm ngược thì không gửi SOS', (tester) async {
      _mockGeolocator(tester);
      final notifier = _RecordingSosNotifier();
      final container = ProviderContainer(overrides: [sosProvider.overrideWith((_) => notifier)]);
      addTearDown(container.dispose);
      final sub = container.listen(sosCountdownControllerProvider, (_, _) {});

      await tester.pump(const Duration(seconds: 2));
      expect(sub.read().secondsLeft, 3);

      sub.close();
      await tester.pump();
      await tester.pump(const Duration(seconds: 10));

      expect(notifier.starts, isEmpty);
    });
  });
}
