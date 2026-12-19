import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shared/mobile_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartspace_client/features/reports/models/report_category_model.dart';
import 'package:smartspace_client/features/reports/models/report_detail_model.dart';
import 'package:smartspace_client/features/reports/models/report_model.dart';
import 'package:smartspace_client/features/reports/providers/report_providers.dart';
import 'package:smartspace_client/features/reports/services/report_background_upload_service.dart';
import 'package:smartspace_client/features/reports/services/resident_address_storage.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/ui/mobile/reports/create_report_controller.dart';
import 'package:smartspace_client/ui/mobile/reports/create_report_screen.dart';
import 'package:smartspace_client/ui/mobile/settings/edit_profile_controller.dart';
import 'package:smartspace_client/ui/mobile/settings/edit_profile_screen.dart';

UserModel _makeUser({
  required String id,
  String? baseAddress,
}) {
  return UserModel(
    id: id,
    email: '$id@example.com',
    fullname: 'Cư dân $id',
    avatarUrl: '',
    role: ERole.client,
    baseAddress: baseAddress,
  );
}

ReportDetailModel _makeEditableReport({String? address}) {
  return ReportDetailModel(
    id: 'rep-edit-1',
    title: 'Vòi nước rò rỉ',
    description: 'Rò rỉ khu vực hành lang',
    imageUrls: const [],
    latitude: 10.77,
    longitude: 106.70,
    address: address,
    status: ReportStatus.pending,
    severity: EReportSeverity.low,
    createdAt: DateTime(2026, 4, 3),
    isAnonymous: false,
  );
}

Widget _buildCreateReportApp({
  required CreateReportController controller,
  ReportDetailModel? reportToEdit,
  Locale locale = const Locale('vi'),
  ThemeData? theme,
}) {
  return ProviderScope(
    overrides: [
      createReportControllerProvider.overrideWith((ref) => controller),
      reportCategoriesProvider.overrideWith(
        (ref) async => <ReportCategoryModel>[],
      ),
    ],
    child: MaterialApp(
      theme: theme ?? AppTheme.lightTheme,
      locale: locale,
      supportedLocales: const [Locale('vi'), Locale('en')],
      localizationsDelegates: const [
        AppLocalizations.delegate,
        SharedLocalizations.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: CreateReportScreen(reportToEdit: reportToEdit),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('C6 Resident apartment address prefill & suggestions', () {
    // Test Case ID: SMP-644
    // Description: ResidentAddressStorage ưu tiên địa chỉ mặc định đã lưu > UserModel.baseAddress > địa chỉ gần đây, tách biệt theo userId và giới hạn 3 địa chỉ gần đây không trùng (C6).
    test('ResidentAddressStorage enforces priority, per-user isolation, deduplication, and cap of 3', () async {
      final storage = ResidentAddressStorage();

      // 1. Falls back to profile baseAddress when no local override exists
      expect(
        await storage.resolvePreferredAddress(
          userId: 'u1',
          profileBaseAddress: 'Tòa A - Căn hộ 1205',
        ),
        'Tòa A - Căn hộ 1205',
      );

      // 2. Records recent addresses deduplicated case-insensitively and capped at 3
      await storage.recordSubmittedAddress('u1', 'Tòa B - 301');
      await storage.recordSubmittedAddress('u1', 'Tòa B - 302');
      await storage.recordSubmittedAddress('u1', 'Tòa B - 303');
      await storage.recordSubmittedAddress('u1', 'Tòa B - 304');
      await storage.recordSubmittedAddress('u1', 'tòa b - 302');

      final recents = await storage.getRecentAddresses('u1');
      expect(recents, ['tòa b - 302', 'Tòa B - 304', 'Tòa B - 303']);

      // 3. Explicit default override takes precedence over profile baseAddress
      await storage.saveDefaultAddress('u1', 'Tòa C - Căn hộ 908');
      expect(
        await storage.resolvePreferredAddress(
          userId: 'u1',
          profileBaseAddress: 'Tòa A - Căn hộ 1205',
        ),
        'Tòa C - Căn hộ 908',
      );

      // 4. Isolated per userId (u2 never sees u1's apartment address)
      expect(await storage.getDefaultAddress('u2'), isNull);
      expect(await storage.getRecentAddresses('u2'), isEmpty);
    });

    // Test Case ID: SMP-645
    // Description: CreateReportScreen tự động điền sẵn địa chỉ từ hồ sơ cư dân, hỗ trợ chọn nhanh bằng chip, xóa nhanh và lưu địa chỉ mới khi gửi phản ánh (C6).
    testWidgets('CreateReportScreen prefills profile address, supports suggestion chips, clear button, and persists on submit', (tester) async {
      final storage = ResidentAddressStorage();
      await storage.recordSubmittedAddress('u-prefill', 'Tòa B - Căn hộ 504');

      final uploadService = ReportBackgroundUploadService(
        l10nOverride: lookupAppLocalizations(const Locale('vi')),
        cancelNotificationFn: () async {},
        showNotificationFn: (_, _, _, _, {bool showProgress = true, String? payload}) async {},
        createReportFn: (dto) async => ApiResponse(
          success: true,
          message: 'OK',
          data: ReportModel(
            id: 'rep-c6-1',
            title: dto.title,
            description: dto.description,
            imageUrl: '',
            latitude: dto.latitude,
            longitude: dto.longitude,
            status: ReportStatus.pending,
            createdAt: DateTime(2026, 4, 3),
          ),
        ),
      );

      final controller = CreateReportController(
        uploadService: uploadService,
        addressStorage: storage,
        getUserFn: () async => _makeUser(
          id: 'u-prefill',
          baseAddress: 'Tòa A - Căn hộ 1205',
        ),
        autoLoadLocation: false,
        autoLoadAddress: true,
      );

      await tester.pumpWidget(_buildCreateReportApp(controller: controller));
      await tester.pumpAndSettle();

      // Auto-prefilled from profile baseAddress with localized helper
      expect(controller.addressController.text, 'Tòa A - Căn hộ 1205');
      expect(controller.isAddressPrefilled, isTrue);
      expect(
        find.text('Đã điền sẵn từ hồ sơ cư dân hoặc địa chỉ đã lưu'),
        findsOneWidget,
      );

      // Suggestion chips contain both profile address and recent address
      expect(find.widgetWithText(ChoiceChip, 'Tòa A - Căn hộ 1205'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Tòa B - Căn hộ 504'), findsOneWidget);

      // Tap recent chip -> updates field immediately
      final recentChip = find.widgetWithText(ChoiceChip, 'Tòa B - Căn hộ 504');
      await tester.ensureVisible(recentChip);
      await tester.tap(recentChip);
      await tester.pumpAndSettle();
      expect(controller.addressController.text, 'Tòa B - Căn hộ 504');

      // Tap clear button -> empties address field
      final clearBtn = find.byKey(const ValueKey('clear_report_address_button'));
      await tester.ensureVisible(clearBtn);
      await tester.tap(clearBtn);
      await tester.pumpAndSettle();
      expect(controller.addressController.text, isEmpty);

      // Enter a new apartment address and submit -> persisted as default
      controller.titleController.text = 'Hỏng khóa cửa';
      controller.descriptionController.text = 'Khóa từ không nhận thẻ';
      controller.addressController.text = 'Tòa D - Căn hộ 1502';
      final ctx = tester.element(find.byType(CreateReportScreen));
      controller.submit(ctx, requireCategory: false);
      await tester.pumpAndSettle();

      expect(await storage.getDefaultAddress('u-prefill'), 'Tòa D - Căn hộ 1502');
    });

    // Test Case ID: SMP-646
    // Description: Chế độ chỉnh sửa phản ánh giữ nguyên địa chỉ gốc của phản ánh, không bị ghi đè bởi địa chỉ mặc định của cư dân và ẩn chip/checkbox tạo mới (C6).
    testWidgets('Edit mode preserves original report address and never overwrites it with resident default', (tester) async {
      final storage = ResidentAddressStorage();
      await storage.saveDefaultAddress('u-edit', 'Tòa A - Căn hộ 1205');

      final controller = CreateReportController(
        addressStorage: storage,
        getUserFn: () async => _makeUser(
          id: 'u-edit',
          baseAddress: 'Tòa A - Căn hộ 1205',
        ),
        autoLoadLocation: false,
        autoLoadAddress: false,
      );
      final reportToEdit = _makeEditableReport(address: 'Sảnh hầm B2 - Khu vực xe máy');
      controller.initForEdit(reportToEdit);

      await tester.pumpWidget(
        _buildCreateReportApp(
          controller: controller,
          reportToEdit: reportToEdit,
        ),
      );
      // Even if loadResidentAddress runs asynchronously after initForEdit, address must NOT change
      await controller.loadResidentAddress();
      await tester.pumpAndSettle();

      expect(controller.addressController.text, 'Sảnh hầm B2 - Khu vực xe máy');
      expect(controller.isAddressPrefilled, isFalse);
      expect(find.byKey(const ValueKey('save_default_address_checkbox')), findsNothing);
      expect(find.byType(ChoiceChip), findsNothing);
    });

    // Test Case ID: SMP-647
    // Description: Vùng địa chỉ căn hộ trên CreateReportScreen và MobileEditProfileScreen hiển thị ổn định ở Light Mode (VI) và Dark Mode (EN) (C6).
    testWidgets('Address prefill UI on CreateReportScreen and MobileEditProfileScreen renders cleanly in Light VI and Dark EN', (tester) async {
      final storage = ResidentAddressStorage();
      await storage.saveDefaultAddress('u-theme', 'Tòa A - Căn hộ 1205');

      for (final mode in [
        (
          theme: AppTheme.lightTheme,
          locale: const Locale('vi'),
          saveDefaultLabel: 'Lưu làm địa chỉ căn hộ mặc định',
          profileAddressLabel: 'Địa chỉ căn hộ mặc định',
        ),
        (
          theme: AppTheme.darkTheme,
          locale: const Locale('en'),
          saveDefaultLabel: 'Save as default apartment address',
          profileAddressLabel: 'Default apartment address',
        ),
      ]) {
        final reportCtrl = CreateReportController(
          addressStorage: storage,
          getUserFn: () async => _makeUser(id: 'u-theme'),
          autoLoadLocation: false,
          autoLoadAddress: true,
        );

        await tester.pumpWidget(
          _buildCreateReportApp(
            controller: reportCtrl,
            theme: mode.theme,
            locale: mode.locale,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(mode.saveDefaultLabel), findsOneWidget);
        expect(find.widgetWithText(ChoiceChip, 'Tòa A - Căn hộ 1205'), findsOneWidget);
        expect(tester.takeException(), isNull);

        final profileCtrl = EditProfileController(
          addressStorage: storage,
          getUserFn: () async => _makeUser(id: 'u-theme'),
        );
        addTearDown(profileCtrl.dispose);

        await tester.pumpWidget(
          MaterialApp(
            theme: mode.theme,
            locale: mode.locale,
            supportedLocales: const [Locale('vi'), Locale('en')],
            localizationsDelegates: const [
              AppLocalizations.delegate,
              SharedLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            home: MobileEditProfileScreen(controller: profileCtrl),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text(mode.profileAddressLabel), findsOneWidget);
        expect(find.byKey(const ValueKey('edit_profile_default_address_field')), findsOneWidget);
        expect(profileCtrl.defaultApartmentAddress, 'Tòa A - Căn hộ 1205');
        expect(tester.takeException(), isNull);
      }
    });
  });
}
