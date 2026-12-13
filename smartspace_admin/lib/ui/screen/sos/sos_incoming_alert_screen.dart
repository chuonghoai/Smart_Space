import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:smartspace_admin/features/sos/application/sos_admin_providers.dart';
import 'package:smartspace_admin/features/sos/services/admin_sos_alert_service.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/routes/router_path.dart';
import 'package:smartspace_admin/ui/screen/sos/sos_widgets.dart';
import 'package:smartspace_admin/ui/screen/sos/widgets/sos_mapbox_map.dart';
import 'package:smartspace_admin/ui/shared/image/person_avatar.dart';

/// Màn hình cảnh báo SOS cỡ lớn bật ngay khi Client gửi SOS mới (R9/R10).
/// Hiển thị: thông tin người gửi, tọa độ, bản đồ Mapbox xem trước và nút quay lại Home Admin.
class SosIncomingAlertScreen extends ConsumerStatefulWidget {
  final String sosId;
  final SosIncomingAlertPayload? initialPayload;

  const SosIncomingAlertScreen({
    super.key,
    required this.sosId,
    this.initialPayload,
  });

  @override
  ConsumerState<SosIncomingAlertScreen> createState() =>
      _SosIncomingAlertScreenState();
}

class _SosIncomingAlertScreenState
    extends ConsumerState<SosIncomingAlertScreen> {
  @override
  void initState() {
    super.initState();
    adminSosAlertService.setEmergencyLockscreenFlags(true);
  }

  @override
  void dispose() {
    adminSosAlertService.markAlertDismissed(widget.sosId);
    super.dispose();
  }

  void _backToAdminHome() {
    adminSosAlertService.markAlertDismissed(widget.sosId);
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(RouterPath.home);
    }
  }

  void _openDetail() {
    adminSosAlertService.markAlertDismissed(widget.sosId);
    context.pushReplacement(RouterPath.sosDetailWithId(widget.sosId));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    final detailAsync = ref.watch(sosDetailProvider(widget.sosId));
    final SosAlertModel? sos = detailAsync.valueOrNull ??
        widget.initialPayload?.toPreviewAlertModel();

    return Scaffold(
      backgroundColor: theme.scaffoldBackgroundColor,
      body: SafeArea(
        child: sos == null
            ? detailAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (_, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(l10n.sosLoadFailed,
                            style: theme.textTheme.bodyLarge),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _backToAdminHome,
                          icon: const Icon(Icons.arrow_back_rounded),
                          label: Text(l10n.sosIncomingBackHome),
                        ),
                      ],
                    ),
                  ),
                ),
                data: (_) => const SizedBox.shrink(),
              )
            : Column(
                children: [
                  // Header cảnh báo đỏ nổi bật, độ tương phản chuẩn Light/Dark
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                    color: cs.error,
                    child: Row(
                      children: [
                        Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: cs.onError.withValues(alpha: 0.16),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.emergency_rounded,
                            color: cs.onError,
                            size: 26,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.sosIncomingAlertHeader,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  color: cs.onError,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                l10n.sosIncomingAlertSubtitle(
                                  sos.user.fullName.isEmpty
                                      ? l10n.user
                                      : sos.user.fullName,
                                ),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: cs.onError.withValues(alpha: 0.92),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: l10n.sosIncomingBackHome,
                          onPressed: _backToAdminHome,
                          icon: Icon(Icons.close_rounded, color: cs.onError),
                        ),
                      ],
                    ),
                  ),

                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: ListView(
                          padding: const EdgeInsets.all(16),
                          children: [
                            // Card thông tin người gửi SOS
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: cs.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: cs.error.withValues(alpha: 0.4),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      PersonAvatar(
                                        avatarUrl: sos.user.avatarUrl,
                                        name: sos.user.fullName.isEmpty
                                            ? l10n.user
                                            : sos.user.fullName,
                                        radius: 26,
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              sos.user.fullName.isEmpty
                                                  ? l10n.user
                                                  : sos.user.fullName,
                                              style: theme.textTheme.titleMedium
                                                  ?.copyWith(
                                                fontWeight: FontWeight.w700,
                                                color: cs.onSurface,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              l10n.sosSentAt(
                                                formatSosDateTime(
                                                  context,
                                                  sos.createdAt,
                                                ),
                                              ),
                                              style: theme.textTheme.bodySmall
                                                  ?.copyWith(
                                                color: cs.onSurfaceVariant,
                                                fontFeatures: const [
                                                  FontFeature.tabularFigures(),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      SosStatusLabel(sos: sos),
                                    ],
                                  ),
                                  if (sos.user.phone != null &&
                                      sos.user.phone!.trim().isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    Row(
                                      children: [
                                        Icon(
                                          Icons.phone_outlined,
                                          size: 18,
                                          color: cs.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            sos.user.phone!,
                                            style: theme.textTheme.bodyMedium
                                                ?.copyWith(
                                              fontWeight: FontWeight.w600,
                                              color: cs.onSurface,
                                              fontFeatures: const [
                                                FontFeature.tabularFigures(),
                                              ],
                                            ),
                                          ),
                                        ),
                                        OutlinedButton.icon(
                                          onPressed: () => callSosPhone(
                                            context,
                                            sos.user.phone,
                                          ),
                                          icon: const Icon(Icons.call_outlined,
                                              size: 16),
                                          label: Text(l10n.callUser),
                                        ),
                                      ],
                                    ),
                                  ],
                                  if (sos.message != null &&
                                      sos.message!.trim().isNotEmpty) ...[
                                    const SizedBox(height: 12),
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: cs.surfaceContainerLow,
                                        borderRadius: BorderRadius.circular(10),
                                      ),
                                      child: Text(
                                        sos.message!,
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(color: cs.onSurface),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: 14),

                            // Card tọa độ người gửi + Mapbox preview (R10/R14)
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: cs.surface,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: cs.outlineVariant),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        Icons.location_on_outlined,
                                        size: 18,
                                        color: cs.error,
                                      ),
                                      const SizedBox(width: 6),
                                      Text(
                                        l10n.sosIncomingCoordinatesLabel,
                                        style: theme.textTheme.titleSmall
                                            ?.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: cs.onSurface,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  SelectableText(
                                    '${sos.latitude.toStringAsFixed(6)}, ${sos.longitude.toStringAsFixed(6)}'
                                    '${sos.accuracy != null ? ' · ${l10n.sosAccuracy(sos.accuracy!.round())}' : ''}',
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: cs.onSurface,
                                      fontWeight: FontWeight.w600,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  SosMapboxCard(sos: sos, height: 280),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // Thanh thao tác dưới: Quay lại Home Admin + Xem chi tiết
                  Container(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    decoration: BoxDecoration(
                      color: cs.surface,
                      border: Border(top: BorderSide(color: cs.outlineVariant)),
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 760),
                        child: Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: _backToAdminHome,
                                style: OutlinedButton.styleFrom(
                                  minimumSize: const Size.fromHeight(48),
                                ),
                                icon: const Icon(Icons.arrow_back_rounded),
                                label: Text(l10n.sosIncomingBackHome),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: FilledButton.icon(
                                onPressed: _openDetail,
                                style: FilledButton.styleFrom(
                                  backgroundColor: cs.error,
                                  foregroundColor: cs.onError,
                                  minimumSize: const Size.fromHeight(48),
                                ),
                                icon: const Icon(Icons.open_in_new_rounded),
                                label: Text(l10n.sosIncomingViewDetail),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
