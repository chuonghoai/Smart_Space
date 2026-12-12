import 'package:mobile_shared/core/api/api_client.dart';
import 'package:mobile_shared/core/api/api_response.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:smartspace_client/features/sos/models/sos_history_page.dart';
import 'package:smartspace_client/features/sos/repositories/sos_repo.dart';

class SosRepoApi implements SosRepo {
  static SosAlertModel _decode(dynamic json) =>
      SosAlertModel.fromJson(json as Map<String, dynamic>);

  static SosHistoryPage _decodePage(dynamic json) =>
      SosHistoryPage.fromJson(json as Map<String, dynamic>);

  static Map<String, dynamic> _location(double latitude, double longitude, double? accuracy) => {
        'latitude': latitude,
        'longitude': longitude,
        'accuracy': ?accuracy,
      };

  @override
  Future<ApiResponse<SosAlertModel>> start({
    required double latitude,
    required double longitude,
    double? accuracy,
  }) {
    return apiClient.post<SosAlertModel>(
      '/sos',
      data: _location(latitude, longitude, accuracy),
      decoder: _decode,
    );
  }

  @override
  Future<ApiResponse<SosAlertModel>> getActive() {
    return apiClient.get<SosAlertModel>('/sos/active', decoder: _decode);
  }

  @override
  Future<ApiResponse<SosAlertModel>> updateLocation(
    String id, {
    required double latitude,
    required double longitude,
    double? accuracy,
  }) {
    return apiClient.patch<SosAlertModel>(
      '/sos/$id/location',
      data: _location(latitude, longitude, accuracy),
      decoder: _decode,
    );
  }

  @override
  Future<ApiResponse<SosAlertModel>> markSafe(
    String id, {
    ESosClientCloseReason? reasonType,
    String? reasonNote,
  }) {
    final trimmedNote = reasonNote?.trim();
    final Map<String, dynamic>? body = (reasonType != null || (trimmedNote != null && trimmedNote.isNotEmpty))
        ? {
            if (reasonType != null) 'reason_type': reasonType.apiValue,
            if (trimmedNote != null && trimmedNote.isNotEmpty) 'reason_note': trimmedNote,
          }
        : null;
    return apiClient.post<SosAlertModel>(
      '/sos/$id/safe',
      data: body,
      decoder: _decode,
    );
  }

  @override
  Future<ApiResponse<SosAlertModel>> getById(String id) {
    return apiClient.get<SosAlertModel>('/sos/$id', decoder: _decode);
  }

  @override
  Future<ApiResponse<SosHistoryPage>> getHistory({
    required String status,
    int page = 1,
    int size = 20,
  }) {
    return apiClient.get<SosHistoryPage>(
      '/sos/history',
      queryParameters: {
        'status': status,
        'page': page,
        'size': size,
      },
      decoder: _decodePage,
    );
  }
}
