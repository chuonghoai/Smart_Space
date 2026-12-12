import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/features/auth/services/auth_service.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:mobile_shared/features/sos/services/sos_ws_service.dart';
import 'package:mobile_shared/mobile_shared.dart';
import 'package:smartspace_admin/features/notifications/models/notification_action.dart';
import 'package:smartspace_admin/features/notifications/services/notification_router.dart';
import 'package:smartspace_admin/features/sos/services/admin_sos_alert_service.dart';
import 'package:smartspace_admin/routes/router_path.dart';

/// Global widget that initializes app-level services once and keeps them alive
/// for the entire lifecycle of the app, regardless of which screen is visible.
class AppServicesInitializer extends ConsumerStatefulWidget {
  final Widget child;

  const AppServicesInitializer({super.key, required this.child});

  @override
  ConsumerState<AppServicesInitializer> createState() =>
      _AppServicesInitializerState();
}

class _AppServicesInitializerState
    extends ConsumerState<AppServicesInitializer> with WidgetsBindingObserver {
  StreamSubscription<Map<String, dynamic>>? _fcmTapSub;
  StreamSubscription<RemoteMessage>? _fcmForegroundSub;
  StreamSubscription<SosRealtimeEvent>? _sosWsSub;
  VoidCallback? _wsStateListener;
  AppLifecycleState _lifecycleState = AppLifecycleState.resumed;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Setup FCM tap → navigate listener
    _fcmTapSub = FirebaseService.onNotificationTapped.listen(_handleFcmTap);

    // Setup FCM foreground → auto-surface incoming SOS alert (R9)
    _fcmForegroundSub =
        FirebaseService.foregroundMessages.listen(_handleForegroundFcm);

    // Setup WebSocket SOS STARTED → auto-surface incoming SOS alert (R9)
    _sosWsSub = sosWsService.events.listen(_handleSosWsEvent);

    // Setup native Android Full-Screen / bringToFront SOS intent callback (R9)
    adminSosAlertService.onNativeSosIntent = _dispatchIncomingSosAlert;

    final callCtrl = ref.read(callControllerProvider.notifier);
    callCtrl.onCallScreenRequested = (callId) {
      final ctx = sharedNavigatorKey.currentContext;
      if (ctx == null || !ctx.mounted) return;
      final router = GoRouter.of(ctx);
      final targetPath = RouterPath.voiceCallWithId(callId);
      if (router.routeInformationProvider.value.uri.path == targetPath) return;
      router.push(targetPath);
    };
    AuthService.onBeforeLogout = () async {
      if (mounted) {
        await callCtrl.cleanupOnLogout();
      }
    };

    _wsStateListener = () {
      if (webSocketService.isConnected) {
        debugPrint(
            '[AppServices] WebSocket → CONNECTED, setting up WebSocket listeners...');
        _setupWebSockets();
      } else {
        WsServicesRegistry.resetAll();
      }
    };
    webSocketService.addListener(_wsStateListener!);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      FirebaseService.checkInitialMessage();
      FirebaseService.requestPermission();
      _checkPendingSosAlert();

      if (webSocketService.isConnected) {
        debugPrint(
            '[AppServices] WebSocket already connected on first frame, setting up listeners...');
        _setupWebSockets();
      }
    });
  }

  /// Navigate based on FCM tap payload
  void _handleFcmTap(Map<String, dynamic> data) {
    debugPrint('[AppServices] FCM tap received — data=$data');
    final type = data['type']?.toString() ?? '';
    if (type == 'WS_CALL_INCOMING') {
      ref
          .read(callControllerProvider.notifier)
          .openActiveCallFromNotice(data['callId']?.toString() ?? '');
      return;
    }
    final action = NotificationAction.fromJson(data);
    if (action.type.isNotEmpty) {
      final enriched = NotificationAction(
        type: action.type,
        payload: {...action.payload, '_userTapped': true},
      );
      NotificationRouter.handleAction(enriched);
    } else {
      debugPrint('[AppServices] FCM tap — no action type in data, ignoring');
    }
  }

  void _handleForegroundFcm(RemoteMessage message) {
    if (message.data.isEmpty) return;
    final alert = SosIncomingAlertPayload.tryParseActionData(message.data);
    if (alert == null) return;
    if (_lifecycleState != AppLifecycleState.resumed) {
      adminSosAlertService.surfaceFromBackground(alert);
    }
    _dispatchIncomingSosAlert(alert);
  }

  void _handleSosWsEvent(SosRealtimeEvent event) {
    if (event.event.toUpperCase() != 'STARTED') return;
    final alert = SosIncomingAlertPayload.fromSosModel(event.sos);
    if (_lifecycleState != AppLifecycleState.resumed) {
      adminSosAlertService.surfaceFromBackground(alert);
    }
    _dispatchIncomingSosAlert(alert);
  }

  void _dispatchIncomingSosAlert(SosIncomingAlertPayload alert) {
    final action = NotificationAction(
      type: 'SOS_ALERT',
      payload: alert.toPayloadJson(),
    );
    NotificationRouter.handleAction(action);
  }

  Future<void> _checkPendingSosAlert() async {
    final pending = await adminSosAlertService.consumePendingAlert();
    if (!mounted || pending == null) return;
    await Future<void>.delayed(const Duration(milliseconds: 350));
    if (!mounted) return;
    _dispatchIncomingSosAlert(pending);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _lifecycleState = state;
    ref.read(callControllerProvider.notifier).onAppLifecycleChanged(state);
    if (state == AppLifecycleState.resumed) {
      _checkPendingSosAlert();
    }
  }

  void _setupWebSockets() {
    WsServicesRegistry.setupAll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fcmTapSub?.cancel();
    _fcmForegroundSub?.cancel();
    _sosWsSub?.cancel();
    adminSosAlertService.onNativeSosIntent = null;
    if (_wsStateListener != null) {
      webSocketService.removeListener(_wsStateListener!);
    }
    WsServicesRegistry.resetAll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<CallState>(callControllerProvider, (_, _) {});
    return widget.child;
  }
}
