import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:mobile_shared/features/sos/services/sos_ws_service.dart';
import 'package:smartspace_client/features/sos/services/sos_service.dart';

class SosDetailState {
  final SosAlertModel? sos;
  final bool isLoading;
  final String? error;

  const SosDetailState({
    this.sos,
    this.isLoading = false,
    this.error,
  });
}

/// Chi tiết một tín hiệu SOS của Client (R8), tự động đồng bộ realtime khi SOS đang mở hoặc vừa được xác minh.
class SosDetailNotifier extends StateNotifier<SosDetailState> {
  final SosService _service;
  final String sosId;
  late final StreamSubscription<SosRealtimeEvent> _events;

  SosDetailNotifier(this._service, this.sosId, SosWsService ws)
      : super(const SosDetailState(isLoading: true)) {
    _events = ws.events.listen((event) {
      if (event.sos.id != sosId) return;
      final current = state.sos;
      state = SosDetailState(
        sos: current != null ? current.mergeRealtime(event.sos) : event.sos,
      );
    });
    load();
  }

  Future<void> load({bool silent = false}) async {
    if (!silent) {
      state = SosDetailState(sos: state.sos, isLoading: true);
    }
    final res = await _service.getById(sosId);
    if (!mounted) return;
    if (res.success && res.data != null) {
      state = SosDetailState(sos: res.data);
    } else if (!silent || state.sos == null) {
      state = SosDetailState(sos: state.sos, error: res.message);
    }
  }

  @override
  void dispose() {
    _events.cancel();
    super.dispose();
  }
}

final sosDetailProvider =
    StateNotifierProvider.autoDispose.family<SosDetailNotifier, SosDetailState, String>(
  (ref, sosId) => SosDetailNotifier(sosService, sosId, sosWsService),
);
