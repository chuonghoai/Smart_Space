import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shared/core/theme/app_semantic_colors.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartspace_admin/features/sos/models/sos_statistics_model.dart';
import 'package:smartspace_admin/features/sos/services/admin_sos_alert_service.dart';

void main() {
  group('SosCountsModel', () {
    // Test Case ID: SMP-560
    // Description: Đọc đúng bộ đếm SOS mở, chưa xác minh và vi phạm lặp lại; kỳ vọng: Model có đủ 3 giá trị.
    test('parses combined open/unverified/repeat offender counts', () {
      final model = SosCountsModel.fromJson({
        'count': 3,
        'open_count': 3,
        'unverified_count': 5,
        'repeat_offender_count': 2,
      });
      expect(model.openCount, 3);
      expect(model.unverifiedCount, 5);
      expect(model.repeatOffenderCount, 2);
    });

    // Test Case ID: SMP-561
    // Description: Dùng khóa đếm cũ khi thiếu open_count; kỳ vọng: Đọc giá trị từ khóa cũ.
    test('falls back to legacy count key when open_count omitted', () {
      final model = SosCountsModel.fromJson({'count': 4});
      expect(model.openCount, 4);
      expect(model.unverifiedCount, 0);
      expect(model.repeatOffenderCount, 0);
    });
  });

  group('SosStatisticsQuery & SosStatisticsModel', () {
    // Test Case ID: SMP-562
    // Description: Tạo tham số truy vấn cho khung thời gian có sẵn và tùy chọn; kỳ vọng: Query string đúng định dạng.
    test('serializes preset and custom timeframe queries', () {
      const preset = SosStatisticsQuery(timeframe: SosStatisticsTimeframe.month6);
      expect(preset.toQueryParameters(), {'timeframe': '6M'});

      final custom = SosStatisticsQuery(
        timeframe: SosStatisticsTimeframe.custom,
        startDate: DateTime(2026, 1, 5),
        endDate: DateTime(2026, 2, 15),
      );
      expect(custom.toQueryParameters(), {
        'timeframe': 'CUSTOM',
        'startDate': '2026-01-05',
        'endDate': '2026-02-15',
      });
    });

    // Test Case ID: SMP-563
    // Description: Đọc đầy đủ dữ liệu thống kê SOS; kỳ vọng: Model có đủ các trường.
    test('parses complete SosStatisticsResponse payload', () {
      final model = SosStatisticsModel.fromJson({
        'timeframe': '1M',
        'total_count': 12,
        'real_sos_count': 7,
        'false_alarm_count': 4,
        'unverified_count': 1,
        'points': [
          {
            'id': 'sos-1',
            'latitude': 10.7769,
            'longitude': 106.7009,
            'verification_status': 'REAL_SOS',
            'status': 'RESOLVED',
          },
        ],
        'admin_workloads': [
          {
            'admin': {
              'id': 'adm-1',
              'full_name': 'Admin A',
              'avatar_url': 'https://example.com/a.png',
            },
            'handled_count': 8,
            'real_sos_count': 5,
            'false_alarm_count': 3,
          },
        ],
        'false_alarm_offenders': [
          {
            'user': {'id': 'u-1', 'full_name': 'User False'},
            'email': 'false@example.com',
            'user_status': 'active',
            'false_alarm_count': 3,
            'warning_count': 1,
            'false_alarms_after_warning': 1,
            'is_repeat_offender': true,
            'can_direct_lock': true,
          },
        ],
        'repeat_offenders_after_warning': [
          {
            'user': {'id': 'u-1', 'full_name': 'User False'},
            'email': 'false@example.com',
            'user_status': 'active',
            'false_alarm_count': 3,
            'warning_count': 1,
            'false_alarms_after_warning': 1,
            'is_repeat_offender': true,
            'can_direct_lock': true,
          },
        ],
        'frequent_real_sos_users': [
          {
            'user': {'id': 'u-2', 'full_name': 'User Real'},
            'email': 'real@example.com',
            'real_sos_count': 4,
            'total_sos_count': 4,
          },
        ],
      });

      expect(model.totalCount, 12);
      expect(model.realSosCount, 7);
      expect(model.falseAlarmCount, 4);
      expect(model.unverifiedCount, 1);
      expect(model.points.length, 1);
      expect(model.adminWorkloads.first.handledCount, 8);
      expect(model.repeatOffendersAfterWarning.first.canDirectLock, isTrue);
      expect(model.frequentRealSosUsers.first.realSosCount, 4);
    });
  });

  group('SosIncomingAlertPayload & AdminSosAlertService', () {
    // Test Case ID: SMP-564
    // Description: Đọc actionData FCM của SOS mới và bỏ qua sự kiện khác; kỳ vọng: Chỉ STARTED tạo cảnh báo.
    test('parses STARTED FCM Action Data and rejects non-STARTED events', () {
      final started = SosIncomingAlertPayload.tryParseActionData({
        'type': 'SOS_ALERT',
        'payload': jsonEncode({
          'sosId': 'sos-99',
          'event': 'STARTED',
          'userId': 'u-9',
          'userName': 'Nguyen Van A',
          'latitude': 10.8231,
          'longitude': 106.6297,
          'message': 'Help!',
        }),
      });
      expect(started, isNotNull);
      expect(started!.sosId, 'sos-99');
      expect(started.userName, 'Nguyen Van A');
      expect(started.latitude, closeTo(10.8231, 0.0001));

      final resolved = SosIncomingAlertPayload.tryParseActionData({
        'type': 'SOS_ALERT',
        'payload': jsonEncode({'sosId': 'sos-99', 'event': 'RESOLVED'}),
      });
      expect(resolved, isNull);
    });

    // Test Case ID: SMP-565
    // Description: Không hiện cảnh báo trùng cho cùng một SOS; kỳ vọng: Chỉ hiện cảnh báo một lần.
    test('deduplicates repeated alert surface claims for same sosId', () {
      final service = AdminSosAlertService();
      expect(service.claimAlertSurface('sos-dedup-1'), isTrue);
      expect(service.claimAlertSurface('sos-dedup-1'), isFalse);
      expect(service.claimAlertSurface('sos-dedup-2'), isTrue);
      expect(kAdminSosChannelId, 'smartspace_admin_sos_urgent');
    });
  });

  group('SosOffenderDetailModel', () {
    // Test Case ID: SMP-566
    // Description: Đọc số báo động giả, cảnh cáo và danh sách báo động giả; kỳ vọng: Model đọc đúng các khóa.
    test('parses backend total_false_alarms key, warnings, and false alarm alerts', () {
      final detail = SosOffenderDetailModel.fromJson({
        'user': {
          'id': 'u-offender-1',
          'full_name': 'Repeat Offender',
          'avatar_url': 'https://example.com/u.png',
          'phone': '0909123456',
        },
        'email': 'offender@example.com',
        'user_status': 'active',
        'total_false_alarms': 4,
        'warning_count': 1,
        'last_warned_at': '2026-12-10T10:00:00Z',
        'false_alarms_after_warning': 2,
        'is_repeat_offender': true,
        'can_direct_lock': true,
        'warnings': [
          {
            'id': 'w-1',
            'sent_by': {'id': 'adm-1', 'full_name': 'Admin One'},
            'note': 'Please stop false SOS',
            'false_alarm_count_at_warning': 2,
            'sent_at': '2026-12-10T10:00:00Z',
          },
        ],
        'false_alarm_alerts': [
          {
            'id': 'sos-f1',
            'status': 'RESOLVED',
            'resolution': 'FALSE_ALARM',
            'verification_status': 'FALSE_ALARM',
            'user': {'id': 'u-offender-1', 'full_name': 'Repeat Offender'},
            'latitude': 10.77,
            'longitude': 106.7,
          },
        ],
      });

      expect(detail.falseAlarmCount, 4);
      expect(detail.warningCount, 1);
      expect(detail.falseAlarmsAfterWarning, 2);
      expect(detail.isRepeatOffender, isTrue);
      expect(detail.canDirectLock, isTrue);
      expect(detail.isLocked, isFalse);
      expect(detail.warnings.length, 1);
      expect(detail.warnings.first.sentBy.fullName, 'Admin One');
      expect(detail.falseAlarmAlerts.length, 1);
    });
  });

  group('SosAlertModel verification fields', () {
    // Test Case ID: SMP-567
    // Description: Nhận diện SOS client tự đóng chưa xác minh và giữ dữ liệu khi gộp realtime; kỳ vọng: Đánh dấu chưa xác minh; không mất trường khi gộp.
    test('identifies unverified client-closed SOS and preserves fields in mergeRealtime', () {
      final closed = SosAlertModel.fromJson({
        'id': 'sos-v1',
        'status': 'RESOLVED',
        'resolution': 'SAFE_BY_USER',
        'verification_status': 'UNVERIFIED',
        'client_close_reason': 'NOW_SAFE',
        'client_close_note': 'Safe now',
        'user': {'id': 'u-1', 'full_name': 'Citizen'},
        'latitude': 10.7,
        'longitude': 106.6,
      });

      expect(closed.isOpen, isFalse);
      expect(closed.isVerified, isFalse);
      expect(closed.needsAdminVerification, isTrue);
      expect(closed.clientCloseReason, ESosClientCloseReason.nowSafe);

      final verified = SosAlertModel.fromJson({
        'id': 'sos-v1',
        'status': 'RESOLVED',
        'resolution': 'SAFE_BY_USER',
        'verification_status': 'FALSE_ALARM',
        'verified_by': {'id': 'adm-1', 'full_name': 'Admin'},
        'verification_note': 'Accidental press',
        'user': {'id': 'u-1', 'full_name': 'Citizen'},
        'latitude': 10.7,
        'longitude': 106.6,
      });

      final merged = closed.mergeRealtime(verified);
      expect(merged.isFalseAlarmVerified, isTrue);
      expect(merged.needsAdminVerification, isFalse);
      expect(merged.clientCloseReason, ESosClientCloseReason.nowSafe);
      expect(merged.verifiedBy?.fullName, 'Admin');
    });
  });

  group('AppSemanticColors onWarning', () {
    // Test Case ID: SMP-568
    // Description: Màu chữ trên nền cảnh báo đủ tương phản ở cả hai chế độ sáng/tối; kỳ vọng: Màu chữ onWarning tối ở cả hai chế độ.
    test('provides dark onWarning foreground in both light and dark modes', () {
      expect(AppSemanticColors.light.onWarning, const Color(0xFF17201E));
      expect(AppSemanticColors.dark.onWarning, const Color(0xFF17201E));

      const compat = AppSemanticColors(
        success: Color(0xFF2E7D32),
        warning: Color(0xFFF9A825),
        info: Color(0xFF1565C0),
      );
      expect(compat.onWarning, const Color(0xFF17201E));

      final copied = compat.copyWith(onWarning: const Color(0xFF000000));
      expect(copied.onWarning, const Color(0xFF000000));

      final lerped = compat.lerp(copied, 0.5);
      expect(lerped.onWarning, Color.lerp(compat.onWarning, copied.onWarning, 0.5));
    });
  });

  group('AdminSosAlertService cold-start & logout cleanup', () {
    // Test Case ID: SMP-569
    // Description: Đọc cảnh báo SOS chờ từ bộ nhớ, kiểm tra hạn và xóa sau khi dùng; kỳ vọng: Chỉ cảnh báo còn hạn được dùng; sau đó bị xóa.
    test('consumePendingAlert reads fresh prefs, enforces TTL, and clears', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({
        'admin_pending_sos_alert_v1': jsonEncode({
          'type': 'SOS_ALERT',
          'payload': jsonEncode({
            'sosId': 'sos-pending-1',
            'event': 'STARTED',
            'userId': 'u-1',
            'userName': 'Citizen',
            'latitude': 10.75,
            'longitude': 106.65,
          }),
        }),
        'admin_pending_sos_alert_ts_v1': DateTime.now().millisecondsSinceEpoch,
      });

      final service = AdminSosAlertService();
      final pending = await service.consumePendingAlert();
      expect(pending, isNotNull);
      expect(pending!.sosId, 'sos-pending-1');

      // Consumed once -> cleared on second read
      final secondRead = await service.consumePendingAlert();
      expect(secondRead, isNull);
    });

    // Test Case ID: SMP-570
    // Description: Đăng xuất xóa cảnh báo đang hiện, bộ nhớ đệm và cảnh báo chờ; kỳ vọng: Mọi dữ liệu cảnh báo bị xóa.
    test('resetOnLogout clears active alert, surfaced cache, and pending prefs', () async {
      TestWidgetsFlutterBinding.ensureInitialized();
      SharedPreferences.setMockInitialValues({
        'admin_pending_sos_alert_v1': jsonEncode({
          'type': 'SOS_ALERT',
          'payload': jsonEncode({
            'sosId': 'sos-logout-1',
            'event': 'STARTED',
            'userId': 'u-1',
            'userName': 'Citizen',
            'latitude': 10.75,
            'longitude': 106.65,
          }),
        }),
        'admin_pending_sos_alert_ts_v1': DateTime.now().millisecondsSinceEpoch,
      });

      final service = AdminSosAlertService();
      expect(service.claimAlertSurface('sos-logout-1'), isTrue);
      expect(service.activeAlertSosId, 'sos-logout-1');
      expect(service.claimAlertSurface('sos-logout-1'), isFalse);

      await service.resetOnLogout();
      expect(service.activeAlertSosId, isNull);
      // Cleared pending prefs
      expect(await service.consumePendingAlert(), isNull);
      // Cleared surfaced IDs so a re-login can surface again
      expect(service.claimAlertSurface('sos-logout-1'), isTrue);
    });
  });
}
