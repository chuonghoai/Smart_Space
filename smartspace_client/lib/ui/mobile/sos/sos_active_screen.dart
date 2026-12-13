import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/core/toast/toast_service.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:smartspace_client/features/sos/providers/sos_provider.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/routes/router_path.dart';
import 'package:smartspace_client/ui/mobile/sos/widgets/sos_close_reason_sheet.dart';
import 'package:smartspace_client/ui/mobile/sos/widgets/sos_widgets.dart';

/// SOS của chính người dùng:
/// - Hiển thị trạng thái tiếp nhận + avatar & tên Admin phụ trách (R3).
/// - Khi Admin hoàn tất SOS: tự động đóng màn SOS & trả về Home kèm hộp thoại ghi chú (R4).
/// - Khi Client chủ động kết thúc: mở biểu mẫu nhập lý do kết thúc (R5).
/// - Điều hướng hoàn toàn bằng `context.pop` / `context.push` (R0).
class MobileSosActiveScreen extends ConsumerStatefulWidget {
  const MobileSosActiveScreen({super.key});

  @override
  ConsumerState<MobileSosActiveScreen> createState() => _MobileSosActiveScreenState();
}

class _MobileSosActiveScreenState extends ConsumerState<MobileSosActiveScreen> {
  bool _trackingRequested = false;
  bool _navigatedBackOnAdminClose = false;

  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      final notifier = ref.read(sosProvider.notifier);
      if (ref.read(sosProvider).sos == null) {
        await notifier.loadActive();
      }
      if (mounted && ref.read(sosProvider).adminCompletedSos != null) {
        _returnToHome();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _startTracking();
  }

  void _startTracking() {
    if (_trackingRequested) return;
    final l10n = AppLocalizations.of(context)!;
    _trackingRequested = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(sosProvider.notifier).ensureTracking(
            notificationTitle: l10n.sosTrackingNotifTitle,
            notificationText: l10n.sosTrackingNotifText,
          );
    });
  }

  void _returnToHome() {
    if (!mounted || _navigatedBackOnAdminClose) return;
    _navigatedBackOnAdminClose = true;
    ref.read(sosProvider.notifier).clearClosed();
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      Navigator.of(context).popUntil((r) => r == route);
    }
    if (!mounted) return;
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RouterPath.home);
    }
  }

  Future<void> _closeByClient() async {
    final l10n = AppLocalizations.of(context)!;
    final result = await showSosCloseReasonSheet(context);
    if (result == null || !mounted) return;
    final res = await ref.read(sosProvider.notifier).markSafe(
          reasonType: result.reasonType,
          reasonNote: result.reasonNote,
        );
    if (!mounted) return;
    if (res.success) {
      Toast.show(ToastType.success, l10n.sosClosedSuccessToast);
      _returnToHome();
    } else {
      Toast.show(ToastType.error, res.message.isNotEmpty ? res.message : l10n.genericError);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final state = ref.watch(sosProvider);
    final sos = state.sos;

    ref.listen<SosState>(sosProvider, (previous, next) {
      if (next.hasOpen && !(previous?.hasOpen ?? false)) {
        ref.read(sosProvider.notifier).ensureTracking(
              notificationTitle: l10n.sosTrackingNotifTitle,
              notificationText: l10n.sosTrackingNotifText,
            );
      }
      // R4: Admin đã hoàn tất SOS -> tự động đóng màn SOS đang hoạt động và quay về Home
      if (next.adminCompletedSos != null &&
          next.adminCompletedSos?.id != previous?.adminCompletedSos?.id) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _returnToHome();
        });
      }
    });

    if (sos == null) {
      return Scaffold(
        appBar: AppBar(title: Text(l10n.sosActiveTitle)),
        body: state.isLoaded
            ? Center(
                child: FilledButton(
                  onPressed: _returnToHome,
                  child: Text(l10n.sosBackHome),
                ),
              )
            : const Center(child: CircularProgressIndicator()),
      );
    }

    final open = sos.isOpen;
    return Scaffold(
      appBar: AppBar(title: Text(open ? l10n.sosActiveTitle : l10n.sosEndedTitle)),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          open ? _OpenPanel(sos: sos, lastSentAt: state.lastSentAt) : _ClosedPanel(sos: sos),
          if (open) ...[
            const SizedBox(height: 28),
            Text(
              l10n.sosCallEmergency,
              style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 12),
            const SosEmergencyNumbers(),
          ],
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: open
            ? FilledButton.icon(
                onPressed: state.isEnding ? null : _closeByClient,
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                icon: state.isEnding
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.verified_user_outlined),
                label: Text(l10n.sosImSafe),
              )
            : FilledButton(
                onPressed: _returnToHome,
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
                child: Text(l10n.sosBackHome),
              ),
      ),
    );
  }
}

class _OpenPanel extends StatelessWidget {
  final SosAlertModel sos;
  final DateTime? lastSentAt;

  const _OpenPanel({required this.sos, required this.lastSentAt});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final ack = sos.acknowledgedBy;

    return Semantics(
      liveRegion: true,
      child: SosStatusPanel(
        open: true,
        title: ack != null
            ? l10n.sosAcknowledgedBy(ack.fullName)
            : l10n.sosWaitingAck(sos.notifiedContacts),
        details: [
          if (ack != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surface.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.error.withValues(alpha: 0.25)),
              ),
              child: SosAssignedAdminTile(
                admin: ack,
                label: l10n.sosAssignedAdminLabel,
                subtitle: sos.acknowledgedAt != null
                    ? formatSosDateTime(context, sos.acknowledgedAt)
                    : null,
              ),
            ),
            const SizedBox(height: 8),
          ],
          SosStatusLine(l10n.sosSharingLocation, icon: Icons.my_location),
          SosStatusLine(
            l10n.sosLocationUpdatedAt(formatSosTime(context, sos.lastLocationAt ?? lastSentAt)),
            icon: Icons.schedule,
          ),
        ],
      ),
    );
  }
}

class _ClosedPanel extends StatelessWidget {
  final SosAlertModel sos;

  const _ClosedPanel({required this.sos});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final bySelf = sos.resolution == ESosResolution.safeByUser || sos.resolvedBy?.id == sos.user.id;
    final note = sos.resolutionNote?.trim();
    return SosStatusPanel(
      open: false,
      title: l10n.sosEndedTitle,
      details: [
        SosStatusLine(bySelf ? l10n.sosEndedSafe : l10n.sosEndedByAdmin),
        if (note != null && note.isNotEmpty)
          SosStatusLine('${l10n.sosAdminNoteLabel}: $note', icon: Icons.notes_rounded),
      ],
    );
  }
}
