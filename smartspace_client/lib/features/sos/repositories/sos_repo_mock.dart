import 'package:mobile_shared/core/api/api_response.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:smartspace_client/features/sos/models/sos_history_page.dart';
import 'package:smartspace_client/features/sos/repositories/sos_repo.dart';

/// SOS giả lập trong bộ nhớ (đồng bộ interface với SosRepoApi).
class SosRepoMock implements SosRepo {
  static const _delay = Duration(milliseconds: 300);
  SosAlertModel? _current;
  final List<SosAlertModel> _history = [];

  ApiResponse<SosAlertModel> _ok(SosAlertModel? data) =>
      ApiResponse(success: true, message: 'Success', data: data);

  SosAlertModel _copy(
    SosAlertModel s, {
    ESosStatus? status,
    double? lat,
    double? lng,
    double? acc,
    ESosClientCloseReason? clientCloseReason,
    String? clientCloseNote,
    List<SosLocationPointModel>? track,
  }) {
    return SosAlertModel(
      id: s.id,
      status: status ?? s.status,
      resolution: status == ESosStatus.resolved ? ESosResolution.safeByUser : s.resolution,
      user: s.user,
      latitude: lat ?? s.latitude,
      longitude: lng ?? s.longitude,
      accuracy: acc ?? s.accuracy,
      lastLocationAt: DateTime.now(),
      notifiedContacts: s.notifiedContacts,
      acknowledgedBy: s.acknowledgedBy,
      acknowledgedAt: s.acknowledgedAt,
      resolvedBy: status == ESosStatus.resolved ? s.user : s.resolvedBy,
      resolvedAt: status == ESosStatus.resolved ? DateTime.now() : s.resolvedAt,
      resolutionNote: s.resolutionNote,
      clientCloseReason: clientCloseReason ?? s.clientCloseReason,
      clientCloseNote: clientCloseNote ?? s.clientCloseNote,
      verificationStatus: s.verificationStatus,
      verifiedBy: s.verifiedBy,
      verifiedAt: s.verifiedAt,
      verificationNote: s.verificationNote,
      createdAt: s.createdAt,
      track: track ?? s.track,
    );
  }

  @override
  Future<ApiResponse<SosAlertModel>> start({
    required double latitude,
    required double longitude,
    double? accuracy,
  }) async {
    await Future.delayed(_delay);
    final now = DateTime.now();
    _current ??= SosAlertModel(
      id: 'sos-mock-${now.millisecondsSinceEpoch}',
      status: ESosStatus.active,
      user: const SosUserModel(id: 'me', fullName: 'Me', phone: '0912345678'),
      latitude: latitude,
      longitude: longitude,
      accuracy: accuracy,
      lastLocationAt: now,
      notifiedContacts: 2,
      createdAt: now,
      track: [SosLocationPointModel(latitude: latitude, longitude: longitude, accuracy: accuracy, recordedAt: now)],
    );
    return _ok(_current);
  }

  @override
  Future<ApiResponse<SosAlertModel>> getActive() async {
    await Future.delayed(_delay);
    final current = _current;
    return _ok(current != null && current.isOpen ? current : null);
  }

  @override
  Future<ApiResponse<SosAlertModel>> updateLocation(
    String id, {
    required double latitude,
    required double longitude,
    double? accuracy,
  }) async {
    await Future.delayed(_delay);
    final current = _current;
    if (current == null || current.id != id) {
      return ApiResponse(success: false, message: 'SOS not found');
    }
    final now = DateTime.now();
    final updatedTrack = <SosLocationPointModel>[
      SosLocationPointModel(
        latitude: latitude,
        longitude: longitude,
        accuracy: accuracy,
        recordedAt: now,
      ),
      ...current.track,
    ];
    _current = _copy(
      current,
      lat: latitude,
      lng: longitude,
      acc: accuracy,
      track: updatedTrack,
    );
    return _ok(_current);
  }

  @override
  Future<ApiResponse<SosAlertModel>> markSafe(
    String id, {
    ESosClientCloseReason? reasonType,
    String? reasonNote,
  }) async {
    await Future.delayed(_delay);
    final current = _current;
    if (current == null || current.id != id) {
      return ApiResponse(success: false, message: 'SOS not found');
    }
    final trimmed = reasonNote?.trim();
    final normalizedNote = (trimmed != null && trimmed.isNotEmpty) ? trimmed : null;
    final closed = _copy(
      current,
      status: ESosStatus.resolved,
      clientCloseReason: reasonType ?? ESosClientCloseReason.nowSafe,
      clientCloseNote: normalizedNote,
    );
    _current = null;
    _history.insert(0, closed);
    return _ok(closed);
  }

  @override
  Future<ApiResponse<SosAlertModel>> getById(String id) async {
    await Future.delayed(_delay);
    if (_current?.id == id) return _ok(_current);
    for (final item in _history) {
      if (item.id == id) return _ok(item);
    }
    return ApiResponse(success: false, message: 'SOS not found');
  }

  @override
  Future<ApiResponse<SosHistoryPage>> getHistory({
    required String status,
    int page = 1,
    int size = 20,
  }) async {
    await Future.delayed(_delay);
    final all = <SosAlertModel>[
      ?_current,
      ..._history,
    ];
    final filtered = switch (status) {
      'open' => all.where((e) => e.isOpen).toList(),
      'resolved' => all.where((e) => !e.isOpen).toList(),
      _ => all,
    };
    final safePage = page < 1 ? 1 : page;
    final safeSize = size < 1 ? 1 : size;
    final totalElements = filtered.length;
    final totalPages = totalElements == 0 ? 0 : (totalElements / safeSize).ceil();
    final start = (safePage - 1) * safeSize;
    final items = start >= totalElements
        ? const <SosAlertModel>[]
        : filtered.sublist(start, (start + safeSize).clamp(0, totalElements));
    return ApiResponse(
      success: true,
      message: 'Success',
      data: SosHistoryPage(
        items: items,
        currentPage: safePage,
        totalPages: totalPages,
        totalElements: totalElements,
      ),
    );
  }
}
