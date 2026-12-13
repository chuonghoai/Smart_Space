import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/core/theme/app_semantic_colors.dart';
import 'package:mobile_shared/core/toast/toast_service.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:smartspace_client/features/sos/providers/sos_detail_provider.dart';
import 'package:smartspace_client/features/sos/providers/sos_provider.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/routes/router_path.dart';
import 'package:smartspace_client/ui/mobile/sos/widgets/sos_close_reason_sheet.dart';
import 'package:smartspace_client/ui/mobile/sos/widgets/sos_mapbox_view.dart';
import 'package:smartspace_client/ui/mobile/sos/widgets/sos_widgets.dart';

/// Màn hình Chi tiết SOS của Client (R8), tham khảo bố cục màn Chi tiết SOS của Admin:
/// - Thẻ trạng thái đầu trang
/// - Thẻ Quản trị viên phụ trách hiển thị rõ avatar + tên
/// - Tiến trình xử lý, lý do kết thúc của Client, kết quả xác minh & ghi chú Admin
/// - Bản đồ Mapbox + lịch sử tọa độ di chuyển
class MobileSosDetailScreen extends ConsumerStatefulWidget {
  final String sosId;

  const MobileSosDetailScreen({super.key, required this.sosId});

  @override
  ConsumerState<MobileSosDetailScreen> createState() => _MobileSosDetailScreenState();
}

class _MobileSosDetailScreenState extends ConsumerState<MobileSosDetailScreen> {
  Future<void> _closeOpenSos(SosAlertModel sos) async {
    final l10n = AppLocalizations.of(context)!;
    final result = await showSosCloseReasonSheet(context);
    if (result == null || !mounted) return;

    final active = ref.read(sosProvider).sos;
    if (active == null || active.id != sos.id) {
      ref.read(sosProvider.notifier).syncOwn(sos);
    }

    final res = await ref.read(sosProvider.notifier).markSafe(
          reasonType: result.reasonType,
          reasonNote: result.reasonNote,
        );
    if (!mounted) return;
    if (res.success) {
      Toast.show(ToastType.success, l10n.sosClosedSuccessToast);
      await ref.read(sosDetailProvider(widget.sosId).notifier).load(silent: true);
    } else {
      Toast.show(
        ToastType.error,
        sanitizeSosErrorMessage(res.message, fallback: l10n.genericError),
      );
      await ref.read(sosDetailProvider(widget.sosId).notifier).load(silent: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final detailState = ref.watch(sosDetailProvider(widget.sosId));
    final isEnding = ref.watch(sosProvider.select((s) => s.isEnding));
    final sos = detailState.sos;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.sosDetailTitle),
        centerTitle: true,
      ),
      body: _buildBody(context, theme, l10n, detailState),
      bottomNavigationBar: sos != null && sos.isOpen
          ? SafeArea(
              minimum: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: FilledButton.icon(
                onPressed: isEnding ? null : () => _closeOpenSos(sos),
                style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52)),
                icon: isEnding
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.verified_user_outlined),
                label: Text(l10n.sosImSafe),
              ),
            )
          : null,
    );
  }

  Widget _buildBody(
    BuildContext context,
    ThemeData theme,
    AppLocalizations l10n,
    SosDetailState state,
  ) {
    final sos = state.sos;
    if (sos == null) {
      if (state.isLoading) {
        return const Center(child: CircularProgressIndicator());
      }
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                sanitizeSosErrorMessage(state.error, fallback: l10n.sosLoadFailed),
                style: theme.textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => ref.read(sosDetailProvider(widget.sosId).notifier).load(),
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => ref.read(sosDetailProvider(widget.sosId).notifier).load(silent: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          _HeaderCard(sos: sos),
          const SizedBox(height: 16),
          _AssignedAdminCard(sos: sos),
          const SizedBox(height: 16),
          _TimelineAndNotesCard(sos: sos),
          const SizedBox(height: 20),
          _LocationSection(sos: sos),
          if (sos.track.length > 1) ...[
            const SizedBox(height: 20),
            _TrackSection(sos: sos),
          ],
          if (sos.isOpen) ...[
            const SizedBox(height: 24),
            Text(
              l10n.sosCallEmergency,
              style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 10),
            const SosEmergencyNumbers(),
          ],
        ],
      ),
    );
  }
}

class _HeaderCard extends StatelessWidget {
  final SosAlertModel sos;

  const _HeaderCard({required this.sos});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);
    final urgent = sos.status == ESosStatus.active;
    final foreground = urgent ? scheme.onErrorContainer : scheme.onSurface;
    final muted = urgent ? scheme.onErrorContainer.withValues(alpha: 0.85) : scheme.onSurfaceVariant;

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: urgent ? scheme.errorContainer : scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: urgent ? scheme.error.withValues(alpha: 0.45) : scheme.outlineVariant,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: sos.isOpen ? scheme.error : scheme.surfaceContainerHighest,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  sos.isOpen ? Icons.sos_rounded : Icons.check_circle_outline_rounded,
                  color: sos.isOpen ? scheme.onError : semantic.success,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  sos.isOpen ? l10n.sosActiveTitle : l10n.sosEndedTitle,
                  style: theme.textTheme.titleLarge?.copyWith(
                    color: foreground,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              SosStatusChip(sos: sos, onUrgentSurface: urgent),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            l10n.sosSentAt(formatSosDateTime(context, sos.createdAt)),
            style: theme.textTheme.bodyMedium?.copyWith(
              color: muted,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            l10n.sosNotifiedContactsCount(sos.notifiedContacts),
            style: theme.textTheme.bodyMedium?.copyWith(color: muted),
          ),
          if (!sos.isOpen && sos.resolvedAt != null) ...[
            const SizedBox(height: 4),
            Text(
              l10n.sosEndedAt(formatSosDateTime(context, sos.resolvedAt)),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: muted,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _AssignedAdminCard extends StatelessWidget {
  final SosAlertModel sos;

  const _AssignedAdminCard({required this.sos});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final admin = resolveSosAssignedAdmin(sos);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.sosAssignedAdminLabel,
            style: theme.textTheme.labelLarge?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          if (admin != null)
            SosAssignedAdminTile(
              admin: admin,
              subtitle: sos.acknowledgedAt != null
                  ? l10n.sosTimelineAcknowledged(admin.fullName)
                  : null,
              avatarSize: 46,
            )
          else
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.support_agent_rounded, color: scheme.onSurfaceVariant, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    l10n.sosHistoryAwaitingAdmin,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}

class _TimelineAndNotesCard extends StatelessWidget {
  final SosAlertModel sos;

  const _TimelineAndNotesCard({required this.sos});

  String? _clientReasonText(AppLocalizations l10n) {
    return switch (sos.clientCloseReason) {
      ESosClientCloseReason.nowSafe => l10n.sosCloseReasonSafe,
      ESosClientCloseReason.falseAlarm => l10n.sosCloseReasonFalseAlarm,
      ESosClientCloseReason.other => l10n.sosCloseReasonOther,
      null => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);

    final clientReason = _clientReasonText(l10n);
    final clientNote = sos.clientCloseNote?.trim();
    final resolutionNote = sos.resolutionNote?.trim();
    final verificationNote = sos.verificationNote?.trim();
    final adminNotes = <String>[
      if (resolutionNote != null && resolutionNote.isNotEmpty) resolutionNote,
      if (verificationNote != null &&
          verificationNote.isNotEmpty &&
          verificationNote != resolutionNote)
        verificationNote,
    ];

    final (Color verColor, String verLabel) = switch (sos.verificationStatus) {
      ESosVerificationStatus.realSos => (semantic.success, l10n.sosVerificationReal),
      ESosVerificationStatus.falseAlarm => (semantic.warning, l10n.sosVerificationFalse),
      ESosVerificationStatus.unverified => (scheme.onSurfaceVariant, l10n.sosVerificationPending),
    };

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.sosTimelineTitle,
            style: theme.textTheme.titleSmall?.copyWith(
              color: scheme.onSurface,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          _TimelineRow(
            dotColor: scheme.error,
            title: l10n.sosTimelineCreated,
            time: formatSosDateTime(context, sos.createdAt),
            showLine: sos.acknowledgedAt != null || sos.resolvedAt != null,
          ),
          if (sos.acknowledgedAt != null && sos.acknowledgedBy != null)
            _TimelineRow(
              dotColor: semantic.warning,
              title: l10n.sosTimelineAcknowledged(sos.acknowledgedBy!.fullName),
              time: formatSosDateTime(context, sos.acknowledgedAt),
              showLine: sos.resolvedAt != null,
            ),
          if (!sos.isOpen && sos.resolvedAt != null)
            _TimelineRow(
              dotColor: semantic.success,
              title: (sos.resolution == ESosResolution.safeByUser || sos.resolvedBy?.id == sos.user.id)
                  ? l10n.sosTimelineResolvedByClient
                  : l10n.sosTimelineResolvedByAdmin(
                      (sos.resolvedBy ?? sos.acknowledgedBy)?.fullName ?? l10n.sosAssignedAdminLabel,
                    ),
              time: formatSosDateTime(context, sos.resolvedAt),
              showLine: false,
            ),
          if (clientReason != null || (clientNote != null && clientNote.isNotEmpty)) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: scheme.outlineVariant),
            const SizedBox(height: 12),
            Text(
              l10n.sosClientReasonLabel,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            if (clientReason != null)
              Text(
                clientReason,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurface,
                  fontWeight: FontWeight.w600,
                ),
              ),
            if (clientNote != null && clientNote.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(
                clientNote,
                style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
              ),
            ],
          ],
          if (!sos.isOpen) ...[
            const SizedBox(height: 12),
            Divider(height: 1, color: scheme.outlineVariant),
            const SizedBox(height: 12),
            Text(
              l10n.sosVerificationLabel,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(color: verColor, shape: BoxShape.circle),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    verLabel,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ],
          if (adminNotes.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              l10n.sosAdminNoteLabel,
              style: theme.textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            for (var i = 0; i < adminNotes.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: scheme.outlineVariant),
                ),
                child: Text(
                  adminNotes[i],
                  style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurface),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _TimelineRow extends StatelessWidget {
  final Color dotColor;
  final String title;
  final String time;
  final bool showLine;

  const _TimelineRow({
    required this.dotColor,
    required this.title,
    required this.time,
    required this.showLine,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 20,
            child: Column(
              children: [
                const SizedBox(height: 4),
                Container(
                  width: 10,
                  height: 10,
                  decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle),
                ),
                if (showLine)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: scheme.outlineVariant,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: showLine ? 12 : 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    time,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.sosLocationUpdatedAt(formatSosDateTime(context, sos.lastLocationAt ?? sos.createdAt)),
          style: theme.textTheme.titleSmall?.copyWith(
            fontWeight: FontWeight.w700,
            color: theme.colorScheme.onSurface,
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
        SosMapboxView(
          sos: sos,
          height: 240,
          onExpand: () => context.push(
            RouterPath.sosMapWithId(sos.id),
            extra: SosMapboxFullscreenArgs(
              title: l10n.sosDetailTitle,
              initialSos: sos,
            ),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.tonalIcon(
          onPressed: () => context.push(
            RouterPath.sosMapWithId(sos.id),
            extra: SosMapboxFullscreenArgs(
              title: l10n.sosDetailTitle,
              initialSos: sos,
            ),
          ),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
          icon: const Icon(Icons.open_in_full_rounded, size: 18),
          label: Text(l10n.sosOpenMap),
        ),
      ],
    );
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
    final scheme = theme.colorScheme;
    final points = sos.track.take(_shown).toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.sosTrackTitle,
            style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          for (final p in points)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(
                    width: 132,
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
                        color: scheme.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
