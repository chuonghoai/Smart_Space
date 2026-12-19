import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_shared/core/api/api_response.dart';
import 'package:mobile_shared/core/theme/app_theme.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:smartspace_admin/features/sos/application/sos_admin_providers.dart';
import 'package:smartspace_admin/features/sos/data/sos_admin_repository.dart';
import 'package:smartspace_admin/features/sos/models/sos_statistics_model.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/ui/screen/sos/sos_center_screen.dart';
import 'package:smartspace_admin/ui/screen/sos/sos_detail_screen.dart';
import 'package:smartspace_admin/ui/screen/sos/sos_widgets.dart';

SosAlertModel _closedUnverifiedSos({
  String id = 'sos-10',
  List<SosLocationPointModel> track = const [],
}) {
  return SosAlertModel(
    id: id,
    status: ESosStatus.resolved,
    resolution: ESosResolution.safeByUser,
    verificationStatus: ESosVerificationStatus.unverified,
    user: const SosUserModel(id: 'u-1', fullName: 'Trần Thị C'),
    latitude: 10.85,
    longitude: 106.77,
    createdAt: DateTime(2026, 12, 19, 9, 0),
    resolvedAt: DateTime(2026, 12, 19, 9, 15),
    track: track,
  );
}

class _FakeSosDetailNotifier extends SosDetailNotifier {
  final SosAlertModel sos;
  _FakeSosDetailNotifier(this.sos);

  @override
  Future<SosAlertModel> build(String arg) async => sos;
}

class _FakeSosListNotifier extends SosListNotifier {
  final List<SosAlertModel> initialItems;
  _FakeSosListNotifier(super.filter, [this.initialItems = const []]);

  @override
  Future<void> refresh() async {
    state = SosListState(
      items: initialItems,
      currentPage: 1,
      totalPages: 1,
      totalElements: initialItems.length,
      isLoading: false,
    );
  }
}

class _FakeSosAdminRepository extends SosAdminRepository {
  final ApiResponse<SosAlertModel> verifyResponse;
  _FakeSosAdminRepository(this.verifyResponse);

  @override
  Future<ApiResponse<SosAlertModel>> verify(
    String id, {
    required bool falseAlarm,
    String? note,
  }) async {
    return verifyResponse;
  }

  @override
  Future<ApiResponse<SosCountsModel>> counts() async {
    return ApiResponse(success: true, message: 'ok', data: const SosCountsModel());
  }
}

void main() {
  // Test Case ID: SMP-598
  // Description: SosDetailScreen hiển thị hướng dẫn bước xác minh SOS (tiêu đề và 3 ý) ổn định ở cả Light Mode và Dark Mode khi SOS chưa được xác minh.
  testWidgets('SosDetailScreen renders verification guide bullets in Light and Dark mode', (tester) async {
    final sos = _closedUnverifiedSos();
    await tester.binding.setSurfaceSize(const Size(900, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            sosDetailProvider.overrideWith(() => _FakeSosDetailNotifier(sos)),
            currentAdminIdProvider.overrideWith((ref) async => 'admin-1'),
            sosCountsProvider.overrideWith((ref) async => const SosCountsModel()),
          ],
          child: MaterialApp(
            theme: theme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('vi'),
            home: const SosDetailScreen(sosId: 'sos-10'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Bước xác minh SOS là gì?'), findsOneWidget);
      expect(
        find.text('Xác nhận tín hiệu SOS đã kết thúc là sự cố thật hay báo nhầm.'),
        findsOneWidget,
      );
      expect(
        find.text('Tín hiệu báo nhầm được thống kê để theo dõi và cảnh cáo tái phạm.'),
        findsOneWidget,
      );
      expect(
        find.text('Ghi chú là tùy chọn — cần chọn 1 phân loại để lưu xác minh.'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }
  });

  // Test Case ID: SMP-599
  // Description: Hộp thoại xác minh SOS hiện gợi ý chọn phân loại khi nút lưu bị khóa, ẩn gợi ý và bật nút lưu sau khi chọn.
  testWidgets('SosVerificationDialog shows required hint until classification is selected', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('vi'),
        home: Scaffold(
          body: Builder(
            builder: (context) => ElevatedButton(
              onPressed: () => showSosVerificationDialog(
                context,
                senderName: 'Trần Thị C',
                isSupplement: true,
              ),
              child: const Text('OPEN_DIALOG'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('OPEN_DIALOG'));
    await tester.pumpAndSettle();

    expect(find.text('Chọn 1 phân loại ở trên để bật nút lưu.'), findsOneWidget);
    final disabledBtn = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Lưu xác minh'),
    );
    expect(disabledBtn.onPressed, isNull);

    await tester.tap(find.text('SOS đã được xử lý'));
    await tester.pumpAndSettle();

    expect(find.text('Chọn 1 phân loại ở trên để bật nút lưu.'), findsNothing);
    final enabledBtn = tester.widget<FilledButton>(
      find.widgetWithText(FilledButton, 'Lưu xác minh'),
    );
    expect(enabledBtn.onPressed, isNotNull);
  });

  // Test Case ID: SMP-600
  // Description: SosCenterScreen khi mở tab Lịch sử với bộ lọc Chưa xác minh sẽ hiển thị banner giải thích sosHistoryUnverifiedHint.
  testWidgets('SosCenterScreen shows unverified explanation banner when unverifiedOnly is true', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1200, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sosCountsProvider.overrideWith((ref) async => const SosCountsModel()),
          sosListProvider.overrideWith(
            (ref, filter) => _FakeSosListNotifier(filter),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('vi'),
          home: const SosCenterScreen(
            initialTab: 'resolved',
            initialUnverifiedOnly: true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(
        'Các tín hiệu SOS này đã đóng nhưng chưa được phân loại. Nhấn "Bổ sung xác minh" để ghi nhận SOS thật hoặc báo nhầm.',
      ),
      findsOneWidget,
    );
  });

  // Test Case ID: SMP-601
  // Description: SosAdminActions.verify cập nhật đồng bộ chi tiết SOS (giữ track cũ), xóa khỏi danh sách chưa xác minh và cập nhật tại chỗ danh sách đã kết thúc.
  test('SosAdminActions.verify updates detail and lists synchronously preserving track', () async {
    final trackPoint = SosLocationPointModel(
      latitude: 10.851,
      longitude: 106.771,
      recordedAt: DateTime(2026, 12, 19, 9, 5),
    );
    final unverified = _closedUnverifiedSos(id: 'sos-10', track: [trackPoint]);
    final verified = SosAlertModel(
      id: 'sos-10',
      status: ESosStatus.resolved,
      resolution: ESosResolution.safeByUser,
      verificationStatus: ESosVerificationStatus.realSos,
      verificationNote: 'Đã xác nhận',
      verifiedAt: DateTime(2026, 12, 19, 9, 20),
      user: unverified.user,
      latitude: unverified.latitude,
      longitude: unverified.longitude,
      createdAt: unverified.createdAt,
      resolvedAt: unverified.resolvedAt,
      track: const [],
    );

    final container = ProviderContainer(
      overrides: [
        sosAdminRepositoryProvider.overrideWithValue(
          _FakeSosAdminRepository(
            ApiResponse(success: true, message: 'ok', data: verified),
          ),
        ),
        sosDetailProvider.overrideWith(() => _FakeSosDetailNotifier(unverified)),
        sosListProvider.overrideWith(
          (ref, filter) => _FakeSosListNotifier(filter, [unverified]),
        ),
        sosCountsProvider.overrideWith((ref) async => const SosCountsModel()),
      ],
    );
    addTearDown(container.dispose);

    // Prime providers so they are mounted
    await container.read(sosDetailProvider('sos-10').future);
    container.read(sosListProvider(SosFilter.unverified));
    container.read(sosListProvider(SosFilter.resolved));

    final err = await container.read(sosAdminActionsProvider).verify(
          'sos-10',
          falseAlarm: false,
          note: 'Đã xác nhận',
        );
    expect(err, isNull);

    final detailAfter = container.read(sosDetailProvider('sos-10')).valueOrNull!;
    expect(detailAfter.verificationStatus, ESosVerificationStatus.realSos);
    expect(detailAfter.track.length, 1);

    final unverifiedAfter = container.read(sosListProvider(SosFilter.unverified));
    expect(unverifiedAfter.items, isEmpty);
    expect(unverifiedAfter.totalElements, 0);

    final resolvedAfter = container.read(sosListProvider(SosFilter.resolved));
    expect(resolvedAfter.items.length, 1);
    expect(resolvedAfter.items.first.verificationStatus, ESosVerificationStatus.realSos);
  });

  // Test Case ID: SMP-602
  // Description: Khi API verify trả về thất bại, SosAdminActions.verify không làm thay đổi trạng thái chi tiết hoặc danh sách SOS.
  test('SosAdminActions.verify does not mutate state on API failure', () async {
    final unverified = _closedUnverifiedSos(id: 'sos-10');

    final container = ProviderContainer(
      overrides: [
        sosAdminRepositoryProvider.overrideWithValue(
          _FakeSosAdminRepository(
            ApiResponse(success: false, message: 'Server error', data: null),
          ),
        ),
        sosDetailProvider.overrideWith(() => _FakeSosDetailNotifier(unverified)),
        sosListProvider.overrideWith(
          (ref, filter) => _FakeSosListNotifier(filter, [unverified]),
        ),
        sosCountsProvider.overrideWith((ref) async => const SosCountsModel()),
      ],
    );
    addTearDown(container.dispose);

    await container.read(sosDetailProvider('sos-10').future);
    container.read(sosListProvider(SosFilter.unverified));

    final err = await container.read(sosAdminActionsProvider).verify(
          'sos-10',
          falseAlarm: true,
        );
    expect(err, 'Server error');

    final detailAfter = container.read(sosDetailProvider('sos-10')).valueOrNull!;
    expect(detailAfter.verificationStatus, ESosVerificationStatus.unverified);

    final unverifiedAfter = container.read(sosListProvider(SosFilter.unverified));
    expect(unverifiedAfter.items.length, 1);
    expect(unverifiedAfter.items.first.id, 'sos-10');
  });
}
