import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/core/api/api_response.dart';
import 'package:mobile_shared/core/theme/app_theme.dart';
import 'package:smartspace_staff/features/chat/data/chat_repository.dart';
import 'package:smartspace_staff/features/chat/models/conversation_model.dart';
import 'package:smartspace_staff/features/delegation/models/delegation_model.dart';
import 'package:smartspace_staff/features/delegation/providers/delegation_providers.dart';
import 'package:smartspace_staff/l10n/app_localizations.dart';
import 'package:smartspace_staff/ui/mobile/delegation/delegation_request_sheet.dart';
import 'package:smartspace_staff/ui/mobile/delegation/widgets/delegation_section.dart';

class _FakeColleagueSearchNotifier extends ColleagueSearchNotifier {
  final List<ColleagueModel> colleagues;
  _FakeColleagueSearchNotifier(this.colleagues);

  @override
  PagedState<ColleagueModel> build() {
    return PagedState(
      items: colleagues,
      isLoading: false,
    );
  }
}

class _FakeChatRepository extends Fake implements ChatRepository {
  List<String>? lastParticipantIds;
  String? lastReportId;
  int callCount = 0;
  final ApiResponse<ConversationModel> response;

  _FakeChatRepository(this.response);

  @override
  Future<ApiResponse<ConversationModel>> createOrGetConversation({
    List<String>? participantIds,
    String? reportId,
    String conversationType = 'PRIVATE',
    String? name,
    bool? isAnonymous,
  }) async {
    callCount++;
    lastParticipantIds = participantIds;
    lastReportId = reportId;
    return response;
  }
}

const _colleague = ColleagueModel(
  id: 'staff-col-1',
  fullName: 'Lê Minh Tú',
  positionName: 'Kỹ thuật điện',
);

void main() {
  // Test Case ID: SMP-607
  // Description: DelegationRequestSheet hiển thị nút nhắn tin trên từng dòng đồng nghiệp và thanh dưới khi đã chọn; bấm vào gọi createOrGetConversation không kèm reportId và báo lỗi bằng SnackBar khi thất bại.
  testWidgets('DelegationRequestSheet shows chat buttons, calls createOrGetConversation without reportId, and handles failure', (tester) async {
    final fakeChat = _FakeChatRepository(
      ApiResponse<ConversationModel>(
        success: false,
        message: 'Không thể tạo hội thoại',
        data: null,
      ),
    );
    final router = GoRouter(
      initialLocation: '/',
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(
            body: DelegationRequestSheet(
              reportId: 'rep-1',
              state: DelegationReportStateModel(canRequest: true),
            ),
          ),
        ),
      ],
    );

    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          colleagueSearchProvider.overrideWith(
            () => _FakeColleagueSearchNotifier(const [_colleague]),
          ),
          chatRepositoryProvider.overrideWithValue(fakeChat),
        ],
        child: MaterialApp.router(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('vi'),
          routerConfig: router,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Per-row chat button is visible before selecting
    final rowChatBtn = find.byIcon(Icons.chat_bubble_outline_rounded);
    expect(rowChatBtn, findsOneWidget);

    await tester.tap(rowChatBtn);
    await tester.pumpAndSettle();

    expect(fakeChat.callCount, 1);
    expect(fakeChat.lastParticipantIds, equals(['staff-col-1']));
    expect(fakeChat.lastReportId, isNull);
    expect(find.text('Không thể tạo hội thoại'), findsOneWidget);

    // Selecting colleague also shows bottom quick message button
    await tester.tap(find.text('Lê Minh Tú'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(OutlinedButton, 'Nhắn tin'), findsOneWidget);
  });

  // Test Case ID: SMP-608
  // Description: DelegationSection hiển thị trạng thái đang tải ngay khi provider chưa trả kết quả và hiển thị nút Thử lại khi gặp lỗi để tải lại.
  testWidgets('DelegationSection renders loading placeholder while pending and retry button on error', (tester) async {
    final completer = Completer<DelegationReportStateModel>();

    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          delegationReportStateProvider.overrideWith((ref, id) => completer.future),
          currentStaffIdProvider.overrideWith((ref) async => 'staff-1'),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('vi'),
          home: const Scaffold(body: DelegationSection(reportId: 'rep-1')),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Đang kiểm tra trạng thái nhờ làm hộ...'), findsOneWidget);

    var fetchCount = 0;
    await tester.pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        overrides: [
          delegationReportStateProvider.overrideWith((ref, id) async {
            fetchCount++;
            if (fetchCount == 1) {
              throw Exception('network error');
            }
            return const DelegationReportStateModel(canRequest: true);
          }),
          currentStaffIdProvider.overrideWith((ref) async => 'staff-1'),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('vi'),
          home: const Scaffold(body: DelegationSection(reportId: 'rep-2')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Không tải được tùy chọn nhờ làm hộ'), findsOneWidget);
    await tester.tap(find.text('Thử lại'));
    await tester.pumpAndSettle();

    expect(fetchCount, 2);
    expect(find.text('Nhờ làm hộ'), findsOneWidget);
  });

  // Test Case ID: SMP-609
  // Description: DelegationSection hiển thị nút Nhờ làm hộ ngay khi trạng thái trả về canRequest=true.
  testWidgets('DelegationSection renders request button when canRequest is true', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          delegationReportStateProvider.overrideWith(
            (ref, id) async => const DelegationReportStateModel(canRequest: true),
          ),
          currentStaffIdProvider.overrideWith((ref) async => 'staff-1'),
        ],
        child: MaterialApp(
          theme: AppTheme.lightTheme,
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('vi'),
          home: const Scaffold(body: DelegationSection(reportId: 'rep-3')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.widgetWithText(OutlinedButton, 'Nhờ làm hộ'), findsOneWidget);
  });

  // Test Case ID: SMP-610
  // Description: DelegationRequestSheet và DelegationSection hiển thị ổn định ở cả Light Mode và Dark Mode không phát sinh ngoại lệ.
  testWidgets('DelegationRequestSheet and DelegationSection render cleanly in Light and Dark mode', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    for (final theme in [AppTheme.lightTheme, AppTheme.darkTheme]) {
      await tester.pumpWidget(
        ProviderScope(
          key: UniqueKey(),
          overrides: [
            colleagueSearchProvider.overrideWith(
              () => _FakeColleagueSearchNotifier(const [_colleague]),
            ),
            delegationReportStateProvider.overrideWith(
              (ref, id) async => const DelegationReportStateModel(canRequest: true),
            ),
            currentStaffIdProvider.overrideWith((ref) async => 'staff-1'),
          ],
          child: MaterialApp(
            theme: theme,
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            locale: const Locale('vi'),
            home: const Scaffold(
              body: Column(
                children: [
                  DelegationSection(reportId: 'rep-1'),
                  Expanded(
                    child: DelegationRequestSheet(
                      reportId: 'rep-1',
                      state: DelegationReportStateModel(canRequest: true),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Lê Minh Tú'), findsOneWidget);
      expect(find.text('Nhờ làm hộ'), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });
}
