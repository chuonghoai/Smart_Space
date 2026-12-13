import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:smartspace_admin/features/sos/services/admin_sos_alert_service.dart';
import 'package:smartspace_admin/routes/router_path.dart';
import 'package:smartspace_admin/features/notifications/models/notification_action.dart';
import 'package:mobile_shared/core/toast/toast_service.dart';

class NotificationRouter {
  static void handleAction(NotificationAction action) {
    final ctx = sharedNavigatorKey.currentContext;
    if (ctx == null || !ctx.mounted) {
      debugPrint('[NotificationRouter] Context is null, cannot navigate');
      return;
    }

    switch (action.type) {
      case 'REPORT':
      case 'REPORT_DETAIL':
        final reportId = (action.payload['reportId'] ?? action.payload['id']) as String?;
        if (reportId != null && reportId.isNotEmpty) {
          final path = RouterPath.reportDetailWithId(reportId);
          debugPrint('[NotificationRouter] Navigating to $path');
          GoRouter.of(ctx).push(path);
        } else {
          debugPrint('[NotificationRouter] Missing reportId in payload');
        }
        break;
      case 'NEWS':
      case 'NEWS_DETAIL':
        final newsId = (action.payload['newsId'] ?? action.payload['id']) as String?;
        if (newsId != null && newsId.isNotEmpty) {
          final path = RouterPath.newsDetailWithId(newsId);
          debugPrint('[NotificationRouter] Navigating to $path');
          GoRouter.of(ctx).push(path);
        } else {
          debugPrint('[NotificationRouter] Missing newsId in payload');
        }
        break;
      case 'CHAT':
      case 'CHAT_DETAIL':
        final conversationId = (action.payload['conversationId'] ?? action.payload['id']) as String?;
        if (conversationId != null && conversationId.isNotEmpty) {
          final path = RouterPath.chatDetailWithId(conversationId);
          debugPrint('[NotificationRouter] Navigating to chat detail: $path');
          GoRouter.of(ctx).push(path);
        } else {
          final path = RouterPath.conversations;
          debugPrint('[NotificationRouter] Navigating to conversations list: $path');
          GoRouter.of(ctx).push(path);
        }
        break;
      case 'ACCOUNT_LOCK_REQUEST':
        final requestId = (action.payload['requestId'] ?? action.payload['id']) as String?;
        final path = RouterPath.adminBoardLockRequests(requestId);
        debugPrint('[NotificationRouter] Navigating to $path');
        GoRouter.of(ctx).push(path);
        break;
      case 'SOS_ALERT':
        final sosId = (action.payload['sosId'] ?? action.payload['id'])?.toString();
        final event = action.payload['event']?.toString().toUpperCase() ?? '';
        final userTapped = action.payload['_userTapped'] == true;
        final fromInbox = action.payload['_fromNotificationInbox'] == true ||
            action.payload['surfaceIncoming'] == false;
        if (sosId != null && sosId.isNotEmpty) {
          if (!fromInbox && event == 'STARTED') {
            if (adminSosAlertService.activeAlertSosId == sosId) {
              break;
            }
            final alert = SosIncomingAlertPayload.tryParseActionData({
              'type': 'SOS_ALERT',
              'payload': action.payload,
            });
            if (alert != null && adminSosAlertService.claimAlertSurface(sosId)) {
              adminSosAlertService.setEmergencyLockscreenFlags(true);
              GoRouter.of(ctx).push(
                RouterPath.sosIncomingWithId(sosId),
                extra: alert,
              );
              break;
            }
            if (!userTapped) {
              // Đã mở màn cảnh báo cho tín hiệu SOS này rồi — bỏ qua sự kiện trùng (WS + FCM)
              break;
            }
          }
          GoRouter.of(ctx).push(RouterPath.sosDetailWithId(sosId));
        } else {
          GoRouter.of(ctx).push(RouterPath.sosCenter);
        }
        break;
      // Add other feature cases here, e.g. INVOICE_DETAIL, CHAT_MESSAGE
      default:
        debugPrint('[NotificationRouter] Unhandled action type: ${action.type}');
    }
  }
}

