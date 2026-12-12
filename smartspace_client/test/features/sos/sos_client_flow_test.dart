import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/core/api/api_response.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:mobile_shared/features/sos/services/sos_ws_service.dart';
import 'package:smartspace_client/features/sos/models/sos_history_page.dart';
import 'package:smartspace_client/features/sos/providers/sos_history_provider.dart';
import 'package:smartspace_client/features/sos/providers/sos_provider.dart';
import 'package:smartspace_client/features/sos/repositories/sos_repo.dart';
import 'package:smartspace_client/features/sos/services/sos_location_tracker.dart';
import 'package:smartspace_client/features/sos/services/sos_service.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/routes/router_path.dart';
import 'package:smartspace_client/ui/mobile/sos/sos_active_screen.dart';
import 'package:smartspace_client/ui/mobile/sos/widgets/sos_home_card.dart';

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
  });
}
