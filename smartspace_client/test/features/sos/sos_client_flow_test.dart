import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/core/api/api_response.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:mobile_shared/features/sos/services/sos_ws_service.dart';
import 'package:smartspace_client/features/sos/models/sos_history_page.dart';
import 'package:smartspace_client/features/sos/providers/sos_detail_provider.dart';
import 'package:smartspace_client/features/sos/providers/sos_history_provider.dart';
import 'package:smartspace_client/features/sos/providers/sos_provider.dart';
import 'package:smartspace_client/features/sos/repositories/sos_repo.dart';
import 'package:smartspace_client/features/sos/repositories/sos_repo_mock.dart';
import 'package:smartspace_client/features/sos/services/sos_location_tracker.dart';
import 'package:smartspace_client/features/sos/services/sos_service.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/routes/router_path.dart';
import 'package:smartspace_client/ui/mobile/sos/sos_active_screen.dart';
import 'package:smartspace_client/ui/mobile/sos/sos_detail_screen.dart';
import 'package:smartspace_client/ui/mobile/sos/sos_history_screen.dart';
import 'package:smartspace_client/ui/mobile/sos/widgets/sos_close_reason_sheet.dart';
import 'package:smartspace_client/ui/mobile/sos/widgets/sos_home_card.dart';
import 'package:smartspace_client/ui/mobile/sos/widgets/sos_widgets.dart';

class _FakeSosWsService extends SosWsService {
  final _ctrl = StreamController<SosRealtimeEvent>.broadcast();

  @override
  Stream<SosRealtimeEvent> get events => _ctrl.stream;

  void emit(SosRealtimeEvent event) => _ctrl.add(event);

  @override
  void dispose() {
    _ctrl.close();
    super.dispose();
  }
}

class _FakeSosRepo implements SosRepo {
  SosAlertModel? activeSos;
  final Map<String, SosAlertModel> byId = {};
  ESosClientCloseReason? lastReasonType;
  String? lastReasonNote;
  final Map<String, List<SosAlertModel>> pagesByStatusAndPage = {};
  int getActiveCalls = 0;
  Completer<ApiResponse<SosAlertModel>>? pendingGetActive;
  String? markSafeFailureMessage;
  final Map<int, Completer<ApiResponse<SosHistoryPage>>> pendingHistoryByPage = {};
  final Map<int, String> historyFailureByPage = {};
  final Map<String, String> byIdFailureById = {};
  final List<int> historyRequestedPages = [];

  @override
  Future<ApiResponse<SosAlertModel>> start({
    required double latitude,
    required double longitude,
    double? accuracy,
  }) async {
    final created = SosAlertModel(
      id: 'sos-1',
      status: ESosStatus.active,
      user: const SosUserModel(id: 'u-1', fullName: 'Client A'),
      latitude: latitude,
      longitude: longitude,
      accuracy: accuracy,
      createdAt: DateTime(2026, 1, 1, 10, 0),
    );
    activeSos = created;
    byId[created.id] = created;
    return ApiResponse(success: true, message: 'OK', data: created);
  }

  @override
  Future<ApiResponse<SosAlertModel>> getActive() async {
    getActiveCalls++;
    final pending = pendingGetActive;
    if (pending != null) {
      return pending.future;
    }
    return ApiResponse(success: true, message: 'OK', data: activeSos);
  }

  @override
  Future<ApiResponse<SosAlertModel>> updateLocation(
    String id, {
    required double latitude,
    required double longitude,
    double? accuracy,
  }) async {
    return ApiResponse(success: true, message: 'OK', data: activeSos);
  }

  @override
  Future<ApiResponse<SosAlertModel>> markSafe(
    String id, {
    ESosClientCloseReason? reasonType,
    String? reasonNote,
  }) async {
    lastReasonType = reasonType;
    lastReasonNote = reasonNote;
    if (markSafeFailureMessage != null) {
      return ApiResponse(success: false, message: markSafeFailureMessage!);
    }
    final closed = SosAlertModel(
      id: id,
      status: ESosStatus.resolved,
      resolution: ESosResolution.safeByUser,
      user: const SosUserModel(id: 'u-1', fullName: 'Client A'),
      latitude: 10.85,
      longitude: 106.77,
      clientCloseReason: reasonType,
      clientCloseNote: reasonNote,
      resolvedAt: DateTime(2026, 1, 1, 10, 5),
    );
    activeSos = null;
    byId[id] = closed;
    return ApiResponse(success: true, message: 'OK', data: closed);
  }

  @override
  Future<ApiResponse<SosAlertModel>> getById(String id) async {
    if (byIdFailureById.containsKey(id)) {
      return ApiResponse(success: false, message: byIdFailureById[id]!);
    }
    final found = byId[id];
    if (found == null) {
      return ApiResponse(success: false, message: 'Not found');
    }
    return ApiResponse(success: true, message: 'OK', data: found);
  }

  @override
  Future<ApiResponse<SosHistoryPage>> getHistory({
    required String status,
    int page = 1,
    int size = 20,
  }) async {
    historyRequestedPages.add(page);
    final pending = pendingHistoryByPage[page];
    if (pending != null) {
      return pending.future;
    }
    if (historyFailureByPage.containsKey(page)) {
      return ApiResponse(success: false, message: historyFailureByPage[page]!);
    }
    final items = pagesByStatusAndPage['$status-$page'] ?? const [];
    return ApiResponse(
      success: true,
      message: 'OK',
      data: SosHistoryPage(
        items: items,
        currentPage: page,
        totalPages: 2,
        totalElements: 3,
      ),
    );
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Client SOS Flows (R4, R5, R7)', () {
    // Test Case ID: SMP-539
    // Description: Admin hoàn tất SOS qua WebSocket xóa SOS đang mở và hiện ghi chú hoàn tất; kỳ vọng: SOS đang mở bị xóa; adminCompletedSos có ghi chú.
    test('R4: Admin completion over WS clears active SOS and exposes adminCompletedSos with note', () async {
      final repo = _FakeSosRepo();
      final ws = _FakeSosWsService();
      final notifier = SosNotifier(SosService(repo: repo), SosLocationTracker(), ws);

      await notifier.start(latitude: 10.85, longitude: 106.77);
      expect(notifier.state.hasOpen, isTrue);

      final resolvedByAdmin = SosAlertModel(
        id: 'sos-1',
        status: ESosStatus.resolved,
        resolution: ESosResolution.resolvedByAdmin,
        user: const SosUserModel(id: 'u-1', fullName: 'Client A'),
        latitude: 10.85,
        longitude: 106.77,
        resolvedBy: const SosUserModel(
          id: 'a-1',
          fullName: 'Admin One',
          avatarUrl: 'https://example.com/admin.png',
        ),
        resolutionNote: 'Security team arrived and assisted.',
        resolvedAt: DateTime(2026, 1, 1, 10, 10),
      );

      ws.emit(SosRealtimeEvent(event: 'RESOLVED', sos: resolvedByAdmin));
      await Future<void>.delayed(Duration.zero);

      expect(notifier.state.hasOpen, isFalse);
      expect(notifier.state.sos, isNull);
      expect(notifier.state.adminCompletedSos?.id, 'sos-1');
      expect(notifier.state.adminCompletedSos?.resolvedBy?.fullName, 'Admin One');
      expect(notifier.state.adminCompletedSos?.resolutionNote, 'Security team arrived and assisted.');

      final consumed = notifier.consumeAdminCompletion();
      expect(consumed?.id, 'sos-1');
      expect(notifier.state.adminCompletedSos, isNull);

      notifier.dispose();
      ws.dispose();
    });

    // Test Case ID: SMP-540
    // Description: loadActive tải lại chi tiết khi SOS đang mở đã bị Admin đóng; kỳ vọng: Gọi getById và cập nhật trạng thái hoàn tất.
    test('R4 fallback: loadActive fetches getById when previously open SOS is closed by Admin', () async {
      final repo = _FakeSosRepo();
      final ws = _FakeSosWsService();
      final notifier = SosNotifier(SosService(repo: repo), SosLocationTracker(), ws);

      await notifier.start(latitude: 10.85, longitude: 106.77);
      expect(notifier.state.hasOpen, isTrue);

      // Simulate Admin closing SOS while WS was disconnected
      repo.activeSos = null;
      repo.byId['sos-1'] = SosAlertModel(
        id: 'sos-1',
        status: ESosStatus.resolved,
        resolution: ESosResolution.resolvedByAdmin,
        user: const SosUserModel(id: 'u-1', fullName: 'Client A'),
        latitude: 10.85,
        longitude: 106.77,
        resolvedBy: const SosUserModel(id: 'a-1', fullName: 'Admin One'),
        resolutionNote: 'Resolved offline.',
      );

      await notifier.loadActive();

      expect(notifier.state.hasOpen, isFalse);
      expect(notifier.state.adminCompletedSos?.resolutionNote, 'Resolved offline.');

      notifier.dispose();
      ws.dispose();
    });

    // Test Case ID: SMP-541
    // Description: Client báo an toàn gửi loại lý do và ghi chú; kỳ vọng: Repo nhận đúng reasonType, reasonNote; không bật adminCompletedSos.
    test('R5: Client markSafe submits reasonType and reasonNote without triggering adminCompletedSos', () async {
      final repo = _FakeSosRepo();
      final ws = _FakeSosWsService();
      final notifier = SosNotifier(SosService(repo: repo), SosLocationTracker(), ws);

      await notifier.start(latitude: 10.85, longitude: 106.77);
      final res = await notifier.markSafe(
        reasonType: ESosClientCloseReason.falseAlarm,
        reasonNote: 'Pressed in pocket',
      );

      expect(res.success, isTrue);
      expect(repo.lastReasonType, ESosClientCloseReason.falseAlarm);
      expect(repo.lastReasonNote, 'Pressed in pocket');
      expect(notifier.state.hasOpen, isFalse);
      expect(notifier.state.adminCompletedSos, isNull);

      notifier.dispose();
      ws.dispose();
    });

    // Test Case ID: SMP-542
    // Description: Trang lịch sử SOS đọc PageResponse 1-based và tải trang khi cuộn; kỳ vọng: Parse đúng trang; cuộn tải trang kế tiếp.
    test('R7: SosHistoryPage parses 1-based PageResponse and SosHistoryNotifier loads pages via infinite scroll', () async {
      final pageJson = {
        'content': [
          {
            'id': 'sos-10',
            'status': 'RESOLVED',
            'user': {'id': 'u-1', 'full_name': 'Client A'},
            'latitude': 10.85,
            'longitude': 106.77,
          },
        ],
        'currentPage': 1,
        'totalPages': 2,
        'totalElements': 2,
      };
      final parsed = SosHistoryPage.fromJson(pageJson);
      expect(parsed.items.length, 1);
      expect(parsed.currentPage, 1);
      expect(parsed.hasMore, isTrue);

      final repo = _FakeSosRepo();
      repo.pagesByStatusAndPage['resolved-1'] = [
        SosAlertModel(
          id: 'sos-10',
          status: ESosStatus.resolved,
          user: const SosUserModel(id: 'u-1', fullName: 'Client A'),
          latitude: 10.85,
          longitude: 106.77,
        ),
        SosAlertModel(
          id: 'sos-11',
          status: ESosStatus.resolved,
          user: const SosUserModel(id: 'u-1', fullName: 'Client A'),
          latitude: 10.85,
          longitude: 106.77,
        ),
      ];
      repo.pagesByStatusAndPage['resolved-2'] = [
        SosAlertModel(
          id: 'sos-12',
          status: ESosStatus.resolved,
          user: const SosUserModel(id: 'u-1', fullName: 'Client A'),
          latitude: 10.85,
          longitude: 106.77,
        ),
      ];

      final ws = _FakeSosWsService();
      final historyNotifier = SosHistoryNotifier(
        SosService(repo: repo),
        SosHistoryTab.closed,
        ws,
        loadCurrentUserId: () async => 'u-1',
      );
      await historyNotifier.refresh();

      expect(historyNotifier.state.items.map((e) => e.id).toList(), ['sos-10', 'sos-11']);
      expect(historyNotifier.state.hasMore, isTrue);

      await historyNotifier.loadMore();
      expect(historyNotifier.state.items.map((e) => e.id).toList(), ['sos-10', 'sos-11', 'sos-12']);
      expect(historyNotifier.state.hasMore, isFalse);

      historyNotifier.dispose();
      ws.dispose();
    });

    // Test Case ID: SMP-543
    // Description: Màn hình SOS đang mở tự đóng khi Admin hoàn tất; kỳ vọng: Màn SOS đóng và hiển thị thông tin hoàn tất.
    testWidgets(
      'R4 Widget Stack: Home -> push Active -> Admin resolves -> Active pops and Admin completion dialog stays visible on Home',
      (tester) async {
        final repo = _FakeSosRepo();
        final ws = _FakeSosWsService();
        final notifier = SosNotifier(SosService(repo: repo), SosLocationTracker(), ws);
        await notifier.start(latitude: 10.85, longitude: 106.77);

        final router = GoRouter(
          initialLocation: RouterPath.home,
          routes: [
            GoRoute(
              path: RouterPath.home,
              builder: (_, _) => const Scaffold(
                body: Padding(
                  padding: EdgeInsets.all(16),
                  child: SosHomeCard(),
                ),
              ),
            ),
            GoRoute(
              path: RouterPath.sosActive,
              builder: (_, _) => const MobileSosActiveScreen(),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sosProvider.overrideWith((_) => notifier),
            ],
            child: MaterialApp.router(
              locale: const Locale('en'),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Home renders active SOS banner; tap it to push Active SOS screen
        expect(find.byType(SosHomeCard), findsOneWidget);
        await tester.tap(find.text('Your SOS is active'));
        await tester.pumpAndSettle();

        expect(find.byType(MobileSosActiveScreen), findsOneWidget);

        // Admin resolves the SOS in real time while Client is on MobileSosActiveScreen
        ws.emit(
          SosRealtimeEvent(
            event: 'RESOLVED',
            sos: SosAlertModel(
              id: 'sos-1',
              status: ESosStatus.resolved,
              resolution: ESosResolution.resolvedByAdmin,
              user: const SosUserModel(id: 'u-1', fullName: 'Client A'),
              latitude: 10.85,
              longitude: 106.77,
              resolvedBy: const SosUserModel(id: 'a-1', fullName: 'Admin One'),
              resolutionNote: 'Security team arrived and confirmed safety.',
              resolvedAt: DateTime(2026, 1, 1, 10, 10),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Active SOS screen must be popped, Home returned to normal slider, AND Admin note dialog visible over Home
        expect(find.byType(MobileSosActiveScreen), findsNothing);
        expect(find.byType(SosHomeCard), findsOneWidget);
        expect(find.byType(AlertDialog), findsOneWidget);
        expect(find.text('SOS completed'), findsOneWidget);
        expect(find.text('Admin One'), findsOneWidget);
        expect(find.text('Security team arrived and confirmed safety.'), findsOneWidget);

        // Dismiss dialog -> Home remains clean without active banner
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(find.text('Slide to send SOS'), findsOneWidget);

        router.dispose();
        ws.dispose();
      },
    );

    // Test Case ID: SMP-544
    // Description: Xác định Admin xử lý loại trừ client và dùng người xác minh khi cần; kỳ vọng: Trả Admin xác minh thay vì client.
    test('HIGH #9: resolveSosAssignedAdmin excludes client user from resolvedBy and falls back to verifiedBy', () {
      const client = SosUserModel(id: 'u-1', fullName: 'Client A');
      const verifier = SosUserModel(id: 'a-2', fullName: 'Admin Verifier');
      const ackAdmin = SosUserModel(id: 'a-1', fullName: 'Admin Ack');

      final safeByClientWithVerifier = SosAlertModel(
        id: 'sos-9a',
        status: ESosStatus.resolved,
        resolution: ESosResolution.safeByUser,
        user: client,
        latitude: 10.85,
        longitude: 106.77,
        resolvedBy: client,
        verifiedBy: verifier,
      );
      expect(resolveSosAssignedAdmin(safeByClientWithVerifier)?.id, 'a-2');

      final falseAlarmSelfResolved = SosAlertModel(
        id: 'sos-9b',
        status: ESosStatus.resolved,
        resolution: ESosResolution.falseAlarm,
        user: client,
        latitude: 10.85,
        longitude: 106.77,
        resolvedBy: client,
        verifiedBy: null,
      );
      expect(resolveSosAssignedAdmin(falseAlarmSelfResolved), isNull);

      final ackTakesPriority = SosAlertModel(
        id: 'sos-9c',
        status: ESosStatus.resolved,
        resolution: ESosResolution.safeByUser,
        user: client,
        latitude: 10.85,
        longitude: 106.77,
        acknowledgedBy: ackAdmin,
        resolvedBy: client,
        verifiedBy: verifier,
      );
      expect(resolveSosAssignedAdmin(ackTakesPriority)?.id, 'a-1');
    });

    // Test Case ID: SMP-545
    // Description: Lịch sử SOS chống tranh chấp làm mới/tải thêm và tạm dừng khi lỗi; kỳ vọng: Không trùng dữ liệu; dừng tự tải đến khi thử lại.
    test('HIGH #11: SosHistoryNotifier guards refresh/loadMore race and pauses auto-loadMore on error until retry', () async {
      final repo = _FakeSosRepo();
      repo.pagesByStatusAndPage['resolved-1'] = [
        SosAlertModel(
          id: 'sos-1',
          status: ESosStatus.resolved,
          user: const SosUserModel(id: 'u-1', fullName: 'Client A'),
          latitude: 10.85,
          longitude: 106.77,
        ),
      ];
      repo.pagesByStatusAndPage['resolved-2'] = [
        SosAlertModel(
          id: 'sos-2',
          status: ESosStatus.resolved,
          user: const SosUserModel(id: 'u-1', fullName: 'Client A'),
          latitude: 10.85,
          longitude: 106.77,
        ),
      ];

      final ws = _FakeSosWsService();
      final notifier = SosHistoryNotifier(
        SosService(repo: repo),
        SosHistoryTab.closed,
        ws,
        loadCurrentUserId: () async => 'u-1',
      );
      await notifier.refresh();
      expect(notifier.state.items.map((e) => e.id).toList(), ['sos-1']);

      // Simulate stale loadMore(page 2) racing with refresh(page 1)
      final page2Completer = Completer<ApiResponse<SosHistoryPage>>();
      repo.pendingHistoryByPage[2] = page2Completer;
      final loadMoreFuture = notifier.loadMore();
      expect(notifier.state.isLoadingMore, isTrue);

      await notifier.refresh();
      expect(notifier.state.isLoadingMore, isFalse);

      // Complete stale page 2 after refresh -> must be ignored by _requestEpoch
      page2Completer.complete(
        ApiResponse(
          success: true,
          message: 'OK',
          data: SosHistoryPage(
            items: repo.pagesByStatusAndPage['resolved-2']!,
            currentPage: 2,
            totalPages: 2,
            totalElements: 2,
          ),
        ),
      );
      await loadMoreFuture;
      expect(notifier.state.items.map((e) => e.id).toList(), ['sos-1']);
      repo.pendingHistoryByPage.remove(2);

      // Failure on loadMore sets loadMoreError and blocks auto loadMore until retryLoadMore()
      repo.historyFailureByPage[2] = 'DioException [connection error]: socket closed';
      repo.historyRequestedPages.clear();
      await notifier.loadMore();
      expect(notifier.state.loadMoreError, isNotNull);
      expect(notifier.state.isLoadingMore, isFalse);

      // Subsequent auto loadMore must be a no-op while loadMoreError != null
      await notifier.loadMore();
      expect(repo.historyRequestedPages, [2]);

      // Retry clears loadMoreError and appends page 2
      repo.historyFailureByPage.remove(2);
      await notifier.retryLoadMore();
      expect(notifier.state.loadMoreError, isNull);
      expect(notifier.state.items.map((e) => e.id).toList(), ['sos-1', 'sos-2']);

      notifier.dispose();
      ws.dispose();
    });

    // Test Case ID: SMP-546
    // Description: Báo an toàn thất bại thì đồng bộ lại và chống gọi loadActive đồng thời; kỳ vọng: Trạng thái được đồng bộ lại; chỉ một request loadActive.
    test('MEDIUM #23: markSafe failure resyncs via loadActive, and loadActive guards concurrent calls', () async {
      final repo = _FakeSosRepo();
      final ws = _FakeSosWsService();
      final notifier = SosNotifier(SosService(repo: repo), SosLocationTracker(), ws);

      await notifier.start(latitude: 10.85, longitude: 106.77);
      expect(notifier.state.hasOpen, isTrue);

      // Concurrent loadActive calls share one in-flight request
      final pending = Completer<ApiResponse<SosAlertModel>>();
      repo.pendingGetActive = pending;
      repo.getActiveCalls = 0;
      final f1 = notifier.loadActive();
      final f2 = notifier.loadActive();
      expect(repo.getActiveCalls, 1);
      pending.complete(ApiResponse(success: true, message: 'OK', data: repo.activeSos));
      await Future.wait([f1, f2]);
      repo.pendingGetActive = null;

      // Admin closes SOS on backend while client calls markSafe -> markSafe fails and resyncs via loadActive
      repo.activeSos = null;
      repo.byId['sos-1'] = SosAlertModel(
        id: 'sos-1',
        status: ESosStatus.resolved,
        resolution: ESosResolution.resolvedByAdmin,
        user: const SosUserModel(id: 'u-1', fullName: 'Client A'),
        latitude: 10.85,
        longitude: 106.77,
        resolvedBy: const SosUserModel(id: 'a-1', fullName: 'Admin One'),
        resolutionNote: 'Closed by admin first.',
      );
      repo.markSafeFailureMessage = 'Already closed';

      final res = await notifier.markSafe(reasonType: ESosClientCloseReason.nowSafe);
      expect(res.success, isFalse);
      expect(notifier.state.hasOpen, isFalse);
      expect(notifier.state.adminCompletedSos?.id, 'sos-1');
      expect(notifier.state.adminCompletedSos?.resolutionNote, 'Closed by admin first.');

      notifier.dispose();
      ws.dispose();
    });

    // Test Case ID: SMP-547
    // Description: SosRepoMock tương thích với repo thật cho vị trí, báo an toàn, lịch sử; kỳ vọng: Hành vi giống repo thật, giới hạn trang đúng.
    test('LOW: SosRepoMock parity for updateLocation, markSafe, and getHistory clamping', () async {
      final mock = SosRepoMock();
      final started = await mock.start(latitude: 10.0, longitude: 106.0, accuracy: 8);
      final sosId = started.data!.id;

      // Mismatched id fails
      final badLoc = await mock.updateLocation('wrong-id', latitude: 10.1, longitude: 106.1);
      expect(badLoc.success, isFalse);

      // Valid id appends track (newest first)
      final okLoc = await mock.updateLocation(sosId, latitude: 10.2, longitude: 106.2, accuracy: 5);
      expect(okLoc.success, isTrue);
      expect(okLoc.data!.track.length, 2);
      expect(okLoc.data!.track.first.latitude, 10.2);

      // Mismatched id on markSafe fails
      final badSafe = await mock.markSafe('wrong-id', reasonNote: '  note  ');
      expect(badSafe.success, isFalse);

      // Valid markSafe trims reasonNote
      final okSafe = await mock.markSafe(
        sosId,
        reasonType: ESosClientCloseReason.other,
        reasonNote: '   all good now   ',
      );
      expect(okSafe.success, isTrue);
      expect(okSafe.data!.clientCloseNote, 'all good now');

      // History clamps page < 1 and size < 1
      final history = await mock.getHistory(status: 'resolved', page: 0, size: -5);
      expect(history.success, isTrue);
      expect(history.data!.currentPage, 1);
      expect(history.data!.items.length, 1);
    });

    // Test Case ID: SMP-548
    // Description: Thông báo lỗi kỹ thuật được thay bằng câu dễ hiểu; kỳ vọng: Hiển thị câu thông báo thân thiện.
    test('Error sanitization replaces raw technical exception text with friendly fallback', () {
      expect(
        sanitizeSosErrorMessage(
          'DioException [bad response]: This exception was thrown because the response has a status code of 500',
          fallback: 'Friendly fallback',
        ),
        'Friendly fallback',
      );
      expect(
        sanitizeSosErrorMessage(
          'SocketException: Failed host lookup',
          fallback: 'Friendly fallback',
        ),
        'Friendly fallback',
      );
      expect(
        sanitizeSosErrorMessage(
          'SOS signal has already been closed',
          fallback: 'Friendly fallback',
        ),
        'SOS signal has already been closed',
      );
    });

    // Test Case ID: SMP-549
    // Description: Màn lịch sử SOS loại client khỏi người xử lý, làm sạch lỗi và thử lại; kỳ vọng: Hiển thị đúng người xử lý, lỗi thân thiện, nút thử lại hoạt động.
    testWidgets(
      'HIGH #9 & #11 Widget: SosHistoryScreen excludes client resolvedBy, sanitizes errors, and retries loadMore',
      (tester) async {
        final repo = _FakeSosRepo();
        const client = SosUserModel(id: 'u-1', fullName: 'Client A');
        const verifier = SosUserModel(id: 'a-2', fullName: 'Admin Verifier');
        repo.pagesByStatusAndPage['resolved-1'] = [
          SosAlertModel(
            id: 'sos-closed-1',
            status: ESosStatus.resolved,
            resolution: ESosResolution.safeByUser,
            user: client,
            latitude: 10.85,
            longitude: 106.77,
            resolvedBy: client,
            verifiedBy: verifier,
          ),
        ];
        repo.pagesByStatusAndPage['resolved-2'] = [
          SosAlertModel(
            id: 'sos-closed-2',
            status: ESosStatus.resolved,
            resolution: ESosResolution.resolvedByAdmin,
            user: client,
            latitude: 10.86,
            longitude: 106.78,
            resolvedBy: const SosUserModel(id: 'a-3', fullName: 'Admin Three'),
          ),
        ];
        repo.historyFailureByPage[2] = 'Exception: Network timeout #0 foo.dart:12';

        final ws = _FakeSosWsService();
        final closedNotifier = SosHistoryNotifier(
          SosService(repo: repo),
          SosHistoryTab.closed,
          ws,
          loadCurrentUserId: () async => 'u-1',
        );
        final activeNotifier = SosHistoryNotifier(
          SosService(repo: repo),
          SosHistoryTab.active,
          ws,
          loadCurrentUserId: () async => 'u-1',
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sosHistoryProvider(SosHistoryTab.closed).overrideWith((_) => closedNotifier),
              sosHistoryProvider(SosHistoryTab.active).overrideWith((_) => activeNotifier),
            ],
            child: const MaterialApp(
              locale: Locale('en'),
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: MobileSosHistoryScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Switch to Closed history tab
        await tester.tap(find.text('Closed history'));
        await tester.pumpAndSettle();

        // Shows Admin Verifier, NOT Client A
        expect(find.text('Admin Verifier'), findsOneWidget);
        expect(find.text('Client A'), findsNothing);

        // Trigger loadMore failure -> shows localized Retry footer without raw exception text
        await closedNotifier.loadMore();
        await tester.pumpAndSettle();
        expect(find.text('Could not load more SOS history.'), findsOneWidget);
        expect(find.textContaining('Exception:'), findsNothing);
        expect(find.text('Retry'), findsOneWidget);

        // Tap Retry -> loads page 2
        repo.historyFailureByPage.remove(2);
        await tester.tap(find.text('Retry'));
        await tester.pumpAndSettle();
        expect(find.text('Admin Three'), findsOneWidget);
        expect(find.text('Could not load more SOS history.'), findsNothing);

        ws.dispose();
      },
    );

    // Test Case ID: SMP-550
    // Description: Bảng chọn lý do đóng SOS có nội dung tiếng Việt và nhãn trợ năng; kỳ vọng: Văn bản đúng L10n và có Semantics.
    testWidgets(
      'MEDIUM #22 & Accessibility: Vietnamese L10n copy and Semantics on close reason sheet',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            locale: const Locale('vi'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: AppLocalizations.supportedLocales,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: FilledButton(
                    onPressed: () => showSosCloseReasonSheet(context),
                    child: const Text('Open'),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open'));
        await tester.pumpAndSettle();

        expect(find.text('Tôi đã an toàn'), findsOneWidget);
        expect(find.text('Tôi bấm nhầm / Báo động nhầm'), findsOneWidget);

        final semantics = tester.getSemantics(find.text('Tôi đã an toàn'));
        expect(semantics.flagsCollection.isSelected, Tristate.isTrue);
        expect(semantics.flagsCollection.isInMutuallyExclusiveGroup, isTrue);
        expect(semantics.flagsCollection.isButton, isTrue);
      },
    );

    // Test Case ID: SMP-551
    // Description: Nút trên thẻ SOS và màn SOS đủ kích thước chạm 48dp; kỳ vọng: Vùng chạm ≥ 48dp.
    testWidgets(
      'MEDIUM #23 & Touch Target: SosHomeCard Emergency Contacts button >= 48dp and ActiveScreen cold-start uses go',
      (tester) async {
        final repo = _FakeSosRepo();
        final ws = _FakeSosWsService();
        final notifier = SosNotifier(SosService(repo: repo), SosLocationTracker(), ws);
        await notifier.start(latitude: 10.85, longitude: 106.77);

        // Verify Emergency Contacts button >= 48dp height on Home
        await tester.pumpWidget(
          ProviderScope(
            overrides: [sosProvider.overrideWith((_) => notifier)],
            child: const MaterialApp(
              locale: Locale('en'),
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: Scaffold(body: SosHomeCard()),
            ),
          ),
        );
        await tester.pumpAndSettle();
        // Force inactive view to inspect Emergency Contacts button
        repo.activeSos = null;
        notifier.resetOnLogout();
        await tester.pumpAndSettle();
        final contactsButton = find.widgetWithText(TextButton, 'Emergency contacts');
        expect(contactsButton, findsOneWidget);
        expect(tester.getSize(contactsButton).height, greaterThanOrEqualTo(48));

        // Verify MobileSosActiveScreen when !canPop navigates via go(home) without throwing
        final router = GoRouter(
          initialLocation: RouterPath.sosActive,
          routes: [
            GoRoute(
              path: RouterPath.home,
              builder: (_, _) => const Scaffold(body: Text('HomeRoot')),
            ),
            GoRoute(
              path: RouterPath.sosActive,
              builder: (_, _) => const MobileSosActiveScreen(),
            ),
          ],
        );

        await tester.pumpWidget(
          ProviderScope(
            overrides: [sosProvider.overrideWith((_) => notifier)],
            child: MaterialApp.router(
              locale: const Locale('en'),
              localizationsDelegates: const [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              routerConfig: router,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Back to home'), findsOneWidget);
        await tester.tap(find.text('Back to home'));
        await tester.pumpAndSettle();
        expect(find.text('HomeRoot'), findsOneWidget);

        router.dispose();
        ws.dispose();
      },
    );

    // Test Case ID: SMP-552
    // Description: Màn chi tiết SOS hiển thị lỗi thân thiện khi tải thất bại; kỳ vọng: Hiển thị thông báo lỗi thân thiện.
    testWidgets(
      'MEDIUM #23 & Error Sanitization: SosDetailScreen shows friendly error on failure',
      (tester) async {
        final repo = _FakeSosRepo();
        repo.byIdFailureById['sos-err'] = 'DioException [bad response]: status code of 500';
        final ws = _FakeSosWsService();
        final detailNotifier = SosDetailNotifier(SosService(repo: repo), 'sos-err', ws);
        final sosNotifier = SosNotifier(SosService(repo: repo), SosLocationTracker(), ws);

        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              sosDetailProvider('sos-err').overrideWith((_) => detailNotifier),
              sosProvider.overrideWith((_) => sosNotifier),
            ],
            child: const MaterialApp(
              locale: Locale('en'),
              localizationsDelegates: [
                AppLocalizations.delegate,
                GlobalMaterialLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              home: MobileSosDetailScreen(sosId: 'sos-err'),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Could not load this SOS.'), findsOneWidget);
        expect(find.textContaining('DioException'), findsNothing);

        ws.dispose();
      },
    );
  });
}
