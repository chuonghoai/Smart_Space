import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:mobile_shared/core/api/api_response.dart';
import 'package:mobile_shared/core/theme/app_theme.dart';
import 'package:smartspace_client/features/reports/models/report_dto.dart';
import 'package:smartspace_client/features/reports/models/report_model.dart';
import 'package:smartspace_client/features/reports/services/report_background_upload_service.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/ui/components/report_upload_progress_banner.dart';
import 'package:smartspace_client/ui/mobile/reports/create_report_controller.dart';

class _RecordingImagePicker extends ImagePicker {
  double? lastMaxWidth;
  double? lastMaxHeight;
  int? lastImageQuality;
  int? lastLimit;
  bool usedMultiPick = false;
  List<XFile> multiResult = const [];
  XFile? singleResult;

  @override
  Future<List<XFile>> pickMultiImage({
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    int? limit,
    bool requestFullMetadata = true,
  }) async {
    usedMultiPick = true;
    lastMaxWidth = maxWidth;
    lastMaxHeight = maxHeight;
    lastImageQuality = imageQuality;
    lastLimit = limit;
    return multiResult;
  }

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) async {
    usedMultiPick = false;
    lastMaxWidth = maxWidth;
    lastMaxHeight = maxHeight;
    lastImageQuality = imageQuality;
    return singleResult;
  }
}

ReportDto _sampleDto() => ReportDto(
      title: 'Đèn hành lang hỏng',
      description: 'Đèn tầng 5 nhấp nháy liên tục',
      imageUrls: const [],
      latitude: 10.77,
      longitude: 106.70,
      isAnonymous: false,
      categoryId: 'cat-1',
    );

ReportModel _sampleReport() => ReportModel(
      id: 'rep-c3-1',
      title: 'Đèn hành lang hỏng',
      description: 'Đèn tầng 5 nhấp nháy liên tục',
      imageUrl: 'https://cdn.example.com/0.jpg',
      latitude: 10.77,
      longitude: 106.70,
      status: ReportStatus.pending,
      createdAt: DateTime(2026, 4, 1),
    );

Widget _wrapApp(
  Widget child, {
  Locale locale = const Locale('vi'),
  ThemeData? theme,
}) {
  return MaterialApp(
    theme: theme ?? AppTheme.lightTheme,
    locale: locale,
    supportedLocales: const [Locale('vi'), Locale('en')],
    localizationsDelegates: const [
      AppLocalizations.delegate,
      GlobalMaterialLocalizations.delegate,
      GlobalWidgetsLocalizations.delegate,
      GlobalCupertinoLocalizations.delegate,
    ],
    home: Scaffold(body: child),
  );
}

void main() {
  group('C3 Report image upload speed & progress', () {
    // Test Case ID: SMP-634
    // Description: uploadImagesConcurrently tải song song tối đa 3 ảnh, bảo toàn đúng thứ tự URL ban đầu và phát tiến trình tăng dần theo byte (C3).
    test('uploadImagesConcurrently bounds concurrency to 3, preserves order, and reports byte progress', () async {
      final images = List.generate(5, (i) => Uint8List.fromList([i, i + 1]));
      final completers = List.generate(5, (_) => Completer<String>());
      final progressCallbacks = <int, void Function(int, int)?>{};

      int inFlight = 0;
      int maxObservedConcurrency = 0;
      final recordedFractions = <double>[];

      final future = uploadImagesConcurrently(
        images: images,
        fileNameBuilder: (i) => 'img_$i.jpg',
        maxConcurrency: 3,
        uploadFn: (bytes, fileName, {onSendProgress}) {
          final index = int.parse(fileName.split('_')[1].split('.')[0]);
          inFlight++;
          if (inFlight > maxObservedConcurrency) {
            maxObservedConcurrency = inFlight;
          }
          progressCallbacks[index] = onSendProgress;
          return completers[index].future.whenComplete(() {
            inFlight--;
          });
        },
        onProgress: (fraction, _) => recordedFractions.add(fraction),
      );

      // Flush microtasks so initial 3 workers start
      await Future<void>.delayed(Duration.zero);
      expect(maxObservedConcurrency, 3);
      expect(inFlight, 3);

      // Emit partial byte progress on image 0 & 2
      progressCallbacks[0]?.call(50, 100);
      progressCallbacks[2]?.call(100, 100);

      // Complete out of order: 2 finishes before 0 and 1
      completers[2].complete('https://cdn.example.com/img_2.jpg');
      await Future<void>.delayed(Duration.zero);
      // Worker picked up image 3 -> still bounded at 3
      expect(maxObservedConcurrency, 3);

      completers[0].complete('https://cdn.example.com/img_0.jpg');
      completers[1].complete('https://cdn.example.com/img_1.jpg');
      await Future<void>.delayed(Duration.zero);

      completers[4].complete('https://cdn.example.com/img_4.jpg');
      completers[3].complete('https://cdn.example.com/img_3.jpg');

      final urls = await future;
      expect(maxObservedConcurrency, 3);
      expect(urls, [
        'https://cdn.example.com/img_0.jpg',
        'https://cdn.example.com/img_1.jpg',
        'https://cdn.example.com/img_2.jpg',
        'https://cdn.example.com/img_3.jpg',
        'https://cdn.example.com/img_4.jpg',
      ]);
      expect(recordedFractions, isNotEmpty);
      expect(recordedFractions.last, closeTo(1.0, 0.001));
      for (int i = 1; i < recordedFractions.length; i++) {
        expect(recordedFractions[i], greaterThanOrEqualTo(recordedFractions[i - 1]));
      }
    });

    // Test Case ID: SMP-635
    // Description: ReportUploadProgressBanner hiển thị thanh tiến trình thực tế theo byte, bộ đếm ảnh và chuyển sang trạng thái thành công kèm nút Xem chi tiết (C3).
    testWidgets('ReportUploadProgressBanner displays live byte progress and transitions to success', (tester) async {
      final uploadCompleters = [Completer<String>(), Completer<String>()];
      final sendCallbacks = <int, void Function(int, int)?>{};
      final createCompleter = Completer<ApiResponse<ReportModel>>();
      String? viewedReportId;

      final service = ReportBackgroundUploadService(
        l10nOverride: lookupAppLocalizations(const Locale('vi')),
        cancelNotificationFn: () async {},
        showNotificationFn: (_, _, _, _, {bool showProgress = true, String? payload}) async {},
        uploadMediaFn: (bytes, fileName, {onSendProgress}) {
          final index = int.parse(fileName.split('_')[2].split('.')[0]);
          sendCallbacks[index] = onSendProgress;
          return uploadCompleters[index].future;
        },
        createReportFn: (_) => createCompleter.future,
      );

      await tester.pumpWidget(
        _wrapApp(
          ReportUploadProgressBanner(
            service: service,
            onViewReport: (id) => viewedReportId = id,
          ),
        ),
      );

      // Idle: hidden
      expect(find.byKey(ReportUploadProgressBanner.bannerKey), findsNothing);

      // Start upload of 2 images
      final uploadFuture = service.startUploadAndCreateReport(
        _sampleDto(),
        [Uint8List.fromList([1, 2]), Uint8List.fromList([3, 4])],
      );
      await tester.pump();

      expect(find.byKey(ReportUploadProgressBanner.bannerKey), findsOneWidget);
      expect(find.text('Đang gửi phản ánh sự cố'), findsOneWidget);
      expect(find.text('Đã tải 0/2 ảnh'), findsOneWidget);
      expect(find.byKey(ReportUploadProgressBanner.progressBarKey), findsOneWidget);

      // Halfway on image 0 + complete image 1 -> progress advances determinately
      sendCallbacks[0]?.call(50, 100);
      uploadCompleters[1].complete('https://cdn.example.com/1.jpg');
      await tester.pump();

      final barMid = tester.widget<LinearProgressIndicator>(
        find.byKey(ReportUploadProgressBanner.progressBarKey),
      );
      expect(barMid.value, isNotNull);
      expect(barMid.value!, greaterThan(0.5));
      expect(find.text('Đã tải 1/2 ảnh'), findsOneWidget);

      // Finish image 0 -> transitions to creatingReport
      uploadCompleters[0].complete('https://cdn.example.com/0.jpg');
      await tester.pump();
      await tester.pump();

      expect(service.phase, ReportUploadPhase.creatingReport);
      expect(find.text('Đang tạo phản ánh...'), findsOneWidget);

      // Complete createReport -> transitions to success with View Detail CTA
      createCompleter.complete(
        ApiResponse<ReportModel>(
          success: true,
          message: 'OK',
          data: _sampleReport(),
        ),
      );
      await uploadFuture;
      await tester.pump();

      expect(service.phase, ReportUploadPhase.success);
      expect(find.text('Tạo phản ánh thành công!'), findsOneWidget);
      expect(find.byKey(ReportUploadProgressBanner.viewDetailButtonKey), findsOneWidget);

      await tester.tap(find.byKey(ReportUploadProgressBanner.viewDetailButtonKey));
      await tester.pump();

      expect(viewedReportId, 'rep-c3-1');
      expect(find.byKey(ReportUploadProgressBanner.bannerKey), findsNothing);
    });

    // Test Case ID: SMP-636
    // Description: Xử lý lỗi tải ảnh hiển thị banner lỗi có thể đóng và CreateReportController nén ảnh + chọn nhiều ảnh giới hạn 10 tấm (C3).
    testWidgets('Upload error is shown and dismissible; CreateReportController compresses & caps picked images', (tester) async {
      final service = ReportBackgroundUploadService(
        l10nOverride: lookupAppLocalizations(const Locale('vi')),
        cancelNotificationFn: () async {},
        showNotificationFn: (_, _, _, _, {bool showProgress = true, String? payload}) async {},
        uploadMediaFn: (_, _, {onSendProgress}) async {
          throw Exception('Network timeout');
        },
      );

      final fakePicker = _RecordingImagePicker()
        ..multiResult = List.generate(
          4,
          (i) => XFile.fromData(Uint8List.fromList([i, i + 10]), name: 'p$i.jpg'),
        );
      final controller = CreateReportController(
        imagePicker: fakePicker,
        uploadService: service,
        autoLoadLocation: false,
      );
      addTearDown(controller.dispose);

      late BuildContext capturedContext;
      await tester.pumpWidget(
        _wrapApp(
          Builder(
            builder: (context) {
              capturedContext = context;
              return ReportUploadProgressBanner(service: service);
            },
          ),
        ),
      );

      // Test gallery multi-pick applies resize & compression parameters
      await controller.pickImage(ImageSource.gallery, capturedContext);
      expect(fakePicker.usedMultiPick, isTrue);
      expect(fakePicker.lastMaxWidth, CreateReportController.imageMaxDimension);
      expect(fakePicker.lastMaxHeight, CreateReportController.imageMaxDimension);
      expect(fakePicker.lastImageQuality, CreateReportController.imageUploadQuality);
      expect(fakePicker.lastLimit, CreateReportController.maxImages);
      expect(controller.images.length, 4);

      // Test upload failure surfaces in banner and resets cleanly on dismiss
      await service.startUploadAndCreateReport(
        _sampleDto(),
        [Uint8List.fromList([9, 9])],
      );
      await tester.pump();

      expect(service.phase, ReportUploadPhase.error);
      expect(service.isUploading, isFalse);
      expect(find.text('Gửi phản ánh thất bại'), findsOneWidget);
      expect(find.byKey(ReportUploadProgressBanner.dismissButtonKey), findsOneWidget);

      await tester.tap(find.byKey(ReportUploadProgressBanner.dismissButtonKey));
      await tester.pump();

      expect(service.phase, ReportUploadPhase.idle);
      expect(find.byKey(ReportUploadProgressBanner.bannerKey), findsNothing);
    });

    // Test Case ID: SMP-637
    // Description: ReportUploadProgressBanner hiển thị ổn định trên Light Mode (VI) và Dark Mode (EN) không lỗi tương phản hay ngoại lệ (C3).
    testWidgets('ReportUploadProgressBanner renders cleanly in Light VI and Dark EN', (tester) async {
      for (final mode in [
        (
          theme: AppTheme.lightTheme,
          locale: const Locale('vi'),
          expectedTitle: 'Đang gửi phản ánh sự cố',
          expectedSummary: 'Đã tải 0/2 ảnh',
        ),
        (
          theme: AppTheme.darkTheme,
          locale: const Locale('en'),
          expectedTitle: 'Sending incident report',
          expectedSummary: '0/2 photos uploaded',
        ),
      ]) {
        final completer = Completer<String>();
        final service = ReportBackgroundUploadService(
          l10nOverride: lookupAppLocalizations(mode.locale),
          cancelNotificationFn: () async {},
          showNotificationFn: (_, _, _, _, {bool showProgress = true, String? payload}) async {},
          uploadMediaFn: (_, _, {onSendProgress}) => completer.future,
        );

        await tester.pumpWidget(
          _wrapApp(
            ReportUploadProgressBanner(service: service),
            locale: mode.locale,
            theme: mode.theme,
          ),
        );

        unawaited(
          service.startUploadAndCreateReport(
            _sampleDto(),
            [Uint8List.fromList([1]), Uint8List.fromList([2])],
          ),
        );
        await tester.pump();

        expect(find.text(mode.expectedTitle), findsOneWidget);
        expect(find.text(mode.expectedSummary), findsOneWidget);
        expect(find.byKey(ReportUploadProgressBanner.progressBarKey), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Complete pending future cleanly
        completer.completeError(Exception('done'));
        await tester.pump();
      }
    });
  });
}
