import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/core/theme/app_semantic_colors.dart';
import 'package:mobile_shared/core/toast/toast_service.dart';
import 'package:smartspace_admin/features/sos/application/sos_admin_providers.dart';
import 'package:smartspace_admin/features/sos/models/sos_statistics_model.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/routes/router_path.dart';
import 'package:smartspace_admin/ui/layout/app_layout.dart';
import 'package:smartspace_admin/ui/screen/sos/sos_widgets.dart';
import 'package:smartspace_admin/ui/shared/image/person_avatar.dart';

/// Màn hình chi tiết người dùng báo nhầm SOS (R19):
/// - Gửi email cảnh cáo tới người dùng.
/// - Nếu tái phạm sau cảnh cáo (`canDirectLock`), cho phép Admin khóa tài khoản trực tiếp
///   KHÔNG cần thông qua nghị quyết thẩm định của Hội đồng quản trị.
class SosOffenderDetailScreen extends ConsumerStatefulWidget {
  final String userId;

  const SosOffenderDetailScreen({super.key, required this.userId});

  @override
  ConsumerState<SosOffenderDetailScreen> createState() =>
      _SosOffenderDetailScreenState();
}

class _SosOffenderDetailScreenState
    extends ConsumerState<SosOffenderDetailScreen> {
  final _warningNoteCtrl = TextEditingController();
  bool _sendingWarning = false;
  bool _lockingAccount = false;

  @override
  void dispose() {
    _warningNoteCtrl.dispose();
    super.dispose();
  }

  Future<void> _sendWarning(SosOffenderDetailModel detail) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n.sosWarnConfirmTitle),
        content: Text(
          l10n.sosWarnConfirmMessage(
            detail.user.fullName,
            detail.email ?? '—',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogCtx).pop(true),
            child: Text(l10n.sosWarnSendButton),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _sendingWarning = true);
    final error = await ref.read(sosAdminActionsProvider).warnOffender(
          widget.userId,
          note: _warningNoteCtrl.text,
        );
    if (!mounted) return;
    setState(() => _sendingWarning = false);

    if (error == null) {
      _warningNoteCtrl.clear();
      Toast.show(ToastType.success, l10n.sosWarnSentSuccess);
    } else {
      Toast.show(ToastType.error, error);
    }
  }

  Future<void> _directLock(SosOffenderDetailModel detail) async {
    final l10n = AppLocalizations.of(context)!;
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => _DirectLockDialog(userName: detail.user.fullName),
    );
    if (reason == null || !mounted) return;

    setState(() => _lockingAccount = true);
    final error = await ref.read(sosAdminActionsProvider).directLockOffender(
          widget.userId,
          reason: reason,
        );
    if (!mounted) return;
    setState(() => _lockingAccount = false);

    Toast.show(
      error == null ? ToastType.success : ToastType.error,
      error ?? l10n.sosDirectLockSuccess,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);
    final async = ref.watch(sosOffenderDetailProvider(widget.userId));

    return AppLayout(
      customAppBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () => context.canPop()
              ? context.pop()
              : context.go(RouterPath.sosCenterWith(tab: 'statistics')),
        ),
        title: Text(
          l10n.sosOffenderDetailTitle,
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
              Text(l10n.sosOffenderLoadFailed, style: theme.textTheme.bodyLarge),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () =>
                    ref.invalidate(sosOffenderDetailProvider(widget.userId)),
                child: Text(l10n.retry),
              ),
            ],
          ),
        ),
        data: (detail) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 780),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                // 1. Header hồ sơ người dùng vi phạm
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: detail.isRepeatOffender
                          ? cs.error.withValues(alpha: 0.45)
                          : cs.outlineVariant,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          PersonAvatar(
                            avatarUrl: detail.user.avatarUrl,
                            name: detail.user.fullName,
                            radius: 28,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  detail.user.fullName,
                                  style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: cs.onSurface,
                                  ),
                                ),
                                if (detail.email != null &&
                                    detail.email!.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  SelectableText(
                                    detail.email!,
                                    style: theme.textTheme.bodyMedium?.copyWith(
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                                if (detail.user.phone != null &&
                                    detail.user.phone!.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    detail.user.phone!,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      color: cs.onSurfaceVariant,
                                      fontFeatures: const [
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: (detail.isLocked
                                      ? cs.error
                                      : semantic.success)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              detail.isLocked
                                  ? l10n.sosOffenderLockedTag
                                  : l10n.sosOffenderActiveTag,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: detail.isLocked
                                    ? cs.error
                                    : semantic.success,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _MetricTile(
                              label: l10n.sosOffenderMetricFalseAlarms,
                              value: '${detail.falseAlarmCount}',
                              color: cs.error,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MetricTile(
                              label: l10n.sosOffenderMetricWarnings,
                              value: '${detail.warningCount}',
                              color: sosWarningForeground(context),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _MetricTile(
                              label: l10n.sosOffenderMetricPostWarning,
                              value: '${detail.falseAlarmsAfterWarning}',
                              color: detail.falseAlarmsAfterWarning > 0
                                  ? cs.error
                                  : cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 2. Hành động gửi email cảnh cáo (R19)
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: cs.surface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: cs.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.mark_email_unread_outlined,
                            color: sosWarningForeground(context),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l10n.sosWarnSectionTitle,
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
                        l10n.sosWarnSectionSubtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _warningNoteCtrl,
                        enabled: !detail.isLocked && !_sendingWarning,
                        maxLength: kSosMaxWarningNoteLength,
                        maxLines: 3,
                        decoration: InputDecoration(
                          labelText: l10n.sosWarnNoteLabel,
                          hintText: l10n.sosWarnNoteHint,
                          border: const OutlineInputBorder(),
                        ),
                      ),
                      const SizedBox(height: 8),
                      FilledButton.tonalIcon(
                        onPressed:
                            (_sendingWarning || detail.isLocked)
                                ? null
                                : () => _sendWarning(detail),
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(46),
                        ),
                        icon: _sendingWarning
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.send_outlined, size: 18),
                        label: Text(l10n.sosWarnSendButton),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 3. Khóa tài khoản trực tiếp không qua Hội đồng quản trị (R19 — tái phạm sau cảnh cáo)
                if (detail.canDirectLock && !detail.isLocked) ...[
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: Color.alphaBlend(
                        cs.error.withValues(alpha: 0.08),
                        cs.surface,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border:
                          Border.all(color: cs.error.withValues(alpha: 0.5)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.lock_person_outlined,
                              color: cs.error,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                l10n.sosDirectLockSectionTitle,
                                style: theme.textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: cs.error,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          l10n.sosDirectLockSectionDesc,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurface,
                          ),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: _lockingAccount
                              ? null
                              : () => _directLock(detail),
                          style: FilledButton.styleFrom(
                            backgroundColor: cs.error,
                            foregroundColor: cs.onError,
                            minimumSize: const Size.fromHeight(48),
                          ),
                          icon: _lockingAccount
                              ? SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: cs.onError,
                                  ),
                                )
                              : const Icon(Icons.block_rounded, size: 18),
                          label: Text(l10n.sosDirectLockButton),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],

                // 4. Lịch sử cảnh cáo đã gửi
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
                      Text(
                        l10n.sosWarnHistoryTitle(detail.warnings.length),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (detail.warnings.isEmpty)
                        Text(
                          l10n.sosWarnHistoryEmpty,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        )
                      else
                        for (int i = 0; i < detail.warnings.length; i++) ...[
                          if (i > 0) const Divider(height: 16),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              PersonAvatar(
                                avatarUrl: detail.warnings[i].sentBy.avatarUrl,
                                name: detail.warnings[i].sentBy.fullName,
                                radius: 14,
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      detail.warnings[i].sentBy.fullName,
                                      style:
                                          theme.textTheme.bodySmall?.copyWith(
                                        fontWeight: FontWeight.w700,
                                        color: cs.onSurface,
                                      ),
                                    ),
                                    Text(
                                      formatSosDateTime(
                                        context,
                                        detail.warnings[i].sentAt,
                                      ),
                                      style:
                                          theme.textTheme.labelSmall?.copyWith(
                                        color: cs.onSurfaceVariant,
                                        fontFeatures: const [
                                          FontFeature.tabularFigures(),
                                        ],
                                      ),
                                    ),
                                    if (detail.warnings[i].note != null &&
                                        detail.warnings[i].note!
                                            .trim()
                                            .isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        detail.warnings[i].note!,
                                        style:
                                            theme.textTheme.bodySmall?.copyWith(
                                          color: cs.onSurface,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 5. Danh sách tín hiệu SOS báo nhầm của người dùng này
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
                      Text(
                        l10n.sosOffenderFalseAlertsTitle(
                          detail.falseAlarmAlerts.length,
                        ),
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (detail.falseAlarmAlerts.isEmpty)
                        Text(
                          l10n.sosStatsNoDataInRange,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        )
                      else
                        for (int i = 0;
                            i < detail.falseAlarmAlerts.length;
                            i++) ...[
                          if (i > 0) const Divider(height: 1),
                          InkWell(
                            onTap: () => context.push(
                              RouterPath.sosDetailWithId(
                                detail.falseAlarmAlerts[i].id,
                              ),
                            ),
                            borderRadius: BorderRadius.circular(8),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 10,
                                horizontal: 4,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.report_gmailerrorred_outlined,
                                    size: 18,
                                    color: cs.error,
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          formatSosDateTime(
                                            context,
                                            detail
                                                .falseAlarmAlerts[i].createdAt,
                                          ),
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                            color: cs.onSurface,
                                            fontFeatures: const [
                                              FontFeature.tabularFigures(),
                                            ],
                                          ),
                                        ),
                                        if ((detail.falseAlarmAlerts[i]
                                                    .verificationNote ??
                                                detail.falseAlarmAlerts[i]
                                                    .resolutionNote) !=
                                            null) ...[
                                          const SizedBox(height: 2),
                                          Text(
                                            (detail.falseAlarmAlerts[i]
                                                    .verificationNote ??
                                                detail.falseAlarmAlerts[i]
                                                    .resolutionNote)!,
                                            style: theme.textTheme.labelSmall
                                                ?.copyWith(
                                              color: cs.onSurfaceVariant,
                                            ),
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    color: cs.onSurfaceVariant,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _MetricTile extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _MetricTile({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: theme.textTheme.titleLarge?.copyWith(
              color: color,
              fontWeight: FontWeight.w800,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: cs.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _DirectLockDialog extends StatefulWidget {
  final String userName;

  const _DirectLockDialog({required this.userName});

  @override
  State<_DirectLockDialog> createState() => _DirectLockDialogState();
}

class _DirectLockDialogState extends State<_DirectLockDialog> {
  final _reasonCtrl = TextEditingController();

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  bool get _valid =>
      _reasonCtrl.text.trim().length >= kSosMinDirectLockReasonLength;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final cs = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Text(l10n.sosDirectLockDialogTitle(widget.userName)),
      content: SizedBox(
        width: 440,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.sosDirectLockDialogMessage,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _reasonCtrl,
              maxLength: kSosMaxDirectLockReasonLength,
              maxLines: 3,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: l10n.sosDirectLockReasonLabel,
                hintText: l10n.sosDirectLockReasonHint,
                helperText: l10n.sosDirectLockReasonHelper(
                  kSosMinDirectLockReasonLength,
                ),
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: cs.error,
            foregroundColor: cs.onError,
          ),
          onPressed: _valid
              ? () => Navigator.of(context).pop(_reasonCtrl.text.trim())
              : null,
          child: Text(l10n.sosDirectLockConfirmButton),
        ),
      ],
    );
  }
}
