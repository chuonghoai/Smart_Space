import 'dart:async';
import 'dart:convert';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:mobile_shared/core/notification/firebase_service.dart';
import 'package:mobile_shared/features/call/services/call_ringtone_service.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartspace_admin/firebase_options.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';

const String kAdminSosChannelId = 'smartspace_admin_sos_urgent';
const String kAdminSosChannelName = 'Emergency SOS Alerts';
const String _kPendingSosPrefsKey = 'admin_pending_sos_alert_v1';
const String _kPendingSosTsPrefsKey = 'admin_pending_sos_alert_ts_v1';

int _sosNotificationId(String sosId) => (sosId.hashCode & 0x7fffffff) | 0x10000;

/// Dữ liệu hiển thị tức thì cho màn hình cảnh báo SOS cỡ lớn (R9/R10)
/// trước khi API chi tiết tải xong.
class SosIncomingAlertPayload {
  final String sosId;
  final String userId;
  final String userName;
  final String? userAvatarUrl;
  final String? userPhone;
  final double latitude;
  final double longitude;
  final String? message;
  final DateTime? createdAt;
  final String? title;
  final String? body;

  const SosIncomingAlertPayload({
    required this.sosId,
    required this.userId,
    required this.userName,
    this.userAvatarUrl,
    this.userPhone,
    required this.latitude,
    required this.longitude,
    this.message,
    this.createdAt,
    this.title,
    this.body,
  });

  factory SosIncomingAlertPayload.fromSosModel(SosAlertModel sos) {
    return SosIncomingAlertPayload(
      sosId: sos.id,
      userId: sos.user.id,
      userName: sos.user.fullName,
      userAvatarUrl: sos.user.avatarUrl,
      userPhone: sos.user.phone,
      latitude: sos.latitude,
      longitude: sos.longitude,
      message: sos.message,
      createdAt: sos.createdAt,
    );
  }

  SosAlertModel toPreviewAlertModel() {
    return SosAlertModel(
      id: sosId,
      status: ESosStatus.active,
      user: SosUserModel(
        id: userId,
        fullName: userName,
        avatarUrl: userAvatarUrl,
        phone: userPhone,
      ),
      latitude: latitude,
      longitude: longitude,
      message: message,
      createdAt: createdAt ?? DateTime.now(),
      lastLocationAt: createdAt ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toPayloadJson() => {
        'sosId': sosId,
        'event': 'STARTED',
        'userId': userId,
        'userName': userName,
        'userAvatarUrl': userAvatarUrl,
        'userPhone': userPhone,
        'latitude': latitude,
        'longitude': longitude,
        'message': message,
        'createdAt': createdAt?.toIso8601String(),
        if (title != null) 'title': title,
        if (body != null) 'body': body,
      };

  Map<String, dynamic> toFcmActionData() => {
        'type': 'SOS_ALERT',
        'payload': jsonEncode(toPayloadJson()),
      };

  static SosIncomingAlertPayload? tryParseActionData(Map<String, dynamic> data) {
    final type = data['type']?.toString() ?? '';
    if (type != 'SOS_ALERT') return null;

    Map<String, dynamic> payload = const {};
    final rawPayload = data['payload'];
    if (rawPayload is Map<String, dynamic>) {
      payload = rawPayload;
    } else if (rawPayload is String && rawPayload.isNotEmpty) {
      try {
        final decoded = jsonDecode(rawPayload);
        if (decoded is Map<String, dynamic>) payload = decoded;
      } catch (_) {}
    }

    final event = payload['event']?.toString().toUpperCase() ?? '';
    // Chỉ bật màn cảnh báo cỡ lớn cho tín hiệu SOS mới (STARTED)
    if (event.isNotEmpty && event != 'STARTED') return null;

    final sosId = (payload['sosId'] ?? payload['id'] ?? data['sosId'])?.toString() ?? '';
    if (sosId.isEmpty) return null;

    return SosIncomingAlertPayload(
      sosId: sosId,
      userId: payload['userId']?.toString() ?? '',
      userName: payload['userName']?.toString() ?? '',
      userAvatarUrl: payload['userAvatarUrl']?.toString(),
      userPhone: payload['userPhone']?.toString(),
      latitude: (payload['latitude'] as num?)?.toDouble() ??
          double.tryParse(payload['latitude']?.toString() ?? '') ??
          0,
      longitude: (payload['longitude'] as num?)?.toDouble() ??
          double.tryParse(payload['longitude']?.toString() ?? '') ??
          0,
      message: payload['message']?.toString(),
      createdAt: DateTime.tryParse(payload['createdAt']?.toString() ?? ''),
      title: payload['title']?.toString(),
      body: payload['body']?.toString(),
    );
  }
}

/// Background isolate handler riêng của Admin (opt-in qua `FirebaseService.initialize`).
/// Khi nhận FCM data-only `SOS_ALERT` (`event=STARTED`), lưu pending alert và hiển thị
/// Full-Screen Intent notification kênh khẩn cấp `smartspace_admin_sos_urgent`.
@pragma('vm:entry-point')
Future<void> adminSosBackgroundFcmHandler(RemoteMessage message) async {
  try {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  } catch (_) {
    try {
      await Firebase.initializeApp();
    } catch (_) {}
  }

  final alert = SosIncomingAlertPayload.tryParseActionData(message.data);
  if (alert == null) return;

  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_kPendingSosPrefsKey, jsonEncode(alert.toFcmActionData()));
    await prefs.setInt(_kPendingSosTsPrefsKey, DateTime.now().millisecondsSinceEpoch);
  } catch (e) {
    debugPrint('[AdminSosAlert] Background prefs save failed: $e');
  }

  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return;

  try {
    final plugin = FlutterLocalNotificationsPlugin();
    const initSettings = InitializationSettings(
      android: AndroidInitializationSettings('@mipmap/ic_launcher'),
    );
    await plugin.initialize(settings: initSettings);
    final androidImpl = plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    await androidImpl?.createNotificationChannel(
      const AndroidNotificationChannel(
        kAdminSosChannelId,
        kAdminSosChannelName,
        description: 'High-priority emergency SOS alerts for SmartSpace Admin',
        importance: Importance.max,
        playSound: true,
        enableVibration: true,
        audioAttributesUsage: AudioAttributesUsage.alarm,
      ),
    );

    final title = (alert.title != null && alert.title!.isNotEmpty)
        ? alert.title!
        : (message.notification?.title ?? 'SOS');
    final body = (alert.body != null && alert.body!.isNotEmpty)
        ? alert.body!
        : (message.notification?.body ?? alert.userName);

    await plugin.show(
      id: _sosNotificationId(alert.sosId),
      title: title,
      body: body,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          kAdminSosChannelId,
          kAdminSosChannelName,
          channelDescription: 'High-priority emergency SOS alerts for SmartSpace Admin',
          importance: Importance.max,
          priority: Priority.max,
          category: AndroidNotificationCategory.alarm,
          visibility: NotificationVisibility.public,
          fullScreenIntent: true,
          ongoing: false,
          autoCancel: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      ),
      payload: jsonEncode(alert.toFcmActionData()),
    );
  } catch (e) {
    debugPrint('[AdminSosAlert] Background FSI notification failed: $e');
  }
}

/// Quản lý kênh cảnh báo SOS khẩn cấp cho SmartSpace Admin (R9/R10):
/// - Tạo channel `smartspace_admin_sos_urgent` trên Android (không ghi đè callback của FirebaseService).
/// - Chống mở trùng màn hình cảnh báo giữa WebSocket `STARTED` và FCM `SOS_ALERT`.
/// - Cầu nối MethodChannel tới `MainActivity.kt` cho Full-Screen Intent & overlay wake-up.
class AdminSosAlertService {
  static const MethodChannel _channel = MethodChannel('smartspace_admin/sos_alert');

  final Set<String> _surfacedSosIds = <String>{};
  final Set<String> _backgroundSurfacedSosIds = <String>{};
  String? _activeAlertSosId;
  bool _initialized = false;
  bool _permissionPromptedThisSession = false;
  void Function(SosIncomingAlertPayload alert)? onNativeSosIntent;
  VoidCallback? onHomeReadyToCheckPending;

  String? get activeAlertSosId => _activeAlertSosId;

  void notifyHomeReady() {
    onHomeReadyToCheckPending?.call();
  }

  bool get _isAndroid => !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    if (!_isAndroid) return;

    try {
      final androidImpl = FirebaseService.localNotificationsPlugin
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      await androidImpl?.createNotificationChannel(
        const AndroidNotificationChannel(
          kAdminSosChannelId,
          kAdminSosChannelName,
          description: 'High-priority emergency SOS alerts for SmartSpace Admin',
          importance: Importance.max,
          playSound: true,
          enableVibration: true,
          audioAttributesUsage: AudioAttributesUsage.alarm,
        ),
      );
    } catch (e) {
      debugPrint('[AdminSosAlert] Channel setup error: $e');
    }

    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onSosIntent') {
        final raw = call.arguments as String?;
        if (raw != null && raw.isNotEmpty) {
          try {
            final decoded = jsonDecode(raw) as Map<String, dynamic>;
            final alert = SosIncomingAlertPayload.tryParseActionData(decoded);
            if (alert != null) {
              onNativeSosIntent?.call(alert);
            }
          } catch (_) {}
        }
      }
    });
  }

  /// Trả về `true` nếu chưa từng mở màn cảnh báo cho `sosId` này (dedup WS + FCM).
  bool claimAlertSurface(String sosId) {
    if (sosId.isEmpty) return false;
    if (_activeAlertSosId == sosId || _surfacedSosIds.contains(sosId)) {
      return false;
    }
    _activeAlertSosId = sosId;
    _surfacedSosIds.add(sosId);
    if (_surfacedSosIds.length > 50) {
      _surfacedSosIds.remove(_surfacedSosIds.first);
    }
    return true;
  }

  void markAlertDismissed(String sosId) {
    if (_activeAlertSosId == sosId) {
      _activeAlertSosId = null;
    }
    dismissNotification(sosId);
    setEmergencyLockscreenFlags(false);
  }

  Future<void> dismissNotification(String sosId) async {
    if (!_isAndroid || sosId.isEmpty) return;
    try {
      await FirebaseService.localNotificationsPlugin
          .cancel(id: _sosNotificationId(sosId));
    } catch (_) {}
  }

  Future<void> setEmergencyLockscreenFlags(bool enable) async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('setEmergencyLockscreenFlags', {'enable': enable});
    } catch (_) {}
  }

  /// Nếu app đang chạy ở nền trên Android (WS/FCM còn sống), gọi native wake-up + FSI notification.
  Future<void> surfaceFromBackground(SosIncomingAlertPayload alert) async {
    if (!_isAndroid || alert.sosId.isEmpty) return;
    if (!_backgroundSurfacedSosIds.add(alert.sosId)) return;
    if (_backgroundSurfacedSosIds.length > 50) {
      _backgroundSurfacedSosIds.remove(_backgroundSurfacedSosIds.first);
    }
    final rawAction = jsonEncode(alert.toFcmActionData());

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_kPendingSosPrefsKey, rawAction);
      await prefs.setInt(_kPendingSosTsPrefsKey, DateTime.now().millisecondsSinceEpoch);
    } catch (_) {}

    try {
      final canOverlay = await canDrawOverlays();
      if (canOverlay) {
        await _channel.invokeMethod('bringToFront', {'payload': rawAction});
      }
    } catch (_) {}

    try {
      await FirebaseService.localNotificationsPlugin.show(
        id: _sosNotificationId(alert.sosId),
        title: (alert.title != null && alert.title!.isNotEmpty) ? alert.title! : 'SOS',
        body: (alert.body != null && alert.body!.isNotEmpty) ? alert.body! : alert.userName,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            kAdminSosChannelId,
            kAdminSosChannelName,
            channelDescription: 'High-priority emergency SOS alerts for SmartSpace Admin',
            importance: Importance.max,
            priority: Priority.max,
            category: AndroidNotificationCategory.alarm,
            visibility: NotificationVisibility.public,
            fullScreenIntent: true,
            autoCancel: true,
            audioAttributesUsage: AudioAttributesUsage.alarm,
          ),
        ),
        payload: rawAction,
      );
    } catch (e) {
      debugPrint('[AdminSosAlert] Background FSI show error: $e');
    }
  }

  /// Đọc & xóa payload SOS chờ từ native intent hoặc SharedPreferences background handler.
  Future<SosIncomingAlertPayload?> consumePendingAlert() async {
    if (_isAndroid) {
      try {
        final nativeRaw =
            await _channel.invokeMethod<String>('consumePendingSosPayload');
        if (nativeRaw != null && nativeRaw.isNotEmpty) {
          final decoded = jsonDecode(nativeRaw) as Map<String, dynamic>;
          final alert = SosIncomingAlertPayload.tryParseActionData(decoded);
          if (alert != null) {
            await clearPendingPrefs();
            return alert;
          }
        }
      } catch (_) {}
    }

    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final raw = prefs.getString(_kPendingSosPrefsKey);
      final ts = prefs.getInt(_kPendingSosTsPrefsKey) ?? 0;
      if (raw == null || raw.isEmpty) return null;
      await clearPendingPrefs();

      // Chỉ mở tự động nếu tín hiệu mới trong vòng 5 phút
      final ageMs = DateTime.now().millisecondsSinceEpoch - ts;
      if (ageMs > const Duration(minutes: 5).inMilliseconds) return null;

      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return SosIncomingAlertPayload.tryParseActionData(decoded);
    } catch (_) {
      return null;
    }
  }

  Future<void> clearPendingPrefs() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_kPendingSosPrefsKey);
      await prefs.remove(_kPendingSosTsPrefsKey);
    } catch (_) {}
  }

  /// Dọn toàn bộ trạng thái cảnh báo SOS khi Admin đăng xuất.
  Future<void> resetOnLogout() async {
    final activeId = _activeAlertSosId;
    _activeAlertSosId = null;
    _surfacedSosIds.clear();
    _backgroundSurfacedSosIds.clear();
    _permissionPromptedThisSession = false;
    await clearPendingPrefs();
    try {
      await callRingtoneService.stopRinging();
    } catch (_) {}
    if (activeId != null && activeId.isNotEmpty) {
      await dismissNotification(activeId);
    }
    if (_isAndroid) {
      try {
        await FirebaseService.localNotificationsPlugin.cancelAll();
      } catch (_) {}
    }
    await setEmergencyLockscreenFlags(false);
  }

  Future<bool> canUseFullScreenIntent() async {
    if (!_isAndroid) return true;
    try {
      return (await _channel.invokeMethod<bool>('canUseFullScreenIntent')) ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<void> openFullScreenIntentSettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('openFullScreenIntentSettings');
    } catch (_) {}
  }

  Future<bool> canDrawOverlays() async {
    if (!_isAndroid) return false;
    try {
      return (await _channel.invokeMethod<bool>('canDrawOverlays')) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> openOverlaySettings() async {
    if (!_isAndroid) return;
    try {
      await _channel.invokeMethod('openOverlaySettings');
    } catch (_) {}
  }

  /// Nhắc một lần mỗi phiên trên Android 14+ nếu chưa cấp quyền Full-Screen Intent (không tạo màn Settings mới).
  Future<void> promptFullScreenPermissionIfNeeded(BuildContext context) async {
    if (!_isAndroid || _permissionPromptedThisSession) return;
    final granted = await canUseFullScreenIntent();
    if (granted || !context.mounted) return;
    _permissionPromptedThisSession = true;

    final l10n = AppLocalizations.of(context);
    if (l10n == null) return;

    await showDialog<void>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        icon: Icon(
          Icons.notification_important_outlined,
          color: Theme.of(dialogCtx).colorScheme.error,
        ),
        title: Text(l10n.sosFullScreenPermTitle),
        content: Text(l10n.sosFullScreenPermMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(dialogCtx).pop();
              openFullScreenIntentSettings();
            },
            child: Text(l10n.sosFullScreenPermAction),
          ),
        ],
      ),
    );
  }
}

final adminSosAlertService = AdminSosAlertService();
