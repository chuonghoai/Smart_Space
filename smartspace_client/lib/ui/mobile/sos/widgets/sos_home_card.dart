import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/core/toast/toast_service.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:smartspace_client/features/sos/providers/sos_provider.dart';
import 'package:smartspace_client/features/sos/services/sos_location_service_helper.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/routes/router_path.dart';
import 'package:smartspace_client/ui/mobile/sos/widgets/sos_slide_button.dart';
import 'package:smartspace_client/ui/mobile/sos/widgets/sos_widgets.dart';

/// Khối SOS ở trang chủ:
/// - Chưa có SOS: thanh trượt kiểm tra GPS native trước khi vào đếm ngược (R2).
/// - Đang có SOS: banner đỏ mở rộng cập nhật realtime, hiển thị avatar + tên Admin phụ trách (R3).
/// - Khi Admin hoàn tất SOS: tự hiển thị hộp thoại thông báo + ghi chú của Admin ngay trên Home (R4).
class SosHomeCard extends ConsumerStatefulWidget {
  const SosHomeCard({super.key});

  @override
  ConsumerState<SosHomeCard> createState() => _SosHomeCardState();
}

class _SosHomeCardState extends ConsumerState<SosHomeCard> {
  bool _checkingLocation = false;
  bool _showingCompletedDialog = false;
  GoRouterDelegate? _routerDelegate;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      if (!ref.read(sosProvider).isLoaded) {
        await ref.read(sosProvider.notifier).loadActive();
      }
      _resumeTracking();
      _maybeShowPendingAdminCompletion();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final delegate = GoRouter.maybeOf(context)?.routerDelegate;
    if (_routerDelegate != delegate) {
      _routerDelegate?.removeListener(_onRouteChanged);
      _routerDelegate = delegate;
      _routerDelegate?.addListener(_onRouteChanged);
    }
    _scheduleAdminCompletionCheck();
  }

  @override
  void dispose() {
    _routerDelegate?.removeListener(_onRouteChanged);
    super.dispose();
  }

  void _onRouteChanged() {
    _scheduleAdminCompletionCheck();
  }

  void _scheduleAdminCompletionCheck() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _maybeShowPendingAdminCompletion();
    });
  }

  void _resumeTracking() {
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    ref.read(sosProvider.notifier).ensureTracking(
          notificationTitle: l10n.sosTrackingNotifTitle,
          notificationText: l10n.sosTrackingNotifText,
        );
  }

  bool get _isRouteCurrent {
    final route = ModalRoute.of(context);
    return route == null || route.isCurrent;
  }

  void _maybeShowPendingAdminCompletion() {
    if (!mounted || _showingCompletedDialog || !_isRouteCurrent) return;
    final pending = ref.read(sosProvider).adminCompletedSos;
    if (pending == null) return;
    _presentAdminCompletion(pending);
  }

  Future<void> _presentAdminCompletion(SosAlertModel sos) async {
    if (!mounted || _showingCompletedDialog || !_isRouteCurrent) return;
    final consumed = ref.read(sosProvider.notifier).consumeAdminCompletion();
    if (consumed == null) return;
    _showingCompletedDialog = true;
    try {
      await showSosAdminCompletedDialog(context, consumed);
    } finally {
      _showingCompletedDialog = false;
    }
  }

  Future<void> _onSosActivated() async {
    if (_checkingLocation) return;
    _checkingLocation = true;
    try {
      final status = await SosLocationServiceHelper.ensureLocationEnabled();
      if (!mounted) return;
      final l10n = AppLocalizations.of(context)!;
      switch (status) {
        case LocationEnableStatus.enabled:
          context.push(RouterPath.sosCountdown);
          break;
        case LocationEnableStatus.denied:
          Toast.show(ToastType.warning, l10n.sosLocationRequiredToSend);
          break;
        case LocationEnableStatus.unavailable:
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(l10n.sosLocationRequiredToSend),
              action: SnackBarAction(
                label: l10n.sosTurnOnLocation,
                onPressed: () => SosLocationServiceHelper.openLocationSettings(),
              ),
            ),
          );
          break;
      }
    } finally {
      _checkingLocation = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final state = ref.watch(sosProvider);
    final sos = state.sos;

    ref.listen<SosAlertModel?>(
      sosProvider.select((s) => s.adminCompletedSos),
      (previous, next) {
        if (next != null && next.id != previous?.id) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _presentAdminCompletion(next);
          });
        }
      },
    );

    if (state.hasOpen && sos != null) {
      return _ActiveSosHomeBanner(
        sos: sos,
        lastSentAt: state.lastSentAt,
        onTap: () => context.push(RouterPath.sosActive),
      );
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: scheme.error.withValues(alpha: 0.3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: scheme.error,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  l10n.sosSlideSemantics,
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: scheme.onSurface,
                    fontWeight: FontWeight.w700,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              TextButton.icon(
                onPressed: () => context.push(RouterPath.emergencyContacts),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  minimumSize: const Size(48, 48),
                  tapTargetSize: MaterialTapTargetSize.padded,
                ),
                icon: Icon(
                  Icons.contact_phone_outlined,
                  size: 16,
                  color: scheme.primary,
                ),
                label: Text(
                  l10n.emergencyContacts,
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          SosSlideButton(onActivated: _onSosActivated),
          const SizedBox(height: 6),
          Text(
            l10n.sosSlideHint,
            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}

/// Banner đỏ SOS đang hoạt động cỡ lớn trên Trang chủ (R3):
/// cập nhật realtime trạng thái & hiển thị rõ avatar + tên Quản trị viên phụ trách.
class _ActiveSosHomeBanner extends StatelessWidget {
  final SosAlertModel sos;
  final DateTime? lastSentAt;
  final VoidCallback onTap;

  const _ActiveSosHomeBanner({
    required this.sos,
    required this.lastSentAt,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final ack = sos.acknowledgedBy;

    return Semantics(
      liveRegion: true,
      button: true,
      label: l10n.sosActiveBanner,
      child: Material(
        color: scheme.errorContainer,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: scheme.error.withValues(alpha: 0.55), width: 1.4),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: scheme.error,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.sos_rounded, color: scheme.onError, size: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.sosActiveBanner,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: scheme.onErrorContainer,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 4),
                          SosStatusChip(sos: sos, onUrgentSurface: true),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: scheme.onErrorContainer, size: 26),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: scheme.surface.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: scheme.error.withValues(alpha: 0.28)),
                  ),
                  child: ack != null
                      ? SosAssignedAdminTile(
                          admin: ack,
                          label: l10n.sosAssignedAdminLabel,
                          subtitle: l10n.sosAcknowledgedBy(ack.fullName),
                          avatarSize: 42,
                        )
                      : Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: scheme.error.withValues(alpha: 0.14),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.support_agent_rounded,
                                color: scheme.error,
                                size: 22,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    l10n.sosWaitingForAdminShort,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: scheme.onSurface,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    l10n.sosNotifiedContactsCount(sos.notifiedContacts),
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Icon(Icons.my_location_rounded, size: 15, color: scheme.onErrorContainer),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.sosLocationUpdatedAt(formatSosTime(context, sos.lastLocationAt ?? lastSentAt)),
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onErrorContainer,
                          fontWeight: FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      l10n.sosActiveBannerHint,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onErrorContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
