import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/core/theme/app_semantic_colors.dart';
import 'package:mobile_shared/core/toast/toast_service.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:smartspace_admin/features/sos/application/sos_admin_providers.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/routes/router_path.dart';
import 'package:smartspace_admin/ui/layout/app_layout.dart';
import 'package:smartspace_admin/ui/screen/sos/sos_widgets.dart';
import 'package:smartspace_admin/ui/screen/sos/widgets/sos_mapbox_map.dart';
import 'package:smartspace_admin/ui/shared/image/person_avatar.dart';

/// Chi tiết một SOS: người gửi, Admin tiếp nhận (R15), xác minh (R16), vị trí & mở bản đồ riêng (R13/R14).
class SosDetailScreen extends ConsumerStatefulWidget {
  final String sosId;

  const SosDetailScreen({super.key, required this.sosId});

  @override
  ConsumerState<SosDetailScreen> createState() => _SosDetailScreenState();
}

enum _SosDetailBusyAction { acknowledge, resolve, verify }

class _SosDetailScreenState extends ConsumerState<SosDetailScreen> {
  _SosDetailBusyAction? _busyAction;

  bool get _busy => _busyAction != null;

  Future<void> _acknowledge() async {
    final l10n = AppLocalizations.of(context)!;
    setState(() => _busyAction = _SosDetailBusyAction.acknowledge);
    final error =
        await ref.read(sosAdminActionsProvider).acknowledge(widget.sosId);
    if (!mounted) return;
    setState(() => _busyAction = null);
    Toast.show(
      error == null ? ToastType.success : ToastType.error,
      error ?? l10n.sosAcknowledgedToast,
    );
  }

  Future<void> _resolve(SosAlertModel sos) async {
    final l10n = AppLocalizations.of(context)!;
    final result = await showSosVerificationDialog(
      context,
      senderName: sos.user.fullName,
      isSupplement: false,
    );
    if (result == null || !mounted) return;
    setState(() => _busyAction = _SosDetailBusyAction.resolve);
    final error = await ref.read(sosAdminActionsProvider).resolve(
          widget.sosId,
          falseAlarm: result.falseAlarm,
          note: result.note,
        );
    if (!mounted) return;
    setState(() => _busyAction = null);
    Toast.show(
      error == null ? ToastType.success : ToastType.error,
      error ?? l10n.sosResolvedToast,
    );
  }

  Future<void> _supplementVerify(SosAlertModel sos) async {
    final l10n = AppLocalizations.of(context)!;
    final result = await showSosVerificationDialog(
      context,
      senderName: sos.user.fullName,
      isSupplement: true,
    );
    if (result == null || !mounted) return;
    setState(() => _busyAction = _SosDetailBusyAction.verify);
    final error = await ref.read(sosAdminActionsProvider).verify(
          widget.sosId,
          falseAlarm: result.falseAlarm,
          note: result.note,
        );
    if (!mounted) return;
    setState(() => _busyAction = null);
    Toast.show(
      error == null ? ToastType.success : ToastType.error,
      error ?? l10n.sosVerifiedToast,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final async = ref.watch(sosDetailProvider(widget.sosId));
    final currentAdminAsync = ref.watch(currentAdminIdProvider);

    return AppLayout(
      customAppBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(RouterPath.sosCenter),
        ),
        title: Text(
          l10n.sosDetailTitle,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        elevation: 0,
      ),
      child: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l10n.sosLoadFailed, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () =>
                    ref.invalidate(sosDetailProvider(widget.sosId)),
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
        data: (sos) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 740),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _Header(sos: sos),
                if (sos.isOpen) ...[
                  const SizedBox(height: 16),
                  _Actions(
                    sos: sos,
                    currentAdminAsync: currentAdminAsync,
                    busyAction: _busyAction,
                    onAcknowledge: _acknowledge,
                    onResolve: () => _resolve(sos),
                  ),
                ] else ...[
                  const SizedBox(height: 16),
                  _VerificationSection(
                    sos: sos,
                    busy: _busy,
                    onSupplement: () => _supplementVerify(sos),
                  ),
                ],
                const SizedBox(height: 24),
                _LocationSection(sos: sos),
                if (sos.track.length > 1) ...[
                  const SizedBox(height: 24),
                  _TrackSection(sos: sos),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  final SosAlertModel sos;

  const _Header({required this.sos});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final urgent = sos.status == ESosStatus.active;
    final phone = sos.user.phone;

    final bgColor = urgent
        ? Color.alphaBlend(cs.error.withValues(alpha: 0.09), cs.surface)
        : cs.surface;
    final borderColor =
        urgent ? cs.error.withValues(alpha: 0.45) : cs.outlineVariant;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor, width: urgent ? 1.4 : 1.0),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PersonAvatar(
                avatarUrl: sos.user.avatarUrl,
                name: sos.user.fullName,
                radius: 24,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sos.user.fullName,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: cs.onSurface,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      l10n.sosSentAt(formatSosDateTime(context, sos.createdAt)),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
              SosStatusLabel(sos: sos),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              SosAssigneeChip(assignee: sos.acknowledgedBy),
              if (!sos.isOpen)
                SosVerificationBadge(status: sos.verificationStatus),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            l10n.sosNotifiedContacts(sos.notifiedContacts),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
          if (!sos.isOpen)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                l10n.sosEndedAt(formatSosDateTime(context, sos.resolvedAt)),
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: cs.onSurfaceVariant,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          if (sos.message != null && sos.message!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: cs.surfaceContainerLow,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                sos.message!,
                style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurface),
              ),
            ),
          ],
          if (phone != null && phone.isNotEmpty) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () => callSosPhone(context, phone),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(0, 44),
              ),
              icon: const Icon(Icons.call_outlined, size: 20),
              label: Text(
                l10n.sosCallSender(sos.user.fullName),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// R15: Khóa độc quyền tiếp nhận — nếu Admin khác đã tiếp nhận thì ẩn nút tiếp nhận & kết thúc.
class _Actions extends StatelessWidget {
  final SosAlertModel sos;
  final AsyncValue<String?> currentAdminAsync;
  final _SosDetailBusyAction? busyAction;
  final VoidCallback onAcknowledge;
  final VoidCallback onResolve;

  const _Actions({
    required this.sos,
    required this.currentAdminAsync,
    required this.busyAction,
    required this.onAcknowledge,
    required this.onResolve,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);

    final needsAck = sos.status == ESosStatus.active;
    final acceptedBy = sos.acknowledgedBy;
    final hasAssignee = acceptedBy != null && acceptedBy.id.isNotEmpty;
    final isAdminLoading = currentAdminAsync.isLoading;
    final currentAdminId = currentAdminAsync.valueOrNull;

    if (!needsAck && hasAssignee && isAdminLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 12),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.2),
          ),
        ),
      );
    }

    final isLockedByAnotherAdmin = !needsAck &&
        hasAssignee &&
        (currentAdminId == null || acceptedBy.id != currentAdminId);

    if (isLockedByAnotherAdmin) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Color.alphaBlend(
            semantic.info.withValues(alpha: 0.1),
            cs.surface,
          ),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: semantic.info.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            PersonAvatar(
              avatarUrl: acceptedBy.avatarUrl,
              name: acceptedBy.fullName,
              radius: 18,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.sosLockedByOtherAdminTitle,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: cs.onSurface,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    l10n.sosLockedByOtherAdminDesc(acceptedBy.fullName),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.lock_outline_rounded, color: semantic.info, size: 20),
          ],
        ),
      );
    }

    final anyBusy = busyAction != null;
    final ackBusy = busyAction == _SosDetailBusyAction.acknowledge;
    final resolveBusy = busyAction == _SosDetailBusyAction.resolve;

    return Row(
      children: [
        if (needsAck) ...[
          Expanded(
            child: FilledButton(
              onPressed: anyBusy ? null : onAcknowledge,
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
              ),
              child: ackBusy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(l10n.sosAcknowledge),
            ),
          ),
          const SizedBox(width: 12),
        ],
        Expanded(
          child: needsAck
              ? OutlinedButton(
                  onPressed: anyBusy ? null : onResolve,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: resolveBusy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.sosResolve),
                )
              : FilledButton(
                  onPressed: anyBusy ? null : onResolve,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(48),
                  ),
                  child: resolveBusy
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(l10n.sosResolve),
                ),
        ),
      ],
    );
  }
}

/// R16: Hiển thị lý do đóng của Client + thông tin xác minh Admin hoặc nút bổ sung xác minh.
class _VerificationSection extends StatelessWidget {
  final SosAlertModel sos;
  final bool busy;
  final VoidCallback onSupplement;

  const _VerificationSection({
    required this.sos,
    required this.busy,
    required this.onSupplement,
  });

  String _clientReasonLabel(
    AppLocalizations l10n,
    ESosClientCloseReason reason,
  ) {
    return switch (reason) {
      ESosClientCloseReason.nowSafe => l10n.sosClientReasonNowSafe,
      ESosClientCloseReason.falseAlarm => l10n.sosClientReasonFalseAlarm,
      ESosClientCloseReason.other => l10n.sosClientReasonOther,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (sos.clientCloseReason != null ||
            (sos.clientCloseNote != null &&
                sos.clientCloseNote!.trim().isNotEmpty)) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.sosClientCloseSectionTitle,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                ),
                if (sos.clientCloseReason != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _clientReasonLabel(l10n, sos.clientCloseReason!),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: cs.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
                if (sos.clientCloseNote != null &&
                    sos.clientCloseNote!.trim().isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    sos.clientCloseNote!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
        ],

        if (sos.needsAdminVerification)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Color.alphaBlend(
                semantic.warning.withValues(alpha: 0.12),
                cs.surface,
              ),
              borderRadius: BorderRadius.circular(14),
              border:
                  Border.all(color: semantic.warning.withValues(alpha: 0.45)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.fact_check_outlined,
                      color: sosWarningForeground(context),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.sosVerifyNeededCardTitle,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.sosVerifyNeededCardDesc,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: cs.surface.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.help_outline_rounded,
                            size: 16,
                            color: semantic.info,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              l10n.sosVerifyGuideTitle,
                              style: theme.textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                                color: cs.onSurface,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      for (final bullet in [
                        l10n.sosVerifyGuideBulletPurpose,
                        l10n.sosVerifyGuideBulletImpact,
                        l10n.sosVerifyGuideBulletOptionalNote,
                      ])
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '• ',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: cs.onSurfaceVariant,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  bullet,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: cs.onSurfaceVariant,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: busy ? null : onSupplement,
                  style: FilledButton.styleFrom(
                    minimumSize: const Size.fromHeight(44),
                  ),
                  icon: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.verified_outlined, size: 18),
                  label: Text(l10n.sosVerifySupplementButton),
                ),
              ],
            ),
          )
        else
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: cs.surface,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: cs.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        l10n.sosVerificationSectionTitle,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                        ),
                      ),
                    ),
                    SosVerificationBadge(status: sos.verificationStatus),
                  ],
                ),
                if (sos.verifiedBy != null) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      PersonAvatar(
                        avatarUrl: sos.verifiedBy!.avatarUrl,
                        name: sos.verifiedBy!.fullName,
                        radius: 14,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          l10n.sosVerifiedByLine(
                            sos.verifiedBy!.fullName,
                            formatSosDateTime(context, sos.verifiedAt),
                          ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if ((sos.verificationNote ?? sos.resolutionNote) != null &&
                    (sos.verificationNote ?? sos.resolutionNote)!
                        .trim()
                        .isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Text(
                    (sos.verificationNote ?? sos.resolutionNote)!,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: cs.onSurface,
                    ),
                  ),
                ],
              ],
            ),
          ),
      ],
    );
  }
}

class _LocationSection extends StatelessWidget {
  final SosAlertModel sos;

  const _LocationSection({required this.sos});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final accuracy = sos.accuracy;
    final lost = sosSignalLost(sos);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          lost
              ? l10n.sosSignalLost(formatSosDateTime(context, sos.lastLocationAt))
              : l10n.sosLocationUpdatedAt(
                  formatSosDateTime(context, sos.lastLocationAt),
                ),
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w600,
            color: lost
                ? theme.colorScheme.error
                : theme.colorScheme.onSurface,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          '${sos.latitude.toStringAsFixed(6)}, ${sos.longitude.toStringAsFixed(6)}'
          '${accuracy != null ? ' · ${l10n.sosAccuracy(accuracy.round())}' : ''}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 12),
        SosMapboxCard(
          sos: sos,
          height: 300,
          onTap: () => _openMap(context, sos),
          tapTooltip: l10n.sosOpenMap,
        ),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            // R0 + R13: context.push sang màn hình bản đồ Mapbox độc lập (không mở Dialog)
            final openMapBtn = FilledButton.tonalIcon(
              onPressed: () => _openMap(context, sos),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
              ),
              icon: const Icon(Icons.map_outlined, size: 18),
              label: Text(
                l10n.sosOpenMap,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            );
            final directionsBtn = OutlinedButton.icon(
              onPressed: () => openSosGoogleMapsDirections(
                context,
                destLat: sos.latitude,
                destLng: sos.longitude,
              ),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
              ),
              icon: const Icon(Icons.directions_rounded, size: 18),
              label: Text(
                l10n.sosMapNavigateGoogleMaps,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            );

            if (constraints.maxWidth >= 460) {
              return Row(
                children: [
                  Expanded(child: openMapBtn),
                  const SizedBox(width: 10),
                  Expanded(child: directionsBtn),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                openMapBtn,
                const SizedBox(height: 10),
                directionsBtn,
              ],
            );
          },
        ),
      ],
    );
  }

  void _openMap(BuildContext context, SosAlertModel sos) {
    context.push(RouterPath.sosMapWithId(sos.id), extra: sos);
  }
}

class _TrackSection extends StatelessWidget {
  static const int _shown = 10;

  final SosAlertModel sos;

  const _TrackSection({required this.sos});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final points = sos.track.take(_shown).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.sosTrackTitle,
          style:
              theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 8),
        for (final p in points)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Row(
              children: [
                SizedBox(
                  width: 120,
                  child: Text(
                    formatSosDateTime(context, p.recordedAt),
                    style: theme.textTheme.bodySmall?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
                Expanded(
                  child: Text(
                    '${p.latitude.toStringAsFixed(5)}, ${p.longitude.toStringAsFixed(5)}',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
