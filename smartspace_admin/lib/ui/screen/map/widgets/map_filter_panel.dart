import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:smartspace_admin/features/map/application/map_providers.dart';
import 'package:smartspace_admin/features/map/models/report_timeframe.dart';
import 'package:smartspace_admin/features/reports/models/report_filter_model.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/ui/shared/report_status/report_status_style.dart';

class MapFilterPanel extends ConsumerStatefulWidget {
  const MapFilterPanel({super.key});

  @override
  ConsumerState<MapFilterPanel> createState() => _MapFilterPanelState();
}

class _MapFilterPanelState extends ConsumerState<MapFilterPanel> {
  bool _isExpanded = false;

  void _clearFilters() {
    ref.read(mapFilterProvider.notifier).state = const ReportFilter(size: 500);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final filter = ref.watch(mapFilterProvider);
    final staffsAsync = ref.watch(mapStaffListProvider);

    int activeCount = 0;
    if (filter.status != null && filter.status!.isNotEmpty) activeCount++;
    if (filter.severity != null && filter.severity!.isNotEmpty) activeCount++;
    if (filter.from != null || filter.to != null) activeCount++;
    if (filter.assigneeId != null && filter.assigneeId!.isNotEmpty) activeCount++;
    if (filter.timeframe != null && filter.timeframe!.isNotEmpty && filter.timeframe != 'all') activeCount++;

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      clipBehavior: Clip.antiAlias,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: () {
                setState(() {
                  _isExpanded = !_isExpanded;
                });
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    Icon(Icons.filter_list, color: cs.primary),
                    const SizedBox(width: 8),
                    Text(
                      l10n.mapFilterTitle,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (activeCount > 0)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: cs.primaryContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          '$activeCount',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                      ),
                    const Spacer(),
                    Icon(
                      _isExpanded ? Icons.expand_less : Icons.expand_more,
                      color: cs.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
            ),
            if (_isExpanded)
              Padding(
                padding: const EdgeInsets.only(left: 16, right: 16, bottom: 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Divider(height: 1),
                    const SizedBox(height: 12),
                    // Status
                    Text(l10n.mapFilterStatus, style: theme.textTheme.labelMedium),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        _buildChoiceChip(
                          label: l10n.mapFilterAll,
                          selected: filter.status == null || filter.status!.isEmpty,
                          onSelected: (_) => ref.read(mapFilterProvider.notifier).state = filter.copyWith(clearStatus: true),
                        ),
                        _buildChoiceChip(
                          label: l10n.reportStatusPending,
                          selected: filter.status == 'pending',
                          onSelected: (_) => ref.read(mapFilterProvider.notifier).state = filter.copyWith(status: 'pending'),
                          selectedColor: reportStatusColor(context, 'pending').withValues(alpha: 0.2),
                        ),
                        _buildChoiceChip(
                          label: l10n.reportStatusProcessing,
                          selected: filter.status == 'processing',
                          onSelected: (_) => ref.read(mapFilterProvider.notifier).state = filter.copyWith(status: 'processing'),
                          selectedColor: reportStatusColor(context, 'processing').withValues(alpha: 0.2),
                        ),
                        _buildChoiceChip(
                          label: l10n.reportStatusProcessed,
                          selected: filter.status == 'processed',
                          onSelected: (_) => ref.read(mapFilterProvider.notifier).state = filter.copyWith(status: 'processed'),
                          selectedColor: reportStatusColor(context, 'processed').withValues(alpha: 0.2),
                        ),
                        _buildChoiceChip(
                          label: l10n.reportStatusRejected,
                          selected: filter.status == 'rejected',
                          onSelected: (_) => ref.read(mapFilterProvider.notifier).state = filter.copyWith(status: 'rejected'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Severity
                    Text(l10n.mapFilterSeverity, style: theme.textTheme.labelMedium),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        _buildChoiceChip(
                          label: l10n.mapFilterAll,
                          selected: filter.severity == null || filter.severity!.isEmpty,
                          onSelected: (_) => ref.read(mapFilterProvider.notifier).state = filter.copyWith(clearSeverity: true),
                        ),
                        _buildChoiceChip(
                          label: l10n.severityLow,
                          selected: filter.severity == 'low',
                          onSelected: (_) => ref.read(mapFilterProvider.notifier).state = filter.copyWith(severity: 'low'),
                        ),
                        _buildChoiceChip(
                          label: l10n.severityMedium,
                          selected: filter.severity == 'medium',
                          onSelected: (_) => ref.read(mapFilterProvider.notifier).state = filter.copyWith(severity: 'medium'),
                        ),
                        _buildChoiceChip(
                          label: l10n.severityHigh,
                          selected: filter.severity == 'high',
                          onSelected: (_) => ref.read(mapFilterProvider.notifier).state = filter.copyWith(severity: 'high'),
                          selectedColor: cs.errorContainer,
                        ),
                        _buildChoiceChip(
                          label: l10n.severityCritical,
                          selected: filter.severity == 'critical',
                          onSelected: (_) => ref.read(mapFilterProvider.notifier).state = filter.copyWith(severity: 'critical'),
                          selectedColor: cs.errorContainer,
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Timeframe (merged preset + custom date range)
                    Text(l10n.filterTimeframe, style: theme.textTheme.labelMedium),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: ReportTimeframe.values.map((tf) {
                        final hasCustomDates = filter.from != null || filter.to != null;
                        final isSelected = !hasCustomDates && (filter.timeframe ?? 'all') == tf.code;
                        return _buildChoiceChip(
                          label: tf.localizedLabel(context),
                          selected: isSelected,
                          onSelected: (_) {
                            ref.read(mapFilterProvider.notifier).state = filter.copyWith(
                              timeframe: tf.code,
                              clearDates: true,
                            );
                            ref.read(adminReportDensityProvider.notifier).setTimeframe(tf);
                          },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Flexible(
                          child: OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await showDateRangePicker(
                                context: context,
                                initialDateRange: filter.from != null && filter.to != null
                                    ? DateTimeRange(start: filter.from!, end: filter.to!)
                                    : null,
                                firstDate: DateTime(2020),
                                lastDate: DateTime.now().add(const Duration(days: 1)),
                              );
                              if (picked != null) {
                                ref.read(mapFilterProvider.notifier).state = filter.copyWith(
                                  from: picked.start,
                                  to: picked.end,
                                  timeframe: 'all',
                                );
                                ref
                                    .read(adminReportDensityProvider.notifier)
                                    .setTimeframe(ReportTimeframe.all);
                              }
                            },
                            icon: const Icon(Icons.calendar_today, size: 18),
                            label: Text(
                              filter.from != null && filter.to != null
                                  ? '${DateFormat('dd/MM/yyyy').format(filter.from!)} - ${DateFormat('dd/MM/yyyy').format(filter.to!)}'
                                  : l10n.mapFilterCustomDateRange,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                        if (filter.from != null || filter.to != null) ...[
                          const SizedBox(width: 4),
                          IconButton(
                            tooltip: l10n.resetFilter,
                            onPressed: () {
                              ref.read(mapFilterProvider.notifier).state =
                                  filter.copyWith(clearDates: true);
                            },
                            icon: const Icon(Icons.close, size: 18),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Assignee
                    Text(l10n.mapFilterAssignee, style: theme.textTheme.labelMedium),
                    const SizedBox(height: 4),
                    DropdownButtonFormField<String>(
                      value: filter.assigneeId,
                      decoration: const InputDecoration(
                        isDense: true,
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        DropdownMenuItem(
                          value: null,
                          child: Text(l10n.mapFilterAll),
                        ),
                        ...staffsAsync.maybeWhen(
                          data: (staffs) => staffs.map((staff) {
                            return DropdownMenuItem(
                              value: staff.id,
                              child: Text(staff.fullName),
                            );
                          }).toList(),
                          orElse: () => [],
                        ),
                      ],
                      onChanged: (val) {
                        if (val == null) {
                          ref.read(mapFilterProvider.notifier).state = filter.copyWith(clearAssignee: true);
                        } else {
                          ref.read(mapFilterProvider.notifier).state = filter.copyWith(assigneeId: val);
                        }
                      },
                    ),
                    const SizedBox(height: 16),
                    // Action Buttons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        TextButton(
                          onPressed: _clearFilters,
                          child: Text(l10n.mapFilterClear),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildChoiceChip({
    required String label,
    required bool selected,
    required ValueChanged<bool> onSelected,
    Color? selectedColor,
  }) {
    final cs = Theme.of(context).colorScheme;
    return ChoiceChip(
      label: Text(label),
      selected: selected,
      onSelected: onSelected,
      selectedColor: selectedColor ?? cs.primaryContainer,
      labelStyle: TextStyle(
        fontSize: 13,
        color: selected ? cs.onPrimaryContainer : cs.onSurface,
        fontWeight: selected ? FontWeight.bold : FontWeight.normal,
      ),
    );
  }
}
