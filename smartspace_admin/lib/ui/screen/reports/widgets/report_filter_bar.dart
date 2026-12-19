import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartspace_admin/features/reports/application/report_list_providers.dart';
import 'package:smartspace_admin/features/reports/application/report_providers.dart';
import 'package:smartspace_admin/features/reports/models/report_filter_model.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';

class ReportFilterBar extends ConsumerStatefulWidget {
  const ReportFilterBar({super.key});

  @override
  ConsumerState<ReportFilterBar> createState() => _ReportFilterBarState();
}

class _ReportFilterBarState extends ConsumerState<ReportFilterBar> {
  bool _showAdvanced = false;

  int _advancedFilterCount(ReportFilter filter) {
    var count = 0;
    if (filter.severity != null && filter.severity!.isNotEmpty) count++;
    if (filter.assigneeId != null && filter.assigneeId!.isNotEmpty) count++;
    if (filter.from != null || filter.to != null) count++;
    if (filter.overdueOnly) count++;
    if (filter.atRiskOnly) count++;
    if (filter.bottleneckOnly) count++;
    return count;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final filter = ref.watch(reportFilterProvider);
    final staffAsync = ref.watch(staffsProvider);
    final advancedCount = _advancedFilterCount(filter);

    final statusItems = {
      '': l10n.all,
      'pending': l10n.pendingStatus,
      'processing': l10n.processingStatus,
      'processed': l10n.resolvedReports,
      'rejected': l10n.rejectedReports,
      'rehandling': l10n.rehandlingBadge,
    };
    final severityItems = {
      '': l10n.all,
      'low': l10n.severityLow,
      'medium': l10n.severityMedium,
      'high': l10n.severityHigh,
      'critical': l10n.severityCritical,
    };

    final activeChips = <Widget>[];
    if (!_showAdvanced && advancedCount > 0) {
      if (filter.severity != null && filter.severity!.isNotEmpty) {
        final sevLabel = severityItems[filter.severity!] ?? filter.severity!;
        activeChips.add(
          InputChip(
            label: Text('${l10n.filterBySeverity}: $sevLabel'),
            visualDensity: VisualDensity.compact,
            onDeleted: () => ref.read(reportFilterProvider.notifier).state =
                filter.copyWith(clearSeverity: true, page: 1),
          ),
        );
      }
      if (filter.assigneeId != null && filter.assigneeId!.isNotEmpty) {
        String assigneeName = l10n.assignee;
        final staffs = staffAsync.valueOrNull;
        if (staffs != null) {
          for (final s in staffs) {
            if (s.id == filter.assigneeId) {
              assigneeName = s.fullName;
              break;
            }
          }
        }
        activeChips.add(
          InputChip(
            label: Text('${l10n.filterByAssignee}: $assigneeName'),
            visualDensity: VisualDensity.compact,
            onDeleted: () => ref.read(reportFilterProvider.notifier).state =
                filter.copyWith(clearAssignee: true, page: 1),
          ),
        );
      }
      if (filter.from != null && filter.to != null) {
        activeChips.add(
          InputChip(
            label: Text(
              '${DateFormat('dd/MM').format(filter.from!)} – ${DateFormat('dd/MM').format(filter.to!)}',
            ),
            visualDensity: VisualDensity.compact,
            onDeleted: () => ref.read(reportFilterProvider.notifier).state =
                filter.copyWith(clearDates: true, page: 1),
          ),
        );
      }
      if (filter.overdueOnly) {
        activeChips.add(
          InputChip(
            label: Text(l10n.overdueOnlyFilter),
            visualDensity: VisualDensity.compact,
            onDeleted: () => ref.read(reportFilterProvider.notifier).state =
                filter.copyWith(overdueOnly: false, page: 1),
          ),
        );
      }
      if (filter.atRiskOnly) {
        activeChips.add(
          InputChip(
            label: Text(l10n.filterAtRiskLabel),
            visualDensity: VisualDensity.compact,
            onDeleted: () => ref.read(reportFilterProvider.notifier).state =
                filter.copyWith(atRiskOnly: false, page: 1),
          ),
        );
      }
      if (filter.bottleneckOnly) {
        activeChips.add(
          InputChip(
            label: Text(l10n.filterBottleneckLabel),
            visualDensity: VisualDensity.compact,
            onDeleted: () => ref.read(reportFilterProvider.notifier).state =
                filter.copyWith(bottleneckOnly: false, page: 1),
          ),
        );
      }
    }

    final isAdvancedHighlighted = _showAdvanced || advancedCount > 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Primary row: quick Status chips + collapsible Filters toggle + Clear action
        Row(
          children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final entry in statusItems.entries) ...[
                      ChoiceChip(
                        label: Text(entry.value),
                        selected: (filter.status ?? '') == entry.key,
                        showCheckmark: false,
                        selectedColor: cs.primaryContainer,
                        backgroundColor: cs.surface,
                        labelStyle: theme.textTheme.labelMedium?.copyWith(
                          color: (filter.status ?? '') == entry.key
                              ? cs.onPrimaryContainer
                              : cs.onSurface,
                          fontWeight: (filter.status ?? '') == entry.key
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                        side: BorderSide(
                          color: (filter.status ?? '') == entry.key
                              ? cs.primary.withValues(alpha: 0.45)
                              : cs.outlineVariant,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        onSelected: (_) {
                          ref.read(reportFilterProvider.notifier).state =
                              filter.copyWith(
                            status: entry.key.isEmpty ? null : entry.key,
                            clearStatus: entry.key.isEmpty,
                            page: 1,
                          );
                        },
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              onPressed: () => setState(() => _showAdvanced = !_showAdvanced),
              icon: const Icon(Icons.tune_rounded, size: 17),
              label: Text(
                advancedCount > 0
                    ? l10n.reportMoreFiltersCount(advancedCount)
                    : l10n.reportMoreFilters,
              ),
              style: OutlinedButton.styleFrom(
                visualDensity: VisualDensity.compact,
                backgroundColor: isAdvancedHighlighted
                    ? cs.primaryContainer.withValues(alpha: 0.45)
                    : cs.surface,
                foregroundColor:
                    isAdvancedHighlighted ? cs.primary : cs.onSurface,
                side: BorderSide(
                  color:
                      isAdvancedHighlighted ? cs.primary : cs.outlineVariant,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
              ),
            ),
            if (filter.isActive) ...[
              const SizedBox(width: 4),
              TextButton.icon(
                onPressed: () => ref.read(reportFilterProvider.notifier).state =
                    const ReportFilter(),
                icon: const Icon(Icons.close, size: 16),
                label: Text(l10n.clearFilters),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                ),
              ),
            ],
          ],
        ),

        // Hidden active advanced filter chips remain visible & removable
        if (activeChips.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: activeChips,
          ),
        ],

        // Collapsible advanced panel
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeInOut,
          alignment: Alignment.topCenter,
          child: !_showAdvanced
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: cs.outlineVariant.withValues(alpha: 0.7),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          l10n.reportFilterGroupBasic,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            // Severity
                            _DropdownChip(
                              label: l10n.filterBySeverity,
                              value: filter.severity ?? '',
                              items: severityItems,
                              onChanged: (v) => ref
                                  .read(reportFilterProvider.notifier)
                                  .state = filter.copyWith(
                                severity: v!.isEmpty ? null : v,
                                clearSeverity: v.isEmpty,
                                page: 1,
                              ),
                              theme: theme,
                            ),

                            // Assignee
                            staffAsync.when(
                              data: (staffList) {
                                final assigneeItems = <String, String>{
                                  '': l10n.all,
                                };
                                for (final s in staffList) {
                                  assigneeItems[s.id] = s.fullName;
                                }
                                if (filter.assigneeId != null &&
                                    filter.assigneeId!.isNotEmpty &&
                                    !assigneeItems
                                        .containsKey(filter.assigneeId!)) {
                                  assigneeItems[filter.assigneeId!] =
                                      l10n.assignee;
                                }
                                return _DropdownChip(
                                  label: l10n.filterByAssignee,
                                  value: filter.assigneeId ?? '',
                                  items: assigneeItems,
                                  onChanged: (v) => ref
                                      .read(reportFilterProvider.notifier)
                                      .state = filter.copyWith(
                                    assigneeId: v!.isEmpty ? null : v,
                                    clearAssignee: v.isEmpty,
                                    page: 1,
                                  ),
                                  theme: theme,
                                );
                              },
                              loading: () => const SizedBox.shrink(),
                              error: (_, _) => const SizedBox.shrink(),
                            ),

                            // Date range
                            ActionChip(
                              avatar: Icon(
                                Icons.date_range_outlined,
                                size: 16,
                                color: cs.primary,
                              ),
                              label: Text(
                                filter.from != null && filter.to != null
                                    ? '${DateFormat('dd/MM').format(filter.from!)} – ${DateFormat('dd/MM').format(filter.to!)}'
                                    : l10n.selectDateRange,
                                style: theme.textTheme.labelMedium,
                              ),
                              onPressed: () async {
                                final range = await showDateRangePicker(
                                  context: context,
                                  firstDate: DateTime(2024),
                                  lastDate: DateTime.now(),
                                  builder: (context, child) => Theme(
                                    data: theme,
                                    child: child!,
                                  ),
                                );
                                if (range != null) {
                                  ref
                                      .read(reportFilterProvider.notifier)
                                      .state = filter.copyWith(
                                    from: range.start,
                                    to: range.end,
                                    page: 1,
                                  );
                                }
                              },
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          l10n.reportFilterGroupSla,
                          style: theme.textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          children: [
                            FilterChip(
                              selected: filter.overdueOnly,
                              showCheckmark: false,
                              avatar: Icon(
                                Icons.warning_amber_rounded,
                                size: 16,
                                color: filter.overdueOnly
                                    ? cs.onErrorContainer
                                    : cs.error,
                              ),
                              label: Text(
                                l10n.overdueOnlyFilter,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: filter.overdueOnly
                                      ? cs.onErrorContainer
                                      : cs.onSurface,
                                  fontWeight: filter.overdueOnly
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                              selectedColor: cs.errorContainer,
                              backgroundColor: cs.surface,
                              side: BorderSide(
                                color: filter.overdueOnly
                                    ? cs.error.withValues(alpha: 0.45)
                                    : theme.dividerColor,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              onSelected: (selected) {
                                ref
                                    .read(reportFilterProvider.notifier)
                                    .state = filter.copyWith(
                                  overdueOnly: selected,
                                  page: 1,
                                );
                              },
                            ),
                            FilterChip(
                              selected: filter.atRiskOnly,
                              showCheckmark: false,
                              avatar: Icon(
                                Icons.schedule_rounded,
                                size: 16,
                                color: filter.atRiskOnly
                                    ? cs.onSecondaryContainer
                                    : cs.secondary,
                              ),
                              label: Text(
                                l10n.filterAtRiskLabel,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: filter.atRiskOnly
                                      ? cs.onSecondaryContainer
                                      : cs.onSurface,
                                  fontWeight: filter.atRiskOnly
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                              selectedColor: cs.secondaryContainer,
                              backgroundColor: cs.surface,
                              side: BorderSide(
                                color: filter.atRiskOnly
                                    ? cs.secondary.withValues(alpha: 0.45)
                                    : theme.dividerColor,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              onSelected: (selected) {
                                ref
                                    .read(reportFilterProvider.notifier)
                                    .state = filter.copyWith(
                                  atRiskOnly: selected,
                                  page: 1,
                                );
                              },
                            ),
                            FilterChip(
                              selected: filter.bottleneckOnly,
                              showCheckmark: false,
                              avatar: Icon(
                                Icons.timelapse_rounded,
                                size: 16,
                                color: filter.bottleneckOnly
                                    ? cs.onTertiaryContainer
                                    : cs.tertiary,
                              ),
                              label: Text(
                                l10n.filterBottleneckLabel,
                                style: theme.textTheme.labelMedium?.copyWith(
                                  color: filter.bottleneckOnly
                                      ? cs.onTertiaryContainer
                                      : cs.onSurface,
                                  fontWeight: filter.bottleneckOnly
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                ),
                              ),
                              selectedColor: cs.tertiaryContainer,
                              backgroundColor: cs.surface,
                              side: BorderSide(
                                color: filter.bottleneckOnly
                                    ? cs.tertiary.withValues(alpha: 0.45)
                                    : theme.dividerColor,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              onSelected: (selected) {
                                ref
                                    .read(reportFilterProvider.notifier)
                                    .state = filter.copyWith(
                                  bottleneckOnly: selected,
                                  page: 1,
                                );
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}

class _DropdownChip extends StatelessWidget {
  final String label;
  final String value;
  final Map<String, String> items;
  final ValueChanged<String?> onChanged;
  final ThemeData theme;

  const _DropdownChip({
    required this.label,
    required this.value,
    required this.items,
    required this.onChanged,
    required this.theme,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: theme.dividerColor),
        borderRadius: BorderRadius.circular(8),
        color: theme.colorScheme.surface,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '$label: ',
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: value,
              isDense: true,
              style: theme.textTheme.labelMedium,
              items: items.entries
                  .map(
                    (e) => DropdownMenuItem(
                      value: e.key,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 120),
                        child: Text(
                          e.value,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }
}
