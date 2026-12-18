import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/features/auth/services/auth_service.dart';
import 'package:mobile_shared/mobile_shared.dart';
import 'package:smartspace_client/features/notifications/services/notification_router.dart';
import 'package:smartspace_client/features/notifications/models/notification_action.dart';
import 'package:smartspace_client/features/reports/providers/nearby_reports_alert_provider.dart';
import 'package:smartspace_client/features/sos/providers/sos_provider.dart';
import 'package:smartspace_client/routes/router_path.dart';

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
  VoidCallback? _wsStateListener;
  Future<void> Function()? _previousOnBeforeLogout;
  Future<void> Function()? _registeredLogoutHook;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);

    // Setup FCM tap → navigate listener
    _fcmTapSub = FirebaseService.onNotificationTapped.listen(_handleFcmTap);

    final callCtrl = ref.read(callControllerProvider.notifier);
    callCtrl.onCallScreenRequested = (callId) {
      final ctx = sharedNavigatorKey.currentContext;
      if (ctx == null || !ctx.mounted) return;
      final router = GoRouter.of(ctx);
      final targetPath = RouterPath.voiceCallWithId(callId);
      if (router.routeInformationProvider.value.uri.path == targetPath) return;
      router.push(targetPath);
    };
    _previousOnBeforeLogout = AuthService.onBeforeLogout;
    Future<void> chainedLogoutHook() async {
      if (_previousOnBeforeLogout != null) {
        await _previousOnBeforeLogout!();
      }
      if (mounted) {
        ref.read(sosProvider.notifier).resetOnLogout();
        await callCtrl.cleanupOnLogout();
      }
    }
    _registeredLogoutHook = chainedLogoutHook;
    AuthService.onBeforeLogout = chainedLogoutHook;

    _wsStateListener = () {
      if (webSocketService.isConnected) {
        debugPrint('[AppServices] WebSocket → CONNECTED, setting up WebSocket listeners...');
        _setupWebSockets();
      } else {
        WsServicesRegistry.resetAll();
      }
    };
    webSocketService.addListener(_wsStateListener!);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      FirebaseService.checkInitialMessage();
      FirebaseService.requestPermission();

      if (webSocketService.isConnected) {
        debugPrint('[AppServices] WebSocket already connected on first frame, setting up listeners...');
        _setupWebSockets();
      }
    });
  }

  /// Navigate based on FCM data payload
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
      NotificationRouter.handleAction(action);
    } else {
      debugPrint('[AppServices] FCM tap — no action type in data, ignoring');
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    ref.read(callControllerProvider.notifier).onAppLifecycleChanged(state);
    if (state == AppLifecycleState.resumed && ref.read(sosProvider).isLoaded) {
      ref.read(sosProvider.notifier).loadActive();
    }
  }

  void _setupWebSockets() {
    WsServicesRegistry.setupAll();
    if (ref.read(sosProvider).isLoaded) {
      ref.read(sosProvider.notifier).loadActive();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fcmTapSub?.cancel();
    if (identical(AuthService.onBeforeLogout, _registeredLogoutHook)) {
      AuthService.onBeforeLogout = _previousOnBeforeLogout;
    }
    if (_wsStateListener != null) {
      webSocketService.removeListener(_wsStateListener!);
    }
    WsServicesRegistry.resetAll();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Keep 15-minute nearby reports alert provider & global call controller alive
    ref.watch(nearbyReportsAlertProvider);
    ref.listen<CallState>(callControllerProvider, (_, _) {});
    return widget.child;
  }
}
