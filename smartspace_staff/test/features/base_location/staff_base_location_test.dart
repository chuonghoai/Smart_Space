import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/features/auth/repositories/auth_repo.dart';
import 'package:mobile_shared/features/auth/services/auth_service.dart';
import 'package:mobile_shared/mobile_shared.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:smartspace_staff/features/base_location/repositories/staff_base_location_repo.dart';
import 'package:smartspace_staff/features/base_location/services/staff_base_location_service.dart';
import 'package:smartspace_staff/features/chat/providers/conversations_provider.dart';
import 'package:smartspace_staff/features/notifications/models/notification_count_model.dart';
import 'package:smartspace_staff/features/notifications/providers/notification_provider.dart';
import 'package:smartspace_staff/features/notifications/repositories/notification_repo.dart';
import 'package:smartspace_staff/features/notifications/services/notification_service.dart';
import 'package:smartspace_staff/l10n/app_localizations.dart';
import 'package:smartspace_staff/routes/router_path.dart';
import 'package:smartspace_staff/ui/mobile/home/home_controller.dart';
import 'package:smartspace_staff/ui/mobile/home/home_screen.dart';
import 'package:smartspace_staff/ui/mobile/settings/base_location_controller.dart';
import 'package:smartspace_staff/ui/mobile/settings/base_location_screen.dart';

class _FakeBaseLocationRepo implements StaffBaseLocationRepo {
  ({
    double? baseLatitude,
    double? baseLongitude,
    String? baseAddress,
    bool clearBaseLocation,
  })? lastCall;
  int callCount = 0;
  bool shouldSucceed = true;
  String errorMessage = 'Update failed';

  @override
  Future<ApiResponse<UserModel>> updateBaseLocation({
    double? baseLatitude,
    double? baseLongitude,
    String? baseAddress,
    bool clearBaseLocation = false,
  }) async {
    callCount++;
    lastCall = (
      baseLatitude: baseLatitude,
      baseLongitude: baseLongitude,
      baseAddress: baseAddress,
      clearBaseLocation: clearBaseLocation,
    );
    if (!shouldSucceed) {
      return ApiResponse(success: false, message: errorMessage, data: null);
    }
    return ApiResponse(
      success: true,
      message: 'ok',
      data: UserModel(
        id: 'staff-1',
        email: 'staff@smartspace.vn',
        fullname: 'Nguyen Van Staff',
        avatarUrl: '',
        role: ERole.staff,
        baseLatitude: clearBaseLocation ? null : baseLatitude,
        baseLongitude: clearBaseLocation ? null : baseLongitude,
        baseAddress: clearBaseLocation ? null : baseAddress,
      ),
    );
  }
}

class _FakeAuthRepo implements AuthRepo {
  final UserModel? meUser;
  _FakeAuthRepo(this.meUser);

  @override
  Future<ApiResponse<UserModel>> getMe() async {
    return ApiResponse(success: meUser != null, message: '', data: meUser);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeLocationService extends LocationService {
  final Position? position;
  _FakeLocationService(this.position);

  @override
  Future<Position?> getCurrentPosition() async => position;
}

class _FakeNotificationRepo implements NotificationRepo {
  @override
  Future<ApiResponse<NotificationCountModel>> getUnreadCount() async {
    return ApiResponse(
      success: true,
      message: '',
      data: NotificationCountModel(notifNumber: 0),
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeChatRepository implements ChatRepository {
  @override
  Future<ApiResponse<List<ConversationModel>>> getConversations({
    String role = 'all',
    String? query,
    List<String>? positionIds,
    int page = 1,
    int size = 20,
  }) async {
    return ApiResponse(success: true, message: '', data: const []);
  }

  @override
  Future<ApiResponse<int>> getUnreadCount() async {
    return ApiResponse(success: true, message: '', data: 0);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

UserModel _staffUser({
  double? lat,
  double? lng,
  String? address,
}) {
  return UserModel(
    id: 'staff-1',
    email: 'staff@smartspace.vn',
    fullname: 'Nguyen Van Staff',
    avatarUrl: '',
    role: ERole.staff,
    baseLatitude: lat,
    baseLongitude: lng,
    baseAddress: address,
  );
}

Position _fakePosition(double lat, double lng) => Position(
      longitude: lng,
      latitude: lat,
      timestamp: DateTime(2026, 12, 10),
      accuracy: 5,
      altitude: 0,
      altitudeAccuracy: 0,
      heading: 0,
      headingAccuracy: 0,
      speed: 0,
      speedAccuracy: 0,
    );

void main() {
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
    await TokenStorage.init(AppScope.staff);
    dotenv.loadFromString(
      envString: 'PORT=8989\nGOOGLE_CLIENT_ID=\nMAPBOX_ACCESS_TOKEN=\n',
      isOptional: true,
    );
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    userStorageService.clear();
  });

  group('StaffBaseLocationService', () {
    // Test Case ID: SMP-553
    // Description: Cập nhật vị trí phụ trách thành công lưu lại hồ sơ người dùng; kỳ vọng: Gọi API cập nhật và lưu UserModel mới vào bộ nhớ.
    test('delegates update and persists UserModel on success', () async {
      final repo = _FakeBaseLocationRepo();
      final service = StaffBaseLocationService(repo: repo);

      final res = await service.updateBaseLocation(
        baseLatitude: 10.7769,
        baseLongitude: 106.7009,
        baseAddress: 'Quận 1, TP.HCM',
      );

      expect(res.success, isTrue);
      expect(repo.callCount, 1);
      expect(repo.lastCall?.baseLatitude, 10.7769);
      expect(repo.lastCall?.baseLongitude, 106.7009);
      expect(repo.lastCall?.baseAddress, 'Quận 1, TP.HCM');

      final stored = await userStorageService.getUser();
      expect(stored, isNotNull);
      expect(stored!.hasBaseLocation, isTrue);
      expect(stored.baseAddress, 'Quận 1, TP.HCM');
    });

    // Test Case ID: SMP-554
    // Description: Cập nhật thất bại không ghi đè hồ sơ đã lưu; kỳ vọng: Hồ sơ trong bộ nhớ giữ nguyên.
    test('does not overwrite cached user on failure', () async {
      final initial = _staffUser();
      await userStorageService.saveUser(initial);

      final repo = _FakeBaseLocationRepo()..shouldSucceed = false;
      final service = StaffBaseLocationService(repo: repo);

      final res = await service.updateBaseLocation(
        baseLatitude: 10.7769,
        baseLongitude: 106.7009,
      );

      expect(res.success, isFalse);
      final stored = await userStorageService.getUser();
      expect(stored?.hasBaseLocation, isFalse);
    });
  });

  group('MobileBaseLocationScreen', () {
    Future<void> pumpBaseLocationScreen(
      WidgetTester tester, {
      required _FakeBaseLocationRepo repo,
      required UserModel initialUser,
      Position? gpsPosition,
      ThemeMode themeMode = ThemeMode.light,
    }) async {
      await userStorageService.saveUser(initialUser);
      final service = StaffBaseLocationService(repo: repo);
      final controller = BaseLocationController(
        service: service,
        auth: AuthService(authRepo: _FakeAuthRepo(initialUser)),
        location: _FakeLocationService(gpsPosition),
      );

      final router = GoRouter(
        initialLocation: '/base-location',
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const Scaffold(body: Text('Root')),
          ),
          GoRoute(
            path: '/base-location',
            builder: (_, _) => MobileBaseLocationScreen(controller: controller),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            homeControllerProvider.overrideWith(
              (ref) => HomeController(
                ref,
                initialState: HomeState(user: initialUser),
                autoInit: false,
              ),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeMode,
            locale: const Locale('vi'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              SharedLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('vi'), Locale('en')],
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    // Test Case ID: SMP-555
    // Description: Form điền sẵn vị trí hiện có và báo lỗi khi nhập sai; kỳ vọng: Form hiển thị giá trị cũ; báo lỗi validate.
    testWidgets('prefills existing base location and validates invalid input',
        (tester) async {
      final repo = _FakeBaseLocationRepo();
      await pumpBaseLocationScreen(
        tester,
        repo: repo,
        initialUser: _staffUser(
          lat: 10.8231,
          lng: 106.6297,
          address: 'Trạm Thủ Đức',
        ),
      );

      expect(find.text('Trạm Thủ Đức'), findsOneWidget);
      expect(find.text('10.823100'), findsOneWidget);
      expect(find.text('106.629700'), findsOneWidget);

      // Invalid latitude should block API submission
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(1), '95.0');
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();

      expect(find.text('Vĩ độ phải nằm trong khoảng -90 đến 90'), findsOneWidget);
      expect(repo.callCount, 0);
    });

    // Test Case ID: SMP-556
    // Description: Lấy GPS hiện tại chỉ điền form, chưa gọi API đến khi xác nhận; kỳ vọng: Form được điền; API chỉ gọi sau khi bấm Xác nhận.
    testWidgets('Current GPS fills form locally without calling API until Confirm',
        (tester) async {
      final repo = _FakeBaseLocationRepo();
      await pumpBaseLocationScreen(
        tester,
        repo: repo,
        initialUser: _staffUser(),
        gpsPosition: _fakePosition(10.762622, 106.660172),
        themeMode: ThemeMode.dark,
      );

      await tester.tap(find.text('GPS hiện tại'));
      await tester.pumpAndSettle();

      expect(find.text('10.762622'), findsOneWidget);
      expect(find.text('106.660172'), findsOneWidget);
      expect(repo.callCount, 0);

      await tester.enterText(find.byType(TextFormField).first, 'Quận 10');
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();

      expect(repo.callCount, 1);
      expect(repo.lastCall?.baseLatitude, closeTo(10.762622, 1e-6));
      expect(repo.lastCall?.baseLongitude, closeTo(106.660172, 1e-6));
      expect(repo.lastCall?.baseAddress, 'Quận 10');
      expect(repo.lastCall?.clearBaseLocation, isFalse);
    });

    // Test Case ID: SMP-557
    // Description: Xóa vị trí làm trống form và gửi yêu cầu xóa; kỳ vọng: Các trường trống; gửi clearBaseLocation.
    testWidgets('Clear Location resets fields and submits clearBaseLocation',
        (tester) async {
      final repo = _FakeBaseLocationRepo();
      await pumpBaseLocationScreen(
        tester,
        repo: repo,
        initialUser: _staffUser(
          lat: 10.8231,
          lng: 106.6297,
          address: 'Trạm Thủ Đức',
        ),
      );

      await tester.tap(find.text('Xóa tọa độ'));
      await tester.pumpAndSettle();

      expect(find.text('Trạm Thủ Đức'), findsNothing);
      await tester.tap(find.text('Xác nhận'));
      await tester.pumpAndSettle();

      expect(repo.callCount, 1);
      expect(repo.lastCall?.clearBaseLocation, isTrue);
    });
  });

  group('MobileHomeScreen missing base location banner', () {
    Future<void> pumpHomeScreen(
      WidgetTester tester, {
      required UserModel user,
      ThemeMode themeMode = ThemeMode.light,
    }) async {
      final router = GoRouter(
        initialLocation: RouterPath.home,
        routes: [
          GoRoute(
            path: RouterPath.home,
            builder: (_, _) => const MobileHomeScreen(),
          ),
          GoRoute(
            path: RouterPath.baseLocation,
            builder: (_, _) => const Scaffold(
              body: Center(child: Text('BaseLocationTargetScreen')),
            ),
          ),
        ],
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            homeControllerProvider.overrideWith(
              (ref) => HomeController(
                ref,
                initialState: HomeState(user: user),
                autoInit: false,
              ),
            ),
            latestNewsProvider.overrideWith((ref) async => const <NewsModel>[]),
            notificationProvider.overrideWith(
              (ref) => NotificationNotifier(
                NotificationService(notificationRepo: _FakeNotificationRepo()),
              ),
            ),
            conversationsProvider.overrideWith(
              (ref) => ConversationsNotifier(repository: _FakeChatRepository()),
            ),
          ],
          child: MaterialApp.router(
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeMode,
            locale: const Locale('vi'),
            localizationsDelegates: const [
              AppLocalizations.delegate,
              SharedLocalizations.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            supportedLocales: const [Locale('vi'), Locale('en')],
            routerConfig: router,
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    // Test Case ID: SMP-558
    // Description: Hiện cảnh báo khi nhân viên chưa có vị trí phụ trách và chuyển trang khi chạm; kỳ vọng: Hiện banner cảnh báo; chạm thì mở màn cập nhật.
    testWidgets(
        'shows warning banner when staff has no base location and navigates on tap',
        (tester) async {
      await pumpHomeScreen(
        tester,
        user: _staffUser(),
        themeMode: ThemeMode.dark,
      );

      expect(find.text('Chưa có vị trí phụ trách'), findsOneWidget);
      expect(find.text('Bổ sung ngay'), findsOneWidget);

      await tester.tap(find.text('Chưa có vị trí phụ trách'));
      await tester.pumpAndSettle();

      expect(find.text('BaseLocationTargetScreen'), findsOneWidget);
    });

    // Test Case ID: SMP-559
    // Description: Ẩn cảnh báo khi nhân viên đã có vị trí phụ trách; kỳ vọng: Không hiện banner.
    testWidgets('hides warning banner when staff already has base location',
        (tester) async {
      await pumpHomeScreen(
        tester,
        user: _staffUser(lat: 10.7769, lng: 106.7009, address: 'Quận 1'),
      );

      expect(find.text('Chưa có vị trí phụ trách'), findsNothing);
    });
  });
}
