import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/core/theme/app_semantic_colors.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:smartspace_admin/features/sos/application/sos_admin_providers.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/routes/router_path.dart';
import 'package:smartspace_admin/ui/screen/sos/sos_widgets.dart';
import 'package:smartspace_admin/ui/shared/image/person_avatar.dart';

/// Banner tín hiệu SOS đang hoạt động trên màn hình Home Admin (R11).
/// Đặt ngay dưới banner "Phản ánh chưa thỏa đáng", hiển thị rõ Admin tiếp nhận (tên + avatar).
class ActiveSosHomeBanner extends ConsumerWidget {
  const ActiveSosHomeBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final openState = ref.watch(sosListProvider(SosFilter.open));
    final items = openState.items;
    if (items.isEmpty) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final total = openState.totalElements > items.length
        ? openState.totalElements
        : items.length;
    final preview = items.take(3).toList(growable: false);
    final remaining = total - preview.length;

    final bg = Color.alphaBlend(cs.error.withValues(alpha: 0.10), cs.surface);
    final border = cs.error.withValues(alpha: 0.45);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.push(RouterPath.sosCenter),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border, width: 1.4),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const SosIconBadge(open: true, size: 38),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.sosHomeActiveBannerTitle(total),
                            style: theme.textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: cs.error,
                              fontSize: 15,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            l10n.sosHomeActiveBannerSubtitle,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 16,
                      color: cs.error,
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                for (int i = 0; i < preview.length; i++) ...[
                  if (i > 0) const SizedBox(height: 8),
                  _ActiveSosBannerRow(sos: preview[i]),
                ],
                if (remaining > 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    l10n.sosHomeActiveBannerMore(remaining),
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: cs.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ActiveSosBannerRow extends StatelessWidget {
  final SosAlertModel sos;

  const _ActiveSosBannerRow({required this.sos});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: [
          PersonAvatar(
            avatarUrl: sos.user.avatarUrl,
            name: sos.user.fullName,
            radius: 16,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  sos.user.fullName,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  l10n.sosSentAt(formatSosDateTime(context, sos.createdAt)),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: cs.onSurfaceVariant,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 190),
            child: SosAssigneeChip(
              assignee: sos.acknowledgedBy,
              compact: true,
            ),
          ),
        ],
      ),
    );
  }
}

/// Banner nhắc nhở các bản ghi SOS chưa có đầy đủ dữ liệu xác minh Admin (R17).
class UnverifiedSosHomeBanner extends ConsumerWidget {
  const UnverifiedSosHomeBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unverifiedCount =
        ref.watch(sosUnverifiedCountProvider).valueOrNull ?? 0;
    if (unverifiedCount <= 0) return const SizedBox.shrink();

    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final warning = AppSemanticColors.of(context).warning;
    final warningFg = sosWarningForeground(context);
    final bg = Color.alphaBlend(warning.withValues(alpha: 0.12), cs.surface);
    final border = warning.withValues(alpha: 0.45);
    final iconBg = warning.withValues(alpha: 0.2);

    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => context.push(
            RouterPath.sosCenterWith(tab: 'resolved', unverifiedOnly: true),
          ),
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: border, width: 1.2),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: iconBg,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.fact_check_outlined,
                    color: warningFg,
                    size: 22,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.sosHomeUnverifiedBannerTitle(unverifiedCount),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: cs.onSurface,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        l10n.sosHomeUnverifiedBannerSubtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  Icons.arrow_forward_ios_rounded,
                  size: 16,
                  color: warningFg,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
