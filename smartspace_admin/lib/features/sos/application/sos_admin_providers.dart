import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_shared/core/auth/user_storage_service.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:mobile_shared/features/sos/services/sos_ws_service.dart';
import 'package:smartspace_admin/features/users/application/user_providers.dart';

import '../data/sos_admin_repository.dart';
import '../models/sos_statistics_model.dart';

/// Trùng giới hạn ghi chú ở backend (ResolveSosRequest.note).
const int kSosMaxNoteLength = 500;
const int kSosMaxWarningNoteLength = 1000;
const int kSosMinDirectLockReasonLength = 10;
const int kSosMaxDirectLockReasonLength = 2000;

enum SosFilter {
  open('open'),
  resolved('resolved'),
  unverified('unverified');

  final String apiValue;
  const SosFilter(this.apiValue);
}

class SosListState {
  final List<SosAlertModel> items;
  final int currentPage;
  final int totalPages;
  final int totalElements;
  final bool isLoading;
  final bool isLoadingMore;
  final String? error;

  const SosListState({
    this.items = const [],
    this.currentPage = 0,
    this.totalPages = 0,
    this.totalElements = 0,
    this.isLoading = false,
    this.isLoadingMore = false,
    this.error,
  });

  bool get hasMore => currentPage < totalPages;

  SosListState copyWith({
    List<SosAlertModel>? items,
    int? currentPage,
    int? totalPages,
    int? totalElements,
    bool? isLoading,
    bool? isLoadingMore,
    String? error,
    bool clearError = false,
  }) {
    return SosListState(
      items: items ?? this.items,
      currentPage: currentPage ?? this.currentPage,
      totalPages: totalPages ?? this.totalPages,
      totalElements: totalElements ?? this.totalElements,
      isLoading: isLoading ?? this.isLoading,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class SosListNotifier extends StateNotifier<SosListState> {
  final SosFilter filter;

  SosListNotifier(this.filter) : super(const SosListState(isLoading: true)) {
    refresh();
  }

  Future<void> refresh() async {
    state = state.copyWith(isLoading: state.items.isEmpty, clearError: true);
    final res = await sosAdminRepository.list(status: filter.apiValue, page: 1);
    if (!mounted) return;
    if (res.success && res.data != null) {
      final page = res.data!;
      state = SosListState(
        items: page.items,
        currentPage: page.currentPage,
        totalPages: page.totalPages,
        totalElements: page.totalElements,
      );
    } else {
      state = state.copyWith(isLoading: false, error: res.message);
    }
  }

  Future<void> loadMore() async {
    if (state.isLoading || state.isLoadingMore || !state.hasMore) return;
    state = state.copyWith(isLoadingMore: true);
    final nextPage = state.currentPage + 1;
    final res =
        await sosAdminRepository.list(status: filter.apiValue, page: nextPage);
    if (!mounted) return;
    if (res.success && res.data != null) {
      final page = res.data!;
      final seen = state.items.map((e) => e.id).toSet();
      final merged = [
        ...state.items,
        ...page.items.where((e) => !seen.contains(e.id)),
      ];
      state = state.copyWith(
        items: merged,
        currentPage: page.currentPage,
        totalPages: page.totalPages,
        totalElements: page.totalElements,
        isLoadingMore: false,
      );
    } else {
      state = state.copyWith(isLoadingMore: false);
    }
  }

  /// Gộp cập nhật vị trí realtime vào item hiện có mà không gọi lại API danh sách.
  void applyRealtimeUpdate(SosAlertModel updated) {
    final idx = state.items.indexWhere((e) => e.id == updated.id);
    if (idx == -1) return;
    final next = [...state.items];
    next[idx] = next[idx].mergeRealtime(updated);
    state = state.copyWith(items: next);
  }

  /// Đồng bộ ngay một SOS vừa được thao tác (tiếp nhận / kết thúc / xác minh)
  /// vào danh sách hiện tại để giao diện cập nhật tức thì mà không chờ refetch.
  void applyItemUpdated(SosAlertModel updated) {
    final idx = state.items.indexWhere((e) => e.id == updated.id);
    if (filter == SosFilter.unverified && updated.isVerified) {
      if (idx == -1) return;
      final next = [...state.items]..removeAt(idx);
      state = state.copyWith(
        items: next,
        totalElements: math.max(0, state.totalElements - 1),
      );
      return;
    }
    if (filter == SosFilter.open && !updated.isOpen) {
      if (idx == -1) return;
      final next = [...state.items]..removeAt(idx);
      state = state.copyWith(
        items: next,
        totalElements: math.max(0, state.totalElements - 1),
      );
      return;
    }
    if (idx != -1) {
      final next = [...state.items];
      next[idx] = next[idx].mergeRealtime(updated);
      state = state.copyWith(items: next);
      return;
    }
    if (filter == SosFilter.resolved &&
        !updated.isOpen &&
        state.currentPage <= 1) {
      state = state.copyWith(
        items: [updated, ...state.items],
        totalElements: state.totalElements + 1,
      );
    }
  }
}

/// ID của Admin đang đăng nhập — dùng cho R15 (khóa độc quyền tiếp nhận & xử lý).
final currentAdminIdProvider = FutureProvider.autoDispose<String?>((ref) async {
  final user = await userStorageService.getUser();
  return user?.id;
});

// Kiểu khai báo tường minh: các provider dưới đây và sosRealtimeSyncProvider tham chiếu lẫn nhau
final AutoDisposeStateNotifierProviderFamily<SosListNotifier, SosListState,
        SosFilter> sosListProvider =
    StateNotifierProvider.autoDispose
        .family<SosListNotifier, SosListState, SosFilter>((ref, filter) {
  ref.watch(sosRealtimeSyncProvider);
  return SosListNotifier(filter);
});

class SosDetailNotifier
    extends AutoDisposeFamilyAsyncNotifier<SosAlertModel, String> {
  @override
  Future<SosAlertModel> build(String arg) async {
    ref.watch(sosRealtimeSyncProvider);
    final res = await sosAdminRepository.detail(arg);
    if (res.success && res.data != null) return res.data!;
    throw Exception(res.message);
  }

  /// Gộp cập nhật vị trí realtime trực tiếp vào state chi tiết hiện tại.
  void applyRealtimeUpdate(SosAlertModel updated) {
    final current = state.valueOrNull;
    if (current == null || current.id != updated.id) return;
    state = AsyncData(current.mergeRealtime(updated));
  }
}

final AutoDisposeAsyncNotifierProviderFamily<SosDetailNotifier, SosAlertModel,
        String> sosDetailProvider =
    AsyncNotifierProvider.autoDispose
        .family<SosDetailNotifier, SosAlertModel, String>(SosDetailNotifier.new);

/// Bộ đếm tổng hợp cho Sidebar & Home Banners (open, unverified, repeat offenders).
final AutoDisposeFutureProvider<SosCountsModel> sosCountsProvider =
    FutureProvider.autoDispose<SosCountsModel>((ref) async {
  ref.watch(sosRealtimeSyncProvider);
  final res = await sosAdminRepository.counts();
  return res.success && res.data != null ? res.data! : const SosCountsModel();
});

final AutoDisposeFutureProvider<int> sosOpenCountProvider =
    FutureProvider.autoDispose<int>((ref) async {
  final counts = await ref.watch(sosCountsProvider.future);
  return counts.openCount;
});

final AutoDisposeFutureProvider<int> sosUnverifiedCountProvider =
    FutureProvider.autoDispose<int>((ref) async {
  final counts = await ref.watch(sosCountsProvider.future);
  return counts.unverifiedCount;
});

final AutoDisposeFutureProvider<int> sosRepeatOffenderCountProvider =
    FutureProvider.autoDispose<int>((ref) async {
  final counts = await ref.watch(sosCountsProvider.future);
  return counts.repeatOffenderCount;
});

final AutoDisposeFutureProviderFamily<SosStatisticsModel, SosStatisticsQuery>
    sosStatisticsProvider = FutureProvider.autoDispose
        .family<SosStatisticsModel, SosStatisticsQuery>((ref, query) async {
  final res = await sosAdminRepository.statistics(query);
  if (res.success && res.data != null) return res.data!;
  throw Exception(res.message);
});

final AutoDisposeFutureProviderFamily<SosOffenderDetailModel, String>
    sosOffenderDetailProvider = FutureProvider.autoDispose
        .family<SosOffenderDetailModel, String>((ref, userId) async {
  final res = await sosAdminRepository.offenderDetail(userId);
  if (res.success && res.data != null) return res.data!;
  throw Exception(res.message);
});

/// Nghe /user/queue/sos:
/// - `LOCATION`: gộp trực tiếp tại chỗ bằng [SosAlertModel.mergeRealtime], không gọi lại API list/counts.
/// - Sự kiện vòng đời (`STARTED`, `ACKNOWLEDGED`, `RESOLVED`, `VERIFIED`): làm mới danh sách, số đếm và chi tiết.
final AutoDisposeProvider<void> sosRealtimeSyncProvider =
    Provider.autoDispose<void>((ref) {
  final sub = sosWsService.events.listen((event) {
    final kind = event.event.trim().toUpperCase();
    if (kind == 'LOCATION') {
      if (ref.exists(sosListProvider(SosFilter.open))) {
        ref
            .read(sosListProvider(SosFilter.open).notifier)
            .applyRealtimeUpdate(event.sos);
      }
      if (ref.exists(sosDetailProvider(event.sos.id))) {
        ref
            .read(sosDetailProvider(event.sos.id).notifier)
            .applyRealtimeUpdate(event.sos);
      }
      return;
    }

    if (kind == 'STARTED' ||
        kind == 'ACKNOWLEDGED' ||
        kind == 'RESOLVED' ||
        kind == 'VERIFIED') {
      ref.invalidate(sosListProvider);
      ref.invalidate(sosCountsProvider);
      ref.invalidate(sosDetailProvider(event.sos.id));
      if (kind == 'RESOLVED' || kind == 'VERIFIED') {
        ref.invalidate(sosStatisticsProvider);
      }
    }
  });
  ref.onDispose(sub.cancel);
});

final sosAdminRepositoryProvider =
    Provider<SosAdminRepository>((ref) => sosAdminRepository);

/// Thao tác của admin; trả về thông báo lỗi hoặc null khi thành công.
class SosAdminActions {
  final Ref _ref;

  SosAdminActions(this._ref);

  Future<String?> acknowledge(String id) async {
    final res = await _ref.read(sosAdminRepositoryProvider).acknowledge(id);
    if (res.success) {
      _applySosUpdate(id, res.data);
      return null;
    }
    return res.message;
  }

  Future<String?> resolve(
    String id, {
    required bool falseAlarm,
    String? note,
  }) async {
    final res = await _ref.read(sosAdminRepositoryProvider).resolve(
      id,
      falseAlarm: falseAlarm,
      note: note,
    );
    if (res.success) {
      _applySosUpdate(id, res.data);
      _ref.invalidate(sosStatisticsProvider);
      return null;
    }
    return res.message;
  }

  Future<String?> verify(
    String id, {
    required bool falseAlarm,
    String? note,
  }) async {
    final res = await _ref.read(sosAdminRepositoryProvider).verify(
      id,
      falseAlarm: falseAlarm,
      note: note,
    );
    if (res.success) {
      _applySosUpdate(id, res.data);
      _ref.invalidate(sosStatisticsProvider);
      return null;
    }
    return res.message;
  }

  Future<String?> warnOffender(String userId, {String? note}) async {
    final res = await _ref
        .read(sosAdminRepositoryProvider)
        .warnOffender(userId, note: note);
    if (res.success) {
      _ref.invalidate(sosOffenderDetailProvider(userId));
      _ref.invalidate(sosStatisticsProvider);
      _ref.invalidate(sosCountsProvider);
      return null;
    }
    return res.message;
  }

  Future<String?> directLockOffender(
    String userId, {
    required String reason,
  }) async {
    final res = await _ref
        .read(sosAdminRepositoryProvider)
        .directLockOffender(userId, reason: reason);
    if (res.success) {
      _ref.invalidate(sosOffenderDetailProvider(userId));
      _ref.invalidate(sosStatisticsProvider);
      _ref.invalidate(sosCountsProvider);
      _ref.invalidate(userDetailProvider(userId));
      _ref.invalidate(userListProvider);
      return null;
    }
    return res.message;
  }

  void _applySosUpdate(String id, SosAlertModel? updated) {
    if (updated != null) {
      if (_ref.exists(sosDetailProvider(id))) {
        _ref.read(sosDetailProvider(id).notifier).applyRealtimeUpdate(updated);
      }
      for (final filter in SosFilter.values) {
        if (_ref.exists(sosListProvider(filter))) {
          _ref.read(sosListProvider(filter).notifier).applyItemUpdated(updated);
        }
      }
    } else {
      _ref.invalidate(sosListProvider);
      _ref.invalidate(sosDetailProvider(id));
    }
    _ref.invalidate(sosCountsProvider);
  }
}

final sosAdminActionsProvider =
    Provider<SosAdminActions>((ref) => SosAdminActions(ref));
