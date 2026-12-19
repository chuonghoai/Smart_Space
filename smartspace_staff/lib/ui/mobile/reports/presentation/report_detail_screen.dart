// ignore_for_file: deprecated_member_use

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:intl/intl.dart';

import 'package:go_router/go_router.dart';
import 'package:smartspace_staff/features/reports/models/report_model.dart';
import 'package:smartspace_staff/features/reports/models/report_detail_model.dart';
import 'package:smartspace_staff/features/reports/providers/report_detail_provider.dart';
import 'package:smartspace_staff/features/reports/services/handle_report_background_service.dart';
import 'package:smartspace_staff/features/reports/utils/report_status_ext.dart';
import 'package:smartspace_staff/features/reports/utils/report_severity_ext.dart';
import 'package:smartspace_staff/l10n/app_localizations.dart';
import 'package:smartspace_staff/ui/mobile/reports/presentation/widgets/fullscreen_image_viewer.dart';
import 'package:smartspace_staff/ui/mobile/reports/presentation/widgets/handling_progress_dialog.dart';
import 'package:mobile_shared/core/theme/app_semantic_colors.dart';
import 'package:mobile_shared/features/call/models/call_models.dart';
import 'package:mobile_shared/features/call/providers/call_controller.dart';
import 'package:mobile_shared/features/chat/widgets/chat_call_bottom_sheet.dart';
import 'package:mobile_shared/features/map/models/map_focus_target.dart';
import 'package:smartspace_staff/routes/router_path.dart';
import 'package:smartspace_staff/features/delegation/providers/delegation_providers.dart';
import 'package:smartspace_staff/ui/mobile/delegation/widgets/delegation_section.dart';
import 'package:smartspace_staff/features/chat/data/chat_repository.dart';
import 'package:smartspace_staff/features/chat/models/conversation_model.dart';

class ReportDetailScreen extends ConsumerStatefulWidget {
  final String reportId;

  const ReportDetailScreen({super.key, required this.reportId});

  @override
  ConsumerState<ReportDetailScreen> createState() => _ReportDetailScreenState();
}

class _ReportDetailScreenState extends ConsumerState<ReportDetailScreen> with WidgetsBindingObserver {
  late final PageController _pageController;
  int _currentImageIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pageController = PageController();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      Geolocator.isLocationServiceEnabled().then((enabled) {
        if (enabled && mounted) {
          ref.invalidate(reportDistanceProvider(widget.reportId));
        }
      });
    }
  }

  Future<void> _requestLocationPermission() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.locationServiceDisabledError)),
        );
      }
      await Geolocator.openLocationSettings();
      return;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(AppLocalizations.of(context)!.locationPermissionDeniedForeverError)),
        );
      }
      await Geolocator.openAppSettings();
      return;
    }

    // Refresh provider to get distance
    ref.invalidate(reportDistanceProvider(widget.reportId));
  }

  /// Mở bản đồ Mapbox trong app, focus vào report này.
  void _openOnMap(double lat, double lng) {
    context.push(RouterPath.mapWithFocus(
      MapFocusTarget(reportId: widget.reportId, latitude: lat, longitude: lng),
    ));
  }

  bool _isOpeningChat = false;

  Future<void> _openChatWithReporter() async {
    if (_isOpeningChat) return;
    setState(() => _isOpeningChat = true);
    try {
      final res = await ref.read(chatRepositoryProvider).createOrGetConversation(
        reportId: widget.reportId,
      );
      if (!mounted) return;
      if (res.success && res.data != null) {
        final convId = res.data!.id;
        final reportData = ref.read(reportDetailProvider(widget.reportId)).asData?.value;
        final isAnon = reportData?.isAnonymous ?? false;
        final partner = ParticipantModel(
          userId: reportData?.userId ?? '',
          name: isAnon ? AppLocalizations.of(context)!.anonymousPerson : (reportData?.userName ?? ''),
          avatarUrl: isAnon ? null : reportData?.userAvatarUrl,
          role: 'client',
        );
        context.push(RouterPath.chatDetailWithId(convId), extra: partner);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(res.message.isNotEmpty ? res.message : 'Cannot open conversation'),
            backgroundColor: Theme.of(context).colorScheme.error,
          ),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          backgroundColor: Theme.of(context).colorScheme.error,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isOpeningChat = false);
      }
    }
  }

  Future<void> _callReporter(ReportDetailModel? report) async {
    if (report == null || report.userId == null || report.userId!.isEmpty) {
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    final staffChatRepo = chatRepository;
    CommunicationEligibilityModel? eligibility;
    try {
      final res = await staffChatRepo.checkCommunicationEligibility(
        targetUserId: report.userId!,
        isAnonymous: report.isAnonymous,
      );
      if (res.success) {
        eligibility = res.data;
      }
    } catch (_) {}

    if (!mounted) return;
    final phone = report.userPhone?.trim();
    final hasPhone =
        !report.isAnonymous && phone != null && phone.isNotEmpty;
    final canFreeCall = eligibility?.canVoiceCall ?? false;
    final reporterName = report.isAnonymous
        ? l10n.anonymousUser
        : (report.userName?.isNotEmpty == true ? report.userName! : 'Unknown');

    await ChatCallBottomSheet.show(
      context,
      partnerName: reporterName,
      partnerPhone: hasPhone ? phone : null,
      canCellularCall: hasPhone,
      canFreeCall: canFreeCall,
      freeCallDisabledReason:
          eligibility?.reasonMessage ?? l10n.callPermissionDenied,
      titleText: l10n.callOptionsTitle,
      cellularCallTitle: l10n.cellularCall,
      cellularCallDesc: l10n.cellularCallDesc,
      freeCallTitle: l10n.freeCall,
      freeCallDesc: l10n.callFreeVoiceDesc,
      phoneNotAvailableText: l10n.phoneNotAvailable,
      onFreeCallTap: () {
        ref.read(callControllerProvider.notifier).startCall(
              targetUserId: report.userId!,
              isAnonymous: report.isAnonymous,
              peerName: reporterName,
              peerAvatar: report.isAnonymous ? null : report.userAvatarUrl,
              peerRole: 'client',
            );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final reportAsyncValue = ref.watch(reportDetailProvider(widget.reportId));
    // Tải song song trạng thái nhờ làm hộ để nút/banner xuất hiện ngay khi màn chi tiết sẵn sàng (S3)
    ref.watch(delegationReportStateProvider(widget.reportId));
    final reportData = reportAsyncValue.asData?.value;
    final currentStaffId = ref.watch(currentStaffIdProvider).valueOrNull;
    // Chỉ người đang được giao mới xử lý được (vd. người nhờ sau khi task đã chuyển cho người làm giùm thì không)
    final isAssignee = reportData?.assignedStaffId == null ||
        currentStaffId == null ||
        reportData!.assignedStaffId == currentStaffId;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.reportDetails),
      ),
      bottomNavigationBar: ListenableBuilder(
        listenable: handleReportBackgroundService,
        builder: (context, _) {
          final isHandling =
              handleReportBackgroundService.isHandling(widget.reportId);
          final canHandle = reportData != null &&
              reportData.status != ReportStatus.processed &&
              reportData.status != ReportStatus.rejected &&
              isAssignee &&
              !isHandling;
          if (!canHandle) {
            return const SizedBox.shrink();
          }
          return Container(
            decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border(
                top: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                child: SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: FilledButton.icon(
                    onPressed: () async {
                      final result = await context
                          .push('/reports/${widget.reportId}/handle');
                      if (context.mounted && result == true) {
                        HandlingProgressDialog.show(context, widget.reportId);
                      }
                    },
                    icon: const Icon(Icons.build_circle_outlined, size: 22),
                    label: Text(
                      l10n.processReportAction,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onPrimary,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
      body: Column(
        children: [
          ListenableBuilder(
            listenable: handleReportBackgroundService,
            builder: (context, _) {
              final task =
                  handleReportBackgroundService.getTask(widget.reportId);
              if (task == null || task.status != HandleTaskStatus.inProgress) {
                return const SizedBox.shrink();
              }
              return Material(
                color: theme.colorScheme.primaryContainer,
                child: InkWell(
                  onTap: () =>
                      HandlingProgressDialog.show(context, widget.reportId),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            value: task.totalSteps > 0
                                ? (task.currentStep / task.totalSteps)
                                : null,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            '${l10n.submittingReportBackgroundTitle} (${task.currentStep}/${task.totalSteps})',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: theme.colorScheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right,
                          color: theme.colorScheme.onPrimaryContainer,
                          size: 20,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
          Expanded(
            child: reportAsyncValue.when(
        data: (report) {
          return RefreshIndicator(
            onRefresh: () {
              ref.invalidate(delegationReportStateProvider(widget.reportId));
              return ref.read(reportDetailProvider(widget.reportId).notifier).refresh();
            },
            child: SingleChildScrollView(
              physics: const AlwaysScrollableScrollPhysics(),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Slider ảnh
                  if (report.imageUrls.isNotEmpty)
                    if (report.imageUrls.length == 1)
                      GestureDetector(
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => FullscreenImageViewer(
                                imageUrls: report.imageUrls,
                                initialIndex: 0,
                              ),
                            ),
                          );
                        },
                        child: Image.network(
                          report.imageUrls.first,
                          fit: BoxFit.cover,
                          height: 250,
                          width: double.infinity,
                          errorBuilder: (_, _, _) => const SizedBox(height: 250, child: Center(child: Icon(Icons.broken_image, size: 50))),
                        ),
                      )
                    else
                      Column(
                        children: [
                          SizedBox(
                            height: 250,
                            child: PageView.builder(
                              controller: _pageController,
                              onPageChanged: (index) {
                                setState(() {
                                  _currentImageIndex = index;
                                });
                              },
                              itemCount: report.imageUrls.length,
                              itemBuilder: (context, index) {
                                return GestureDetector(
                                  onTap: () {
                                    Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) => FullscreenImageViewer(
                                          imageUrls: report.imageUrls,
                                          initialIndex: index,
                                        ),
                                      ),
                                    );
                                  },
                                  child: Image.network(
                                    report.imageUrls[index],
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => const Center(child: Icon(Icons.broken_image, size: 50)),
                                  ),
                                );
                              },
                            ),
                          ),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              IconButton(
                                icon: const Icon(Icons.chevron_left),
                                onPressed: () {
                                  _pageController.previousPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
                                },
                              ),
                              Text(
                                '${_currentImageIndex + 1} / ${report.imageUrls.length}',
                                style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              IconButton(
                                icon: const Icon(Icons.chevron_right),
                                onPressed: () {
                                  _pageController.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeInOut);
                                },
                              ),
                            ],
                          ),
                        ],
                      ),

                  Padding(
                    padding: const EdgeInsets.all(16.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Nhờ làm giùm: banner yêu cầu đang hoạt động hoặc nút nhờ đồng nghiệp
                        DelegationSection(reportId: widget.reportId),

                        // Rehandling Notice Banner (only when rehandling is requested)
                        if (report.status == ReportStatus.processing && report.isReviewResolved == false) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            margin: const EdgeInsets.only(bottom: 16),
                            decoration: BoxDecoration(
                              color: Colors.deepOrange.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: Colors.deepOrange.withOpacity(0.35)),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.replay_rounded, color: Colors.deepOrange, size: 24),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        l10n.rehandlingBadge,
                                        style: theme.textTheme.labelMedium?.copyWith(
                                          color: Colors.deepOrange,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        l10n.rehandlingNotice,
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          color: theme.colorScheme.onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],

                        // Status & Severity Dual Cards
                        Row(
                          children: [
                            // Status Card
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: theme.colorScheme.outlineVariant.withOpacity(0.6),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.info_outline_rounded,
                                          size: 15,
                                          color: theme.colorScheme.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 6),
                                        Text(
                                          l10n.statusLabel,
                                          style: theme.textTheme.labelSmall?.copyWith(
                                            color: theme.colorScheme.onSurfaceVariant,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 4,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                          decoration: BoxDecoration(
                                            color: report.status.getColor(context).withOpacity(0.12),
                                            borderRadius: BorderRadius.circular(20),
                                            border: Border.all(color: report.status.getColor(context).withOpacity(0.35)),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Container(
                                                width: 7,
                                                height: 7,
                                                decoration: BoxDecoration(
                                                  color: report.status.getColor(context),
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                report.status.getLocalizedText(l10n),
                                                style: TextStyle(
                                                  color: report.status.getColor(context),
                                                  fontWeight: FontWeight.bold,
                                                  fontSize: 12,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        if (report.status == ReportStatus.processing && report.isReviewResolved == false)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: Colors.deepOrange.withOpacity(0.12),
                                              borderRadius: BorderRadius.circular(20),
                                              border: Border.all(color: Colors.deepOrange.withOpacity(0.4)),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(Icons.replay_rounded, size: 12, color: Colors.deepOrange),
                                                const SizedBox(width: 4),
                                                Text(
                                                  l10n.rehandlingBadge,
                                                  style: const TextStyle(
                                                    color: Colors.deepOrange,
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 11,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            // Severity Card
                            Expanded(
                              child: Container(
                                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                                decoration: BoxDecoration(
                                  color: theme.colorScheme.surface,
                                  borderRadius: BorderRadius.circular(14),
                                  border: Border.all(
                                    color: theme.colorScheme.outlineVariant.withOpacity(0.6),
                                  ),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.warning_amber_rounded,
                                          size: 15,
                                          color: theme.colorScheme.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 6),
                                        Expanded(
                                          child: Text(
                                            l10n.severityLabel,
                                            style: theme.textTheme.labelSmall?.copyWith(
                                              color: theme.colorScheme.onSurfaceVariant,
                                              fontWeight: FontWeight.w600,
                                            ),
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 8),
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                                      decoration: BoxDecoration(
                                        color: report.severity.getColor(context).withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(20),
                                        border: Border.all(color: report.severity.getColor(context).withOpacity(0.35)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Container(
                                            width: 7,
                                            height: 7,
                                            decoration: BoxDecoration(
                                              color: report.severity.getColor(context),
                                              shape: BoxShape.circle,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Flexible(
                                            child: Text(
                                              report.severity.getLocalizedText(l10n),
                                              style: TextStyle(
                                                color: report.severity.getColor(context),
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12,
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Title & Desc
                        Text(
                          report.title,
                          style: theme.textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          report.description,
                          style: theme.textTheme.bodyMedium,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Icon(Icons.access_time_rounded, size: 14, color: theme.colorScheme.onSurfaceVariant),
                            const SizedBox(width: 4),
                            Text(
                              '${l10n.createdAtLabel}: ${DateFormat('dd/MM/yyyy HH:mm').format(report.createdAt)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                                fontFeatures: const [FontFeature.tabularFigures()],
                              ),
                            ),
                          ],
                        ),
                        if (report.deadline != null && report.status != ReportStatus.rejected) ...[
                          const SizedBox(height: 6),
                          Builder(
                            builder: (context) {
                              final isOverdue = report.isOverdue;
                              final remainingDays = report.remainingDays;
                              final deadlineColor = isOverdue
                                  ? theme.colorScheme.error
                                  : theme.colorScheme.onSurfaceVariant;
                              final formattedDeadline =
                                  DateFormat('dd/MM/yyyy HH:mm').format(report.deadline!.toLocal());
                              return Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.only(top: 2),
                                    child: Icon(Icons.event_available_outlined, size: 14, color: deadlineColor),
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Wrap(
                                      spacing: 8,
                                      runSpacing: 4,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          '${l10n.reportDeadlineLabel}: $formattedDeadline',
                                          style: theme.textTheme.bodySmall?.copyWith(
                                            color: deadlineColor,
                                            fontWeight: isOverdue ? FontWeight.w600 : FontWeight.normal,
                                            fontFeatures: const [FontFeature.tabularFigures()],
                                          ),
                                        ),
                                        if (isOverdue)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: theme.colorScheme.errorContainer,
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              l10n.deadlineOverdueBadge,
                                              style: theme.textTheme.labelSmall?.copyWith(
                                                color: theme.colorScheme.onErrorContainer,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          )
                                        else if (remainingDays != null)
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                            decoration: BoxDecoration(
                                              color: theme.colorScheme.surfaceContainerHighest,
                                              borderRadius: BorderRadius.circular(6),
                                            ),
                                            child: Text(
                                              l10n.daysRemainingLabel(remainingDays),
                                              style: theme.textTheme.labelSmall?.copyWith(
                                                color: theme.colorScheme.onSurfaceVariant,
                                                fontWeight: FontWeight.w600,
                                                fontFeatures: const [FontFeature.tabularFigures()],
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                        if (report.resolvedAt != null) ...[
                          const SizedBox(height: 6),
                          Builder(
                            builder: (context) {
                              final late = report.isOverdue;
                              final color = late
                                  ? theme.colorScheme.error
                                  : AppSemanticColors.of(context).success;
                              return Row(
                                children: [
                                  Icon(Icons.task_alt_outlined, size: 14, color: color),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      '${l10n.resolvedAtLabel}: ${DateFormat('dd/MM/yyyy HH:mm').format(report.resolvedAt!.toLocal())}',
                                      style: theme.textTheme.bodySmall?.copyWith(
                                        color: color,
                                        fontWeight: FontWeight.w600,
                                        fontFeatures: const [FontFeature.tabularFigures()],
                                      ),
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                        ],
                        if (report.status == ReportStatus.rejected) ...[
                          const SizedBox(height: 16),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.errorContainer.withValues(alpha: 0.22),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(
                                color: theme.colorScheme.error.withValues(alpha: 0.35),
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(Icons.cancel_outlined, size: 18, color: theme.colorScheme.error),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Text(
                                        l10n.rejectedReasonTitle,
                                        style: theme.textTheme.titleSmall?.copyWith(
                                          fontWeight: FontWeight.bold,
                                          color: theme.colorScheme.error,
                                        ),
                                      ),
                                    ),
                                    if (report.rejectedAt != null)
                                      Text(
                                        DateFormat('dd/MM/yyyy HH:mm').format(report.rejectedAt!.toLocal()),
                                        style: theme.textTheme.bodySmall?.copyWith(
                                          color: theme.colorScheme.onSurfaceVariant,
                                          fontFeatures: const [FontFeature.tabularFigures()],
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Text(
                                  (report.rejectedReason != null && report.rejectedReason!.trim().isNotEmpty)
                                      ? report.rejectedReason!
                                      : l10n.noRejectionReasonProvided,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: theme.colorScheme.onSurface,
                                    height: 1.45,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),

                        // Reporter Info
                        Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: theme.colorScheme.outlineVariant.withOpacity(0.5),
                            ),
                          ),
                          color: theme.colorScheme.surface,
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.person_outline_rounded,
                                      size: 20,
                                      color: theme.colorScheme.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      l10n.reporter,
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(height: 20),
                                Row(
                                  children: [
                                    CircleAvatar(
                                      radius: 22,
                                      backgroundColor: theme.colorScheme.surfaceContainerHighest,
                                      backgroundImage: (!report.isAnonymous &&
                                              report.userAvatarUrl != null &&
                                              report.userAvatarUrl!.isNotEmpty)
                                          ? NetworkImage(report.userAvatarUrl!)
                                          : null,
                                      child: (report.isAnonymous ||
                                              report.userAvatarUrl == null ||
                                              report.userAvatarUrl!.isEmpty)
                                          ? Icon(
                                              report.isAnonymous
                                                  ? Icons.person_off_outlined
                                                  : Icons.person,
                                              color: theme.colorScheme.onSurfaceVariant,
                                            )
                                          : null,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            report.isAnonymous
                                                ? l10n.anonymousUser
                                                : (report.userName?.isNotEmpty == true
                                                    ? report.userName!
                                                    : 'Unknown'),
                                            style: theme.textTheme.bodyLarge?.copyWith(
                                              fontWeight: FontWeight.bold,
                                            ),
                                          ),
                                          if (!report.isAnonymous &&
                                              report.userPhone != null &&
                                              report.userPhone!.isNotEmpty) ...[
                                            const SizedBox(height: 2),
                                            Text(
                                              report.userPhone!,
                                              style: theme.textTheme.bodySmall?.copyWith(
                                                color: theme.colorScheme.onSurfaceVariant,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    // 2 circular buttons on the far right: Call and Message
                                    if (report.userId != null &&
                                        report.userId!.isNotEmpty) ...[
                                      Material(
                                        color: theme.colorScheme.primaryContainer,
                                        shape: const CircleBorder(),
                                        clipBehavior: Clip.antiAlias,
                                        child: IconButton(
                                          icon: const Icon(Icons.phone_rounded, size: 20),
                                          color: theme.colorScheme.onPrimaryContainer,
                                          tooltip: l10n.callClient,
                                          onPressed: () => _callReporter(report),
                                          constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                                          padding: EdgeInsets.zero,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                    ],
                                    Material(
                                      color: theme.colorScheme.primaryContainer,
                                      shape: const CircleBorder(),
                                      clipBehavior: Clip.antiAlias,
                                      child: IconButton(
                                        icon: _isOpeningChat
                                            ? SizedBox(
                                                width: 18,
                                                height: 18,
                                                child: CircularProgressIndicator(
                                                  strokeWidth: 2,
                                                  color: theme.colorScheme.onPrimaryContainer,
                                                ),
                                              )
                                            : const Icon(Icons.chat_bubble_outline_rounded, size: 20),
                                        color: theme.colorScheme.onPrimaryContainer,
                                        tooltip: l10n.messageReporter,
                                        onPressed: _isOpeningChat ? null : _openChatWithReporter,
                                        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                                        padding: EdgeInsets.zero,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Location Card
                        Card(
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                            side: BorderSide(
                              color: theme.colorScheme.outlineVariant.withOpacity(0.5),
                            ),
                          ),
                          color: theme.colorScheme.surface,
                          child: Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Icon(
                                      Icons.location_on_outlined,
                                      size: 20,
                                      color: theme.colorScheme.primary,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      l10n.locationSection,
                                      style: theme.textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: theme.colorScheme.primary,
                                      ),
                                    ),
                                  ],
                                ),
                                const Divider(height: 20),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      Icons.place_rounded,
                                      size: 20,
                                      color: theme.colorScheme.error,
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            report.address?.isNotEmpty == true
                                                ? report.address!
                                                : l10n.noAddress,
                                            style: theme.textTheme.bodyMedium?.copyWith(
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                          if (report.locationDescription?.isNotEmpty == true) ...[
                                            const SizedBox(height: 8),
                                            Container(
                                              width: double.infinity,
                                              padding: const EdgeInsets.symmetric(
                                                horizontal: 10,
                                                vertical: 8,
                                              ),
                                              decoration: BoxDecoration(
                                                color: theme.colorScheme.surfaceContainerLow,
                                                borderRadius: BorderRadius.circular(10),
                                                border: Border.all(
                                                  color: theme.colorScheme.outlineVariant
                                                      .withValues(alpha: 0.6),
                                                ),
                                              ),
                                              child: Row(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Icon(
                                                    Icons.pin_drop_outlined,
                                                    size: 18,
                                                    color: theme.colorScheme.primary,
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: Text(
                                                      '${l10n.locationDescriptionLabel}: ${report.locationDescription!}',
                                                      style: theme.textTheme.bodyMedium?.copyWith(
                                                        fontWeight: FontWeight.w600,
                                                        color: theme.colorScheme.onSurface,
                                                      ),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Padding(
                                  padding: const EdgeInsets.only(left: 28.0),
                                  child: Text(
                                    '${report.latitude.toStringAsFixed(6)}, ${report.longitude.toStringAsFixed(6)}',
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: theme.colorScheme.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                // Distance indicator
                                Consumer(
                                  builder: (context, ref, child) {
                                    final distanceAsync = ref.watch(reportDistanceProvider(widget.reportId));
                                    return Padding(
                                      padding: const EdgeInsets.only(bottom: 12.0),
                                      child: distanceAsync.when(
                                        data: (distance) => Row(
                                          children: [
                                            Icon(
                                              Icons.near_me_outlined,
                                              size: 16,
                                              color: theme.colorScheme.primary,
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              l10n.distanceFromYou((distance / 1000).toStringAsFixed(1), 'km'),
                                              style: theme.textTheme.bodyMedium?.copyWith(
                                                fontWeight: FontWeight.bold,
                                                color: theme.colorScheme.primary,
                                              ),
                                            ),
                                          ],
                                        ),
                                        loading: () => Row(
                                          children: [
                                            const SizedBox(
                                              width: 14,
                                              height: 14,
                                              child: CircularProgressIndicator(strokeWidth: 2),
                                            ),
                                            const SizedBox(width: 8),
                                            Text(
                                              l10n.calculatingDistance,
                                              style: theme.textTheme.bodySmall,
                                            ),
                                          ],
                                        ),
                                        error: (err, stack) {
                                          String errorMsg = l10n.turnOnLocationToViewDistance;
                                          if (err == 'LOCATION_DISABLED') {
                                            errorMsg = l10n.locationServiceDisabledError;
                                          } else if (err == 'PERMISSION_DENIED') {
                                            errorMsg = l10n.locationPermissionDeniedForeverError;
                                          }

                                          return InkWell(
                                            onTap: _requestLocationPermission,
                                            child: Text(
                                              errorMsg,
                                              style: TextStyle(
                                                color: theme.colorScheme.primary,
                                                decoration: TextDecoration.underline,
                                                fontSize: 12,
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    );
                                  },
                                ),
                                // Map View
                                Container(
                                  height: 180,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: theme.colorScheme.outlineVariant.withOpacity(0.5),
                                    ),
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Stack(
                                      children: [
                                        FlutterMap(
                                          options: MapOptions(
                                            initialCenter: LatLng(report.latitude, report.longitude),
                                            initialZoom: 15.0,
                                            interactionOptions: const InteractionOptions(
                                              flags: InteractiveFlag.none,
                                            ),
                                          ),
                                          children: [
                                            TileLayer(urlTemplate: 'https://mt1.google.com/vt/lyrs=m&x={x}&y={y}&z={z}'),
                                            MarkerLayer(
                                              markers: [
                                                Marker(
                                                  point: LatLng(report.latitude, report.longitude),
                                                  width: 40,
                                                  height: 40,
                                                  child: Icon(Icons.location_on, color: theme.colorScheme.error, size: 40),
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                        Positioned.fill(
                                          child: Material(
                                            color: Colors.transparent,
                                            child: InkWell(
                                              onTap: () => _openOnMap(report.latitude, report.longitude),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 12),
                                SizedBox(
                                  width: double.infinity,
                                  child: OutlinedButton.icon(
                                    onPressed: () => _openOnMap(report.latitude, report.longitude),
                                    icon: const Icon(Icons.map_outlined, size: 18),
                                    label: Text(l10n.viewOnMap),
                                    style: OutlinedButton.styleFrom(
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                        // Resolution Section (when processed or has resolution info)
                        if (report.status == ReportStatus.processed ||
                            report.resolvedNote != null ||
                            (report.resolvedImageUrls != null && report.resolvedImageUrls!.isNotEmpty)) ...[
                          const SizedBox(height: 16),
                          Card(
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: Colors.green.withOpacity(0.4),
                              ),
                            ),
                            color: theme.colorScheme.surface,
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.check_circle_outline_rounded,
                                        size: 20,
                                        color: Colors.green,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          l10n.resolutionInfo,
                                          style: theme.textTheme.titleSmall?.copyWith(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.green,
                                          ),
                                        ),
                                      ),
                                      if (report.resolvedAt != null)
                                        Text(
                                          '${l10n.resolvedAtLabel}: ${DateFormat('dd/MM/yyyy HH:mm').format(report.resolvedAt!.toLocal())}',
                                          style: theme.textTheme.bodySmall?.copyWith(
                                            color: theme.colorScheme.onSurfaceVariant,
                                            fontSize: 12,
                                            fontFeatures: const [FontFeature.tabularFigures()],
                                          ),
                                        ),
                                    ],
                                  ),
                                  const Divider(height: 20),
                                  if (report.resolvedNote != null && report.resolvedNote!.isNotEmpty) ...[
                                    Text(
                                      l10n.resolutionNote,
                                      style: theme.textTheme.labelMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      report.resolvedNote!,
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  if (report.resolvedImageUrls != null && report.resolvedImageUrls!.isNotEmpty) ...[
                                    Text(
                                      l10n.resolutionImages,
                                      style: theme.textTheme.labelMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      height: 100,
                                      child: ListView.separated(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: report.resolvedImageUrls!.length,
                                        separatorBuilder: (context, index) => const SizedBox(width: 8),
                                        itemBuilder: (context, idx) {
                                          return GestureDetector(
                                            onTap: () {
                                              Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) => FullscreenImageViewer(
                                                    imageUrls: report.resolvedImageUrls!,
                                                    initialIndex: idx,
                                                  ),
                                                ),
                                              );
                                            },
                                            child: ClipRRect(
                                              borderRadius: BorderRadius.circular(10),
                                              child: Image.network(
                                                report.resolvedImageUrls![idx],
                                                width: 100,
                                                height: 100,
                                                fit: BoxFit.cover,
                                                errorBuilder: (context, error, stackTrace) => Container(
                                                  width: 100,
                                                  height: 100,
                                                  color: theme.colorScheme.surfaceContainerHighest,
                                                  child: const Icon(Icons.broken_image),
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],

                        // Citizen Review Section (when citizen review exists)
                        if (report.isReviewResolved != null) ...[
                          const SizedBox(height: 16),
                          Card(
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: report.isReviewResolved == false
                                    ? theme.colorScheme.error.withOpacity(0.5)
                                    : Colors.amber.withOpacity(0.5),
                              ),
                            ),
                            color: theme.colorScheme.surface,
                            child: Padding(
                              padding: const EdgeInsets.all(16.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        report.isReviewResolved == false
                                            ? Icons.report_problem_outlined
                                            : Icons.star_rounded,
                                        size: 20,
                                        color: report.isReviewResolved == false
                                            ? theme.colorScheme.error
                                            : Colors.amber,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          report.isReviewResolved == false
                                              ? l10n.citizenReviewUnresolved
                                              : l10n.citizenRating,
                                          style: theme.textTheme.titleSmall?.copyWith(
                                            fontWeight: FontWeight.bold,
                                            color: report.isReviewResolved == false
                                                ? theme.colorScheme.error
                                                : Colors.amber.shade800,
                                          ),
                                        ),
                                      ),
                                      if (report.reviewedAt != null)
                                        Text(
                                          DateFormat('dd/MM/yyyy HH:mm').format(report.reviewedAt!),
                                          style: theme.textTheme.bodySmall?.copyWith(
                                            color: theme.colorScheme.onSurfaceVariant,
                                            fontSize: 12,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const Divider(height: 20),
                                  if (report.rating != null && report.rating! > 0) ...[
                                    Row(
                                      children: List.generate(5, (index) {
                                        return Icon(
                                          index < report.rating! ? Icons.star_rounded : Icons.star_outline_rounded,
                                          color: Colors.amber,
                                          size: 20,
                                        );
                                      }),
                                    ),
                                    const SizedBox(height: 8),
                                  ],
                                  if (report.reviewNote != null && report.reviewNote!.isNotEmpty) ...[
                                    Text(
                                      report.isReviewResolved == false
                                          ? l10n.citizenReviewReason
                                          : l10n.resolutionNote,
                                      style: theme.textTheme.labelMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      report.reviewNote!,
                                      style: theme.textTheme.bodyMedium,
                                    ),
                                    const SizedBox(height: 12),
                                  ],
                                  if (report.reviewImageUrls != null && report.reviewImageUrls!.isNotEmpty) ...[
                                    Text(
                                      l10n.citizenReviewPhotos,
                                      style: theme.textTheme.labelMedium?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: theme.colorScheme.onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    SizedBox(
                                      height: 100,
                                      child: ListView.separated(
                                        scrollDirection: Axis.horizontal,
                                        itemCount: report.reviewImageUrls!.length,
                                        separatorBuilder: (context, index) => const SizedBox(width: 8),
                                        itemBuilder: (context, idx) {
                                          return GestureDetector(
                                            onTap: () {
                                              Navigator.of(context).push(
                                                MaterialPageRoute(
                                                  builder: (_) => FullscreenImageViewer(
                                                    imageUrls: report.reviewImageUrls!,
                                                    initialIndex: idx,
                                                  ),
                                                ),
                                              );
                                            },
                                            child: ClipRRect(
                                              borderRadius: BorderRadius.circular(10),
                                              child: Image.network(
                                                report.reviewImageUrls![idx],
                                                width: 100,
                                                height: 100,
                                                fit: BoxFit.cover,
                                                errorBuilder: (context, error, stackTrace) => Container(
                                                  width: 100,
                                                  height: 100,
                                                  color: theme.colorScheme.surfaceContainerHighest,
                                                  child: const Icon(Icons.broken_image),
                                                ),
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, stack) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(l10n.errorOccurred(error.toString()), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: () => ref.read(reportDetailProvider(widget.reportId).notifier).refresh(),
                child: Text(l10n.retryButton),
              ),
            ],
          ),
        ),
      ),
          ),
        ],
      ),
    );
  }
}

