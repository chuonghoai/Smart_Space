import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_shared/core/auth/user_storage_service.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:mobile_shared/features/sos/services/sos_ws_service.dart';
import 'package:smartspace_client/features/sos/services/sos_service.dart';

enum SosHistoryTab {
  active('open'),
  closed('resolved');

  final String apiStatus;
  const SosHistoryTab(this.apiStatus);
}

class SosHistoryTabState {
  final List<SosAlertModel> items;
  final int currentPage;
  final int totalPages;
  final int totalElements;
  final bool hasLoaded;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;
  final String? loadMoreError;

  const SosHistoryTabState({
    this.items = const [],
    this.currentPage = 0,
    this.totalPages = 0,
    this.totalElements = 0,
    this.hasLoaded = false,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
    this.loadMoreError,
  });

  bool get hasMore => currentPage < totalPages;

  SosHistoryTabState copyWith({
    List<SosAlertModel>? items,
    int? currentPage,
    int? totalPages,
    int? totalElements,
    bool? hasLoaded,
    bool? isLoading,
    bool? isLoadingMore,
    String? error,
    bool clearError = false,
    String? loadMoreError,
    bool clearLoadMoreError = false,
  }) {
    return SosHistoryTabState(
      items: items ?? this.items,
      currentPage: currentPage ?? this.currentPage,
      totalPages: totalPages ?? this.totalPages,
      totalElements: totalElements ?? this.totalElements,
      hasLoaded: hasLoaded ?? this.hasLoaded,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: clearError ? null : (error ?? this.error),
      loadMoreError: clearLoadMoreError ? null : (loadMoreError ?? this.loadMoreError),
    );
  }
}

/// Quản lý từng tab lịch sử SOS của Client (R7) với infinite scroll + cập nhật realtime qua WebSocket.
class SosHistoryNotifier extends StateNotifier<SosHistoryTabState> {
  static const int _pageSize = 20;

  final SosService _service;
  final SosHistoryTab tab;
  final Future<String?> Function() _loadCurrentUserId;
  late final StreamSubscription<SosRealtimeEvent> _events;
  String? _currentUserId;
  int _requestEpoch = 0;

  SosHistoryNotifier(
    this._service,
    this.tab,
    SosWsService ws, {
    Future<String?> Function()? loadCurrentUserId,
  })  : _loadCurrentUserId =
            loadCurrentUserId ?? (() async => (await userStorageService.getUser())?.id),
        super(const SosHistoryTabState(isLoading: true)) {
    _events = ws.events.listen(_onRealtime);
    _init();
  }

  Future<void> _init() async {
    final epoch = _requestEpoch;
    try {
      _currentUserId = await _loadCurrentUserId();
    } catch (_) {
      _currentUserId = null;
    }
    if (!mounted || epoch != _requestEpoch) return;
    await refresh();
  }

  Future<void> refresh() async {
    final epoch = ++_requestEpoch;
    state = state.copyWith(
      isLoading: true,
      isLoadingMore: false,
      clearError: true,
      clearLoadMoreError: true,
    );
    final res = await _service.getHistory(
      status: tab.apiStatus,
      page: 1,
      size: _pageSize,
    );
    if (!mounted || epoch != _requestEpoch) return;
    if (res.success && res.data != null) {
      final page = res.data!;
      state = SosHistoryTabState(
        items: page.items,
        currentPage: page.currentPage,
        totalPages: page.totalPages,
        totalElements: page.totalElements,
        hasLoaded: true,
        isLoading: false,
      );
    } else {
      state = state.copyWith(
        hasLoaded: true,
        isLoading: false,
        isLoadingMore: false,
        error: res.message,
      );
    }
  }

  Future<void> loadMore({bool force = false}) async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    if (!force && state.loadMoreError != null) return;
    final epoch = _requestEpoch;
    state = state.copyWith(isLoadingMore: true, clearLoadMoreError: true);
    final nextPage = state.currentPage + 1;
    final res = await _service.getHistory(
      status: tab.apiStatus,
      page: nextPage,
      size: _pageSize,
    );
    if (!mounted || epoch != _requestEpoch) return;
    if (res.success && res.data != null) {
      final page = res.data!;
      final existingIds = state.items.map((e) => e.id).toSet();
      final appended = page.items.where((e) => !existingIds.contains(e.id)).toList();
      state = state.copyWith(
        items: [...state.items, ...appended],
        currentPage: page.currentPage,
        totalPages: page.totalPages,
        totalElements: page.totalElements,
        isLoadingMore: false,
        clearLoadMoreError: true,
      );
    } else {
      state = state.copyWith(
        isLoadingMore: false,
        loadMoreError: res.message,
      );
    }
  }

  Future<void> retryLoadMore() => loadMore(force: true);

  void _onRealtime(SosRealtimeEvent event) {
    if (!state.hasLoaded) return;
    final updated = event.sos;
    final isOwn = _currentUserId != null && updated.user.id == _currentUserId;
    final idx = state.items.indexWhere((e) => e.id == updated.id);
    if (!isOwn && idx == -1) return;

    final belongsInTab = (tab == SosHistoryTab.active && updated.isOpen) ||
        (tab == SosHistoryTab.closed && !updated.isOpen);

    final nextItems = [...state.items];
    if (belongsInTab) {
      if (idx >= 0) {
        nextItems[idx] = nextItems[idx].mergeRealtime(updated);
      } else if (isOwn) {
        nextItems.insert(0, updated);
      }
    } else if (idx >= 0) {
      nextItems.removeAt(idx);
    }

    state = state.copyWith(
      items: nextItems,
      totalElements: belongsInTab && idx == -1 && isOwn
          ? state.totalElements + 1
          : (!belongsInTab && idx >= 0 ? (state.totalElements - 1).clamp(0, 1 << 30) : state.totalElements),
    );
  }

  @override
  void dispose() {
    _events.cancel();
    super.dispose();
  }
}

final sosHistoryProvider =
    StateNotifierProvider.autoDispose.family<SosHistoryNotifier, SosHistoryTabState, SosHistoryTab>(
  (ref, tab) => SosHistoryNotifier(sosService, tab, sosWsService),
);
