import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:mobile_shared/core/localization/locale_provider.dart';
import 'package:mobile_shared/core/theme/app_semantic_colors.dart';
import 'package:mobile_shared/mobile_shared.dart';
import 'package:smartspace_admin/features/reports/application/report_list_providers.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/routes/router_path.dart';

// Column widths
const _colWidths = <int, TableColumnWidth>{
  0: FixedColumnWidth(60),   // Mã
  1: FlexColumnWidth(2.5),   // Tiêu đề
  2: FixedColumnWidth(100),  // Trạng thái 
  3: FixedColumnWidth(130),  // Mức độ      
  4: FlexColumnWidth(1.8),   // Người gửi
  5: FlexColumnWidth(1.4),   // Nhân viên
  6: FixedColumnWidth(95),   // Ngày tạo
};

class ReportTableView extends ConsumerWidget {
  const ReportTableView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final listAsync = ref.watch(reportListProvider);

    return listAsync.when(
      data: (data) {
        if (data.items.isEmpty) return _buildEmpty(l10n, theme);
        return Column(
          children: [
            Container(
              width: double.infinity,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: theme.colorScheme.surface,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: theme.dividerColor),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // On wide screens: fill full width. On small screens: allow horizontal scroll.
                  final tableWidth = constraints.maxWidth > 860
                      ? constraints.maxWidth
                      : 860.0;
                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: tableWidth,
                      child: Table(
                    columnWidths: _colWidths,
                    defaultVerticalAlignment: TableCellVerticalAlignment.middle,
                      // ponytail: consider TableCellVerticalAlignment.intrinsicHeight for mixed heights
                    border: TableBorder(
                      horizontalInside: BorderSide(
                        color: theme.dividerColor,
                        width: 0.5,
                      ),
                    ),
                    children: [
                      // Header row
                      TableRow(
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surfaceContainerLow,
                          borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(12)),
                        ),
                        children: [
                          _hCell(l10n.reportIdShort, theme),
                          _hCell(l10n.reportTitle, theme),
                          _hCell(l10n.statusTitle, theme),
                          _hCell(l10n.severityLabel, theme),
                          _hCell(l10n.reporter, theme),
                          _hCell(l10n.assignee, theme),
                          _hCell(l10n.createdDate, theme),
                        ],
                      ),
                      // Data rows
                      ...data.items.map((r) {
                        void openDetail() =>
                            context.push(RouterPath.reportDetailWithId(r.id));
                        return TableRow(
                          children: [
                            _dCell(
                              Text(
                                r.id.length > 8 ? r.id.substring(0, 8) : r.id,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                  color: theme.colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              onTap: openDetail,
                            ),
                            _dCell(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    r.title,
                                    overflow: TextOverflow.ellipsis,
                                    maxLines: 2,
                                    style: theme.textTheme.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  if (r.deadline != null && r.status != 'rejected') ...[
                                    const SizedBox(height: 3),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 2,
                                      crossAxisAlignment: WrapCrossAlignment.center,
                                      children: [
                                        Text(
                                          l10n.expectedCompletionDate(
                                            DateFormat('dd/MM').format(r.deadline!.toLocal()),
                                          ),
                                          style: theme.textTheme.labelSmall?.copyWith(
                                            fontSize: 10.5,
                                            color: r.isOverdue
                                                ? theme.colorScheme.error
                                                : theme.colorScheme.onSurfaceVariant,
                                            fontWeight: r.isOverdue
                                                ? FontWeight.w600
                                                : FontWeight.normal,
                                            fontFeatures: const [FontFeature.tabularFigures()],
                                          ),
                                        ),
                                        if (r.isOverdue)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: theme.colorScheme.errorContainer,
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              l10n.deadlineOverdueBadge,
                                              style: theme.textTheme.labelSmall?.copyWith(
                                                fontSize: 9.5,
                                                color: theme.colorScheme.onErrorContainer,
                                                fontWeight: FontWeight.w700,
                                              ),
                                            ),
                                          )
                                        else if (r.remainingDays != null)
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 5,
                                              vertical: 1,
                                            ),
                                            decoration: BoxDecoration(
                                              color: theme.colorScheme.surfaceContainerHighest,
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              l10n.daysRemainingLabel(r.remainingDays!),
                                              style: theme.textTheme.labelSmall?.copyWith(
                                                fontSize: 9.5,
                                                color: theme.colorScheme.onSurfaceVariant,
                                                fontWeight: FontWeight.w600,
                                                fontFeatures: const [FontFeature.tabularFigures()],
                                              ),
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ],
                              ),
                              onTap: openDetail,
                            ),
                            _dCell(
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Wrap(
                                  spacing: 4,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    StatusChip(r.status, theme),
                                    if (r.isReviewResolved == false)
                                      _RehandlingChip(theme, l10n),
                                    if (r.isAtRisk)
                                      _InlineAlertChip(
                                        label: l10n.slaAtRiskShort,
                                        color: AppSemanticColors.of(context).warning,
                                        theme: theme,
                                      ),
                                    if (r.isBottleneck)
                                      _InlineAlertChip(
                                        label: l10n.bottleneckShort,
                                        color: theme.colorScheme.error,
                                        theme: theme,
                                      ),
                                  ],
                                ),
                              ),
                              onTap: openDetail,
                            ),
                            _dCell(
                              Align(
                                alignment: Alignment.centerLeft,
                                child: SeverityChip(r.severity, theme, l10n),
                              ),
                              onTap: openDetail,
                            ),
                            _dCell(
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      r.userName ?? l10n.anonymousUser,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodySmall,
                                    ),
                                  ),
                                  if (r.isAnonymous) ...[
                                    const SizedBox(width: 4),
                                    Tooltip(
                                      message: l10n.anonymousUserNote,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 5, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: theme.colorScheme.errorContainer
                                              .withValues(alpha: 0.35),
                                          borderRadius: BorderRadius.circular(4),
                                          border: Border.all(
                                            color: theme.colorScheme.error
                                                .withValues(alpha: 0.3),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(
                                              Icons.visibility_off_outlined,
                                              size: 11,
                                              color: theme.colorScheme.error,
                                            ),
                                            const SizedBox(width: 2),
                                            Text(
                                              l10n.anonymousUser,
                                              style: TextStyle(
                                                fontSize: 10,
                                                fontWeight: FontWeight.bold,
                                                color: theme.colorScheme.error,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                              onTap: openDetail,
                            ),
                            _dCell(
                              Text(
                                r.assignedStaffName ?? '—',
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                              onTap: openDetail,
                            ),
                            _dCell(
                              Text(
                                r.createdAt != null
                                    ? DateFormat('dd/MM/yyyy')
                                        .format(r.createdAt!)
                                    : '—',
                                style: theme.textTheme.bodySmall,
                              ),
                              onTap: openDetail,
                            ),
                          ],
                        );
                      }),
                    ],
                  ),
                ),       // SizedBox
                  );     // return SingleChildScrollView
                },       // builder
              ),         // LayoutBuilder
            ),           // Container

            const SizedBox(height: 12),
            _PaginationRow(
              currentPage: data.currentPage,
              totalPages: data.totalPages,
              totalElements: data.totalElements,
              onPrev: data.currentPage > 1
                  ? () => ref
                      .read(reportListProvider.notifier)
                      .setPage(data.currentPage - 1)
                  : null,
              onNext: data.hasNextPage
                  ? () => ref
                      .read(reportListProvider.notifier)
                      .setPage(data.currentPage + 1)
                  : null,
              theme: theme,
            ),
          ],
        );
      },
      loading: () => _buildShimmer(theme),
      error: (e, _) =>
          Center(child: Text('$e', style: TextStyle(color: theme.colorScheme.error))),
    );
  }

  // Header cell
  Widget _hCell(String label, ThemeData theme) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Text(
          label,
          style: theme.textTheme.labelMedium?.copyWith(
            color: theme.colorScheme.onSurface.withValues(alpha: 0.65),
            fontWeight: FontWeight.w700,
            letterSpacing: 0.3,
          ),
        ),
      );

  // Data cell
  Widget _dCell(Widget child, {VoidCallback? onTap}) => InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: child,
        ),
      );

  Widget _buildEmpty(AppLocalizations l10n, ThemeData theme) => Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 40),
          child: Column(
            children: [
              Icon(Icons.inbox_outlined,
                  size: 44,
                  color: theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.4)),
              const SizedBox(height: 10),
              Text(l10n.noReportsFound,
                  style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant)),
            ],
          ),
        ),
      );

  Widget _buildShimmer(ThemeData theme) => Container(
        height: 260,
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
        ),
        child: const Center(child: CircularProgressIndicator()),
      );
}

// Status chip

class _StatusChip extends StatelessWidget {
  final String status;
  final ThemeData theme;

  const _StatusChip(this.status, this.theme, {super.key});

  @override
  Widget build(BuildContext context) {
    final sharedL10n = SharedLocalizations.of(context) ??
        lookupSharedLocalizations(localeProvider.locale);
    final (label, color) = switch (status) {
      'pending'    => (sharedL10n.statusPendingLabel,   const Color(0xFFFF9800)),
      'processing' => (sharedL10n.statusProcessingLabel, const Color(0xFF2196F3)),
      'processed'  => (sharedL10n.statusProcessedLabel,  const Color(0xFF4CAF50)),
      'rejected'   => (sharedL10n.statusRejectedLabel,   const Color(0xFFF44336)),
      _ => (status, theme.colorScheme.outline),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 0.8),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _RehandlingChip extends StatelessWidget {
  final ThemeData theme;
  final AppLocalizations l10n;

  const _RehandlingChip(this.theme, this.l10n);

  @override
  Widget build(BuildContext context) {
    const color = Color(0xFFE65100);
    final isDark = theme.brightness == Brightness.dark;
    final badgeColor = isDark ? const Color(0xFFFFB74D) : color;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: badgeColor.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: badgeColor.withValues(alpha: 0.4), width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.refresh_rounded, size: 10, color: badgeColor),
          const SizedBox(width: 3),
          Text(
            l10n.rehandlingBadge,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              color: badgeColor,
              fontWeight: FontWeight.w700,
              fontSize: 10,
            ),
          ),
        ],
      ),
    );
  }
}

// Severity chip

class _SeverityChip extends StatelessWidget {
  final String? severity;
  final ThemeData theme;
  final AppLocalizations l10n;

  const _SeverityChip(this.severity, this.theme, this.l10n, {super.key});

  @override
  Widget build(BuildContext context) {
    if (severity == null) return const Text('—');
    final (label, color) = switch (severity!) {
      'low'      => (l10n.severityLow,      const Color(0xFF4CAF50)),
      'medium'   => (l10n.severityMedium,   const Color(0xFFFF9800)),
      'high'     => (l10n.severityHigh,     const Color(0xFFFF5722)),
      'critical' => (l10n.severityCritical, const Color(0xFFF44336)),
      _ => (severity!, theme.colorScheme.outline),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withValues(alpha: 0.4), width: 0.8),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: theme.textTheme.labelSmall
            ?.copyWith(color: color, fontWeight: FontWeight.w700),
      ),
    );
  }
}

// Pagination row 

class _PaginationRow extends StatelessWidget {
  final int currentPage;
  final int totalPages;
  final int totalElements;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final ThemeData theme;

  const _PaginationRow({
    required this.currentPage,
    required this.totalPages,
    required this.totalElements,
    required this.onPrev,
    required this.onNext,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton(
          onPressed: onPrev,
          icon: const Icon(Icons.chevron_left),
        ),
        Text(
          (SharedLocalizations.of(context) ??
                  lookupSharedLocalizations(localeProvider.locale))
              .paginationSummary(currentPage, totalPages, totalElements),
          style: theme.textTheme.bodySmall,
        ),
        IconButton(
          onPressed: onNext,
          icon: const Icon(Icons.chevron_right),
        ),
      ],
    );
  }
}

/// Exported for reuse in Kanban.
class StatusChip extends _StatusChip {
  const StatusChip(super.status, super.theme, {super.key});
}

class SeverityChip extends _SeverityChip {
  const SeverityChip(super.severity, super.theme, super.l10n, {super.key});
}

class _InlineAlertChip extends StatelessWidget {
  final String label;
  final Color color;
  final ThemeData theme;

  const _InlineAlertChip({
    required this.label,
    required this.color,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 9.5,
        ),
      ),
    );
  }
}

