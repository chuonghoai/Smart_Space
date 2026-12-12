import 'package:mobile_shared/core/api/api_client.dart';
import 'package:mobile_shared/core/api/api_response.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';

import '../models/sos_alert_page.dart';
import '../models/sos_statistics_model.dart';

class SosAdminRepository {
  static SosAlertModel _decode(dynamic json) =>
      SosAlertModel.fromJson(json as Map<String, dynamic>);

  /// [status]: 'open' | 'resolved' | 'unverified' | 'all'
  Future<ApiResponse<SosAlertPage>> list({
    required String status,
    int page = 1,
    int size = 50,
  }) {
    return apiClient.get(
      '/admin/sos',
      queryParameters: {'status': status, 'page': page, 'size': size},
      decoder: (json) => SosAlertPage.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<SosCountsModel>> counts() {
    return apiClient.get(
      '/admin/sos/open-count',
      decoder: (json) => SosCountsModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<int>> openCount() async {
    final res = await counts();
    return ApiResponse<int>(
      success: res.success,
      message: res.message,
      data: res.data?.openCount ?? 0,
    );
  }

  Future<ApiResponse<SosAlertModel>> detail(String id) {
    return apiClient.get('/admin/sos/$id', decoder: _decode);
  }

  Future<ApiResponse<SosAlertModel>> acknowledge(String id) {
    return apiClient.post('/admin/sos/$id/acknowledge', decoder: _decode);
  }

  Future<ApiResponse<SosAlertModel>> resolve(
    String id, {
    required bool falseAlarm,
    String? note,
  }) {
    return apiClient.post(
      '/admin/sos/$id/resolve',
      data: {
        'false_alarm': falseAlarm,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
      decoder: _decode,
    );
  }

  /// Bổ sung xác minh cho SOS đã kết thúc (ví dụ Client tự đóng) nhưng chưa có dữ liệu xác minh.
  Future<ApiResponse<SosAlertModel>> verify(
    String id, {
    required bool falseAlarm,
    String? note,
  }) {
    return apiClient.post(
      '/admin/sos/$id/verify',
      data: {
        'false_alarm': falseAlarm,
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
      decoder: _decode,
    );
  }

  Future<ApiResponse<SosStatisticsModel>> statistics(SosStatisticsQuery query) {
    return apiClient.get(
      '/admin/sos/statistics',
      queryParameters: query.toQueryParameters(),
      decoder: (json) =>
          SosStatisticsModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<SosOffenderDetailModel>> offenderDetail(String userId) {
    return apiClient.get(
      '/admin/sos/offenders/$userId',
      decoder: (json) =>
          SosOffenderDetailModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<SosWarningItem>> warnOffender(
    String userId, {
    String? note,
  }) {
    return apiClient.post(
      '/admin/sos/offenders/$userId/warn',
      data: {
        if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
      },
      decoder: (json) => SosWarningItem.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<ApiResponse<dynamic>> directLockOffender(
    String userId, {
    required String reason,
  }) {
    return apiClient.post(
      '/admin/sos/offenders/$userId/direct-lock',
      data: {'reason': reason.trim()},
    );
  }
}

final sosAdminRepository = SosAdminRepository();
