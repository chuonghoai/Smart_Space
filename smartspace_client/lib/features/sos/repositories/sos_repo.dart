import 'package:mobile_shared/core/api/api_response.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:smartspace_client/features/sos/models/sos_history_page.dart';

abstract class SosRepo {
  Future<ApiResponse<SosAlertModel>> start({
    required double latitude,
    required double longitude,
    double? accuracy,
  });

  /// data == null khi không có SOS đang mở.
  Future<ApiResponse<SosAlertModel>> getActive();

  Future<ApiResponse<SosAlertModel>> updateLocation(
    String id, {
    required double latitude,
    required double longitude,
    double? accuracy,
  });

  /// Client chủ động kết thúc SOS kèm lý do (R5).
  Future<ApiResponse<SosAlertModel>> markSafe(
    String id, {
    ESosClientCloseReason? reasonType,
    String? reasonNote,
  });

  /// Xem chi tiết SOS của chính mình hoặc của người mình bảo hộ (kèm track).
  Future<ApiResponse<SosAlertModel>> getById(String id);

  /// Lịch sử SOS của chính Client (R7): status = 'open' | 'resolved' | 'all', page 1-based.
  Future<ApiResponse<SosHistoryPage>> getHistory({
    required String status,
    int page = 1,
    int size = 20,
  });
}
