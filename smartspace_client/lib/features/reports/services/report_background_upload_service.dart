import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:mobile_shared/mobile_shared.dart';
import 'package:smartspace_client/features/reports/models/report_dto.dart';
import 'package:smartspace_client/features/reports/models/report_model.dart';
import 'package:smartspace_client/features/reports/services/report_service.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';

/// Lifecycle phase of a background incident report upload.
enum ReportUploadPhase {
  idle,
  uploadingImages,
  creatingReport,
  success,
  error,
}

typedef ReportUploadMediaFn = Future<String> Function(
  Uint8List bytes,
  String fileName, {
  void Function(int sent, int total)? onSendProgress,
});

typedef ReportCreateFn = Future<ApiResponse<ReportModel>> Function(
  ReportDto dto,
);

typedef ReportNotificationShowFn = Future<void> Function(
  int progress,
  int maxProgress,
  String title,
  String body, {
  bool showProgress,
  String? payload,
});

typedef ReportNotificationCancelFn = Future<void> Function();

/// Uploads [images] concurrently using a bounded worker pool ([maxConcurrency]),
/// preserving original index order and reporting smooth byte-level progress.
Future<List<String>> uploadImagesConcurrently({
  required List<Uint8List> images,
  required String Function(int index) fileNameBuilder,
  ReportUploadMediaFn? uploadFn,
  int maxConcurrency = ReportBackgroundUploadService.maxConcurrentUploads,
  void Function(double overallFraction, int completedCount)? onProgress,
}) async {
  if (images.isEmpty) {
    onProgress?.call(1.0, 0);
    return const [];
  }

  final uploader = uploadFn ??
      (
        Uint8List bytes,
        String fileName, {
        void Function(int sent, int total)? onSendProgress,
      }) =>
          mediaUploadUtil.uploadMedia(
            bytes,
            fileName,
            onSendProgress: onSendProgress,
          );

  final results = List<String?>.filled(images.length, null);
  final perImageProgress = List<double>.filled(images.length, 0.0);
  int completed = 0;
  int nextIndex = 0;
  Object? firstError;
  StackTrace? firstStackTrace;

  void emitProgress() {
    if (onProgress == null) return;
    double sum = 0.0;
    for (final v in perImageProgress) {
      sum += v;
    }
    onProgress((sum / images.length).clamp(0.0, 1.0), completed);
  }

  Future<void> worker() async {
    while (firstError == null) {
      final index = nextIndex++;
      if (index >= images.length) break;

      try {
        final url = await uploader(
          images[index],
          fileNameBuilder(index),
          onSendProgress: (sent, total) {
            if (total <= 0) return;
            // Reserve the last 2% of each image for backend /media/confirm
            final frac = (sent / total).clamp(0.0, 0.98);
            if (frac > perImageProgress[index]) {
              perImageProgress[index] = frac;
              emitProgress();
            }
          },
        );
        results[index] = url;
        perImageProgress[index] = 1.0;
        completed++;
        emitProgress();
      } catch (e, st) {
        firstError ??= e;
        firstStackTrace ??= st;
        break;
      }
    }
  }

  final workerCount = math.min(math.max(1, maxConcurrency), images.length);
  await Future.wait(List.generate(workerCount, (_) => worker()));

  if (firstError != null) {
    Error.throwWithStackTrace(firstError!, firstStackTrace!);
  }

  return results.whereType<String>().where((u) => u.isNotEmpty).toList();
}

class ReportBackgroundUploadService extends ChangeNotifier {
  static const int maxConcurrentUploads = 3;
  static const double _imagesWeight = 0.90;

  final ReportUploadMediaFn? _uploadMediaFn;
  final ReportCreateFn? _createReportFn;
  final ReportNotificationShowFn? _showNotificationFn;
  final ReportNotificationCancelFn? _cancelNotificationFn;
  final AppLocalizations? _l10nOverride;

  ReportBackgroundUploadService({
    ReportUploadMediaFn? uploadMediaFn,
    ReportCreateFn? createReportFn,
    ReportNotificationShowFn? showNotificationFn,
    ReportNotificationCancelFn? cancelNotificationFn,
    AppLocalizations? l10nOverride,
  })  : _uploadMediaFn = uploadMediaFn,
        _createReportFn = createReportFn,
        _showNotificationFn = showNotificationFn,
        _cancelNotificationFn = cancelNotificationFn,
        _l10nOverride = l10nOverride;

  // Use the shared plugin instance from FirebaseService to avoid overwriting
  // its onDidReceiveNotificationResponse handler on re-initialization.
  FlutterLocalNotificationsPlugin get _plugin =>
      FirebaseService.localNotificationsPlugin;

  ReportUploadPhase _phase = ReportUploadPhase.idle;
  ReportUploadPhase get phase => _phase;

  bool get isUploading =>
      _phase == ReportUploadPhase.uploadingImages ||
      _phase == ReportUploadPhase.creatingReport;

  bool get hasBanner => _phase != ReportUploadPhase.idle;

  double _progress = 0.0;
  double get progress => _progress;

  int _totalSteps = 0;
  int _completedImages = 0;
  String _statusMessage = '';
  String? _errorMessage;

  int get totalSteps => _totalSteps;
  int get completedImages => _completedImages;
  int get currentStep => _completedImages;
  String get statusMessage => _statusMessage;
  String? get errorMessage => _errorMessage;

  ReportModel? _lastUploadedReport;
  ReportModel? get lastUploadedReport => _lastUploadedReport;

  void dismissBanner() {
    if (isUploading) return;
    _phase = ReportUploadPhase.idle;
    _progress = 0.0;
    _totalSteps = 0;
    _completedImages = 0;
    _statusMessage = '';
    _errorMessage = null;
    _lastUploadedReport = null;
    notifyListeners();
  }

  Future<void> _cancelNotification() async {
    if (_cancelNotificationFn != null) {
      await _cancelNotificationFn();
      return;
    }
    try {
      await _plugin.cancel(id: 0);
    } catch (_) {
      // Ignore notification plugin unavailability in headless environments.
    }
  }

  Future<void> _showNotification(
    int progress,
    int maxProgress,
    String title,
    String body, {
    bool showProgress = true,
    String? payload,
  }) async {
    if (_showNotificationFn != null) {
      await _showNotificationFn(
        progress,
        maxProgress,
        title,
        body,
        showProgress: showProgress,
        payload: payload,
      );
      return;
    }
    try {
      final AndroidNotificationDetails androidPlatformChannelSpecifics =
          AndroidNotificationDetails(
        'upload_channel_id',
        'Upload Progress',
        channelDescription: 'Shows progress for report uploads',
        importance: Importance.max,
        priority: Priority.high,
        showProgress: showProgress,
        maxProgress: maxProgress,
        progress: progress,
        onlyAlertOnce: true,
        enableVibration: false,
      );
      final NotificationDetails platformChannelSpecifics = NotificationDetails(
        android: androidPlatformChannelSpecifics,
        iOS: const DarwinNotificationDetails(),
      );
      await _plugin.show(
        id: 0,
        title: title,
        body: body,
        notificationDetails: platformChannelSpecifics,
        payload: payload,
      );
    } catch (_) {
      // Ignore notification plugin unavailability in headless environments.
    }
  }

  Future<void> startUploadAndCreateReport(
    ReportDto dto,
    List<Uint8List> images, {
    Function(ReportModel)? onSuccess,
  }) async {
    if (isUploading) return;

    await _cancelNotification();

    final l10n = _l10nOverride ??
        lookupAppLocalizations(ui.PlatformDispatcher.instance.locale);

    final imagesSnapshot = List<Uint8List>.from(images);
    _lastUploadedReport = null;
    _errorMessage = null;
    _totalSteps = imagesSnapshot.length;
    _completedImages = 0;
    _phase = imagesSnapshot.isNotEmpty
        ? ReportUploadPhase.uploadingImages
        : ReportUploadPhase.creatingReport;
    _progress = imagesSnapshot.isNotEmpty ? 0.0 : 0.5;
    _statusMessage = imagesSnapshot.isNotEmpty
        ? l10n.uploadingImageProgress(0, imagesSnapshot.length)
        : l10n.creatingReportSystem;
    notifyListeners();

    int lastNotifiedPercent = -1;

    try {
      List<String> uploadedUrls = const [];

      if (imagesSnapshot.isNotEmpty) {
        await _showNotification(
          0,
          100,
          l10n.uploadingImage,
          l10n.imageProgress(0, imagesSnapshot.length),
        );
        lastNotifiedPercent = 0;

        uploadedUrls = await uploadImagesConcurrently(
          images: imagesSnapshot,
          fileNameBuilder: (i) => 'report_img_$i.jpg',
          uploadFn: _uploadMediaFn,
          maxConcurrency: maxConcurrentUploads,
          onProgress: (overallFraction, completedCount) {
            final nextProgress = (overallFraction * _imagesWeight).clamp(0.0, _imagesWeight);
            final changedCount = completedCount != _completedImages;
            final percent = (nextProgress * 100).round();

            _completedImages = completedCount;
            if (nextProgress > _progress) {
              _progress = nextProgress;
            }
            _statusMessage = l10n.uploadingImageProgress(
              _completedImages,
              _totalSteps,
            );
            notifyListeners();

            if (changedCount || percent - lastNotifiedPercent >= 10) {
              lastNotifiedPercent = percent;
              _showNotification(
                percent,
                100,
                l10n.uploadingImage,
                l10n.imageProgress(_completedImages, _totalSteps),
              );
            }
          },
        );
      }

      _phase = ReportUploadPhase.creatingReport;
      _completedImages = _totalSteps;
      _progress = math.max(_progress, 0.92);
      _statusMessage = l10n.creatingReportSystem;
      notifyListeners();

      await _showNotification(
        95,
        100,
        l10n.almostDone,
        l10n.creatingReportOnSystem,
      );

      final updatedDto = dto.copyWith(imageUrls: uploadedUrls);
      final response = _createReportFn != null
          ? await _createReportFn(updatedDto)
          : await reportService.createReport(updatedDto);

      if (response.success && response.data != null) {
        _lastUploadedReport = response.data;
        _phase = ReportUploadPhase.success;
        _progress = 1.0;
        _statusMessage = l10n.createReportSuccess;
        _errorMessage = null;
        notifyListeners();

        final actionData = {
          'type': 'REPORT_DETAIL',
          'payload': {'reportId': response.data!.id},
        };

        await _showNotification(
          0,
          0,
          l10n.success,
          l10n.reportRecorded,
          showProgress: false,
          payload: jsonEncode(actionData),
        );
        if (onSuccess != null) {
          onSuccess(response.data!);
        }
        scaffoldMessengerKey.currentState?.hideCurrentSnackBar();
      } else {
        final msg = response.message.isNotEmpty
            ? response.message
            : l10n.genericError;
        _phase = ReportUploadPhase.error;
        _errorMessage = msg;
        _statusMessage = l10n.errorString(msg);
        notifyListeners();

        await _showNotification(
          0,
          0,
          l10n.errorPrefix,
          l10n.cannotCreateReportError(msg),
          showProgress: false,
        );
      }
    } catch (e) {
      final msg = e.toString();
      _phase = ReportUploadPhase.error;
      _errorMessage = msg;
      _statusMessage = l10n.errorString(msg);
      notifyListeners();

      await _showNotification(
        0,
        0,
        l10n.errorPrefix,
        l10n.errorOccurredSendingReport(msg),
        showProgress: false,
      );
    }
  }
}

final reportBackgroundUploadService = ReportBackgroundUploadService();
