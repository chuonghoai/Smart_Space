import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/core/theme/app_semantic_colors.dart';
import 'package:smartspace_admin/features/sos/application/sos_admin_providers.dart';
import 'package:smartspace_admin/features/sos/models/sos_statistics_model.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/routes/router_path.dart';
import 'package:smartspace_admin/ui/screen/sos/sos_widgets.dart';
import 'package:smartspace_admin/ui/screen/sos/widgets/sos_stats_heatmap.dart';
import 'package:smartspace_admin/ui/shared/dashboard/kpi_card.dart';
import 'package:smartspace_admin/ui/shared/dashboard/ranked_bar_list.dart';
import 'package:smartspace_admin/ui/shared/image/person_avatar.dart';

/// Tab Thống kê trong màn hình Tín hiệu SOS (R18 / R19 / R20).
class SosStatisticsTab extends ConsumerStatefulWidget {
  const SosStatisticsTab({super.key});

  @override
  ConsumerState<SosStatisticsTab> createState() => _SosStatisticsTabState();
}

class _SosStatisticsTabState extends ConsumerState<SosStatisticsTab> {
  SosStatisticsTimeframe _timeframe = SosStatisticsTimeframe.month1;
  DateTime? _customStart;
  DateTime? _customEnd;

  SosStatisticsQuery get _query => SosStatisticsQuery(
        timeframe: _timeframe,
        startDate: _customStart,
        endDate: _customEnd,
      );

  Future<void> _pickCustomRange() async {
    final now = DateTime.now();
    final initialRange = DateTimeRange(
      start: _customStart ?? now.subtract(const Duration(days: 30)),
      end: _customEnd ?? now,
    );
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2023, 1, 1),
      lastDate: now,
      initialDateRange: initialRange,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _timeframe = SosStatisticsTimeframe.custom;
      _customStart = picked.start;
      _customEnd = picked.end;
    });
  }

  String _timeframeLabel(AppLocalizations l10n, SosStatisticsTimeframe tf) {
    return switch (tf) {
      SosStatisticsTimeframe.week1 => l10n.sosStatsTimeframe1W,
      SosStatisticsTimeframe.month1 => l10n.sosStatsTimeframe1M,
      SosStatisticsTimeframe.month6 => l10n.sosStatsTimeframe6M,
      SosStatisticsTimeframe.year1 => l10n.sosStatsTimeframe1Y,
      SosStatisticsTimeframe.custom =>
        (_customStart != null && _customEnd != null)
            ? '${formatSosShortDate(context, _customStart)} – ${formatSosShortDate(context, _customEnd)}'
            : l10n.sosStatsTimeframeCustom,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);
    final statsAsync = ref.watch(sosStatisticsProvider(_query));

    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(sosStatisticsProvider(_query));
        ref.invalidate(sosCountsProvider);
        await ref.read(sosStatisticsProvider(_query).future);
      },
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1080),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            children: [
              // Bộ lọc khung thời gian (1W, 1M, 6M, 1Y, Custom)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final tf in SosStatisticsTimeframe.values)
                    ChoiceChip(
                      selected: _timeframe == tf,
                      avatar: tf == SosStatisticsTimeframe.custom
                          ? const Icon(Icons.date_range_outlined, size: 16)
                          : null,
                      label: Text(_timeframeLabel(l10n, tf)),
                      onSelected: (_) {
                        if (tf == SosStatisticsTimeframe.custom) {
                          _pickCustomRange();
                        } else {
                          setState(() => _timeframe = tf);
                        }
                      },
                    ),
                ],
              ),
              const SizedBox(height: 16),

              statsAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 64),
                  child: Center(child: CircularProgressIndicator()),
                ),
                error: (_, _) => Padding(
                  padding: const EdgeInsets.symmetric(vertical: 48),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        l10n.sosStatsLoadFailed,
                        style: theme.textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        onPressed: () =>
                            ref.invalidate(sosStatisticsProvider(_query)),
                        child: Text(l10n.retry),
                      ),
                    ],
                  ),
                ),
                data: (stats) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // 1. Tổng quan KPI (R18)
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cols = constraints.maxWidth >= 760 ? 4 : 2;
                        return GridView.count(
                          crossAxisCount: cols,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisSpacing: 12,
                          mainAxisSpacing: 12,
                          childAspectRatio:
                              constraints.maxWidth >= 760 ? 1.75 : 1.55,
                          children: [
                            KpiCard(
                              icon: Icons.sos_rounded,
                              iconColor: cs.primary,
                              label: l10n.sosStatsTotalCreated,
                              value: formatCount(context, stats.totalCount),
                              compact: true,
                            ),
                            KpiCard(
                              icon: Icons.verified_outlined,
                              iconColor: semantic.success,
                              label: l10n.sosStatsRealCount,
                              value: formatCount(context, stats.realSosCount),
                              compact: true,
                            ),
                            KpiCard(
                              icon: Icons.report_gmailerrorred_outlined,
                              iconColor: cs.error,
                              label: l10n.sosStatsFalseCount,
                              value:
                                  formatCount(context, stats.falseAlarmCount),
                              compact: true,
                            ),
                            KpiCard(
                              icon: Icons.pending_actions_outlined,
                              iconColor: semantic.warning,
                              label: l10n.sosStatsUnverifiedCount,
                              value:
                                  formatCount(context, stats.unverifiedCount),
                              compact: true,
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 20),

                    // 2. Bản đồ thống kê mật độ SOS (R14 / R18 — đỏ tại điểm dày đặc)
                    _StatsSectionCard(
                      icon: Icons.local_fire_department_outlined,
                      iconColor: cs.error,
                      title: l10n.sosStatsMapTitle,
                      subtitle: l10n.sosStatsMapSubtitle(stats.points.length),
                      trailing: _HeatmapDensityLegend(l10n: l10n),
                      child: SosStatsHeatmapCard(
                        points: stats.points,
                        height: 340,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // 3. Khối lượng xử lý của từng Admin (R18)
                    _StatsSectionCard(
                      icon: Icons.admin_panel_settings_outlined,
                      iconColor: cs.primary,
                      title: l10n.sosStatsAdminWorkloadTitle,
                      subtitle: l10n.sosStatsAdminWorkloadSubtitle,
                      child: stats.adminWorkloads.isEmpty
                          ? _EmptySectionText(l10n.sosStatsNoDataInRange)
                          : RankedBarList(
                              items: [
                                for (final item in stats.adminWorkloads)
                                  RankedBarItem(
                                    id: item.admin.id,
                                    name: item.admin.fullName,
                                    avatarUrl: item.admin.avatarUrl,
                                    value: item.handledCount,
                                    subtitle: l10n.sosStatsAdminWorkloadBreakdown(
                                      item.realSosCount,
                                      item.falseAlarmCount,
                                    ),
                                  ),
                              ],
                            ),
                    ),
                    const SizedBox(height: 20),

                    // 4. Người dùng tái phạm báo nhầm SAU KHI ĐÃ CẢNH CÁO (R19 — nổi bật ưu tiên)
                    _StatsSectionCard(
                      icon: Icons.gpp_bad_outlined,
                      iconColor: cs.error,
                      borderColor: stats.repeatOffendersAfterWarning.isNotEmpty
                          ? cs.error.withValues(alpha: 0.45)
                          : null,
                      title: l10n.sosStatsRepeatOffendersTitle,
                      subtitle: l10n.sosStatsRepeatOffendersSubtitle,
                      trailing: stats.repeatOffendersAfterWarning.isNotEmpty
                          ? Badge(
                              label: Text(
                                '${stats.repeatOffendersAfterWarning.length}',
                              ),
                              backgroundColor: cs.error,
                              textColor: cs.onError,
                            )
                          : null,
                      child: stats.repeatOffendersAfterWarning.isEmpty
                          ? _EmptySectionText(l10n.sosStatsNoRepeatOffenders)
                          : Column(
                              children: [
                                for (int i = 0;
                                    i <
                                        stats
                                            .repeatOffendersAfterWarning.length;
                                    i++) ...[
                                  if (i > 0) const Divider(height: 1),
                                  _OffenderTile(
                                    offender:
                                        stats.repeatOffendersAfterWarning[i],
                                    highlightRepeat: true,
                                    onTap: () => context.push(
                                      RouterPath.sosOffenderDetailWithId(
                                        stats.repeatOffendersAfterWarning[i]
                                            .user
                                            .id,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                    ),
                    const SizedBox(height: 20),

                    // 5. Danh sách người dùng thường xuyên gửi SOS báo nhầm (R19)
                    _StatsSectionCard(
                      icon: Icons.warning_amber_rounded,
                      iconColor: semantic.warning,
                      title: l10n.sosStatsFalseOffendersTitle,
                      subtitle: l10n.sosStatsFalseOffendersSubtitle,
                      child: stats.falseAlarmOffenders.isEmpty
                          ? _EmptySectionText(l10n.sosStatsNoFalseOffenders)
                          : Column(
                              children: [
                                for (int i = 0;
                                    i < stats.falseAlarmOffenders.length;
                                    i++) ...[
                                  if (i > 0) const Divider(height: 1),
                                  _OffenderTile(
                                    offender: stats.falseAlarmOffenders[i],
                                    highlightRepeat: false,
                                    onTap: () => context.push(
                                      RouterPath.sosOffenderDetailWithId(
                                        stats.falseAlarmOffenders[i].user.id,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                    ),
                    const SizedBox(height: 20),

                    // 6. Danh sách người dùng thường xuyên gửi SOS THẬT (R20)
                    _StatsSectionCard(
                      icon: Icons.health_and_safety_outlined,
                      iconColor: semantic.success,
                      title: l10n.sosStatsRealUsersTitle,
                      subtitle: l10n.sosStatsRealUsersSubtitle,
                      child: stats.frequentRealSosUsers.isEmpty
                          ? _EmptySectionText(l10n.sosStatsNoRealUsers)
                          : Column(
                              children: [
                                for (int i = 0;
                                    i < stats.frequentRealSosUsers.length;
                                    i++) ...[
                                  if (i > 0) const Divider(height: 1),
                                  _RealSosUserTile(
                                    userSummary: stats.frequentRealSosUsers[i],
                                  ),
                                ],
                              ],
                            ),
                    ),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StatsSectionCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final Color? borderColor;
  final String title;
  final String subtitle;
  final Widget? trailing;
  final Widget child;

  const _StatsSectionCard({
    required this.icon,
    required this.iconColor,
    this.borderColor,
    required this.title,
    required this.subtitle,
    this.trailing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor ?? cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: iconColor),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null) ...[
                const SizedBox(width: 8),
                trailing!,
              ],
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _HeatmapDensityLegend extends StatelessWidget {
  final AppLocalizations l10n;

  const _HeatmapDensityLegend({required this.l10n});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final warning = AppSemanticColors.of(context).warning;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: warning, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          l10n.sosStatsDensityLow,
          style: theme.textTheme.labelSmall
              ?.copyWith(color: cs.onSurfaceVariant),
        ),
        const SizedBox(width: 8),
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: cs.error, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          l10n.sosStatsDensityHigh,
          style: theme.textTheme.labelSmall?.copyWith(
            color: cs.error,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _OffenderTile extends StatelessWidget {
  final SosOffenderSummary offender;
  final bool highlightRepeat;
  final VoidCallback onTap;

  const _OffenderTile({
    required this.offender,
    required this.highlightRepeat,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            PersonAvatar(
              avatarUrl: offender.user.avatarUrl,
              name: offender.user.fullName,
              radius: 20,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          offender.user.fullName,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (offender.isLocked) ...[
                        const SizedBox(width: 6),
                        _MiniTag(
                          label: l10n.sosOffenderLockedTag,
                          color: cs.error,
                        ),
                      ] else if (offender.isRepeatOffender) ...[
                        const SizedBox(width: 6),
                        _MiniTag(
                          label: l10n.sosOffenderRepeatTag,
                          color: cs.error,
                        ),
                      ] else if (offender.warningCount > 0) ...[
                        const SizedBox(width: 6),
                        _MiniTag(
                          label: l10n.sosOffenderWarnedTag(offender.warningCount),
                          color: semantic.warning,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    highlightRepeat
                        ? l10n.sosOffenderRepeatDetailLine(
                            offender.falseAlarmsAfterWarning,
                            offender.warningCount,
                          )
                        : (offender.email?.isNotEmpty == true
                            ? offender.email!
                            : l10n.sosOffenderFalseCountLabel(
                                offender.falseAlarmCount,
                              )),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: cs.error.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                l10n.sosOffenderFalseCountShort(offender.falseAlarmCount),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: cs.error,
                  fontWeight: FontWeight.w700,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
          ],
        ),
      ),
    );
  }
}

class _RealSosUserTile extends StatelessWidget {
  final SosRealUserSummary userSummary;

  const _RealSosUserTile({required this.userSummary});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      child: Row(
        children: [
          PersonAvatar(
            avatarUrl: userSummary.user.avatarUrl,
            name: userSummary.user.fullName,
            radius: 20,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  userSummary.user.fullName,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: cs.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  userSummary.lastSosAt != null
                      ? l10n.sosStatsLastSosAt(
                          formatSosDateTime(context, userSummary.lastSosAt),
                        )
                      : (userSummary.email ?? '—'),
                  style: theme.textTheme.bodySmall?.copyWith(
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
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
              color: semantic.success.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              l10n.sosStatsRealCountShort(userSummary.realSosCount),
              style: theme.textTheme.labelSmall?.copyWith(
                color: semantic.success,
                fontWeight: FontWeight.w700,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniTag extends StatelessWidget {
  final String label;
  final Color color;

  const _MiniTag({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelSmall?.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 10,
            ),
      ),
    );
  }
}

class _EmptySectionText extends StatelessWidget {
  final String message;

  const _EmptySectionText(this.message);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Center(
        child: Text(
          message,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      ),
    );
  }
}
