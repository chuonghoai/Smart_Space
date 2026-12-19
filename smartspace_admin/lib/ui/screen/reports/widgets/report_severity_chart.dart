import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_shared/core/theme/app_semantic_colors.dart';
import 'package:smartspace_admin/features/reports/application/report_dashboard_providers.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';

class ReportSeverityChart extends ConsumerWidget {
  const ReportSeverityChart({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final statsAsync = ref.watch(reportStatisticsProvider);

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: theme.dividerColor),
      ),
      color: theme.colorScheme.surface,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.severityDistribution,
              style: theme.textTheme.titleSmall
                  ?.copyWith(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 16),
            statsAsync.when(
              data: (stats) {
                final cs = theme.colorScheme;
                final semantic = AppSemanticColors.of(context);
                final severity = stats.bySeverity;
                final sections = <_SeverityData>[
                  _SeverityData(l10n.severityLow, severity['low'] ?? 0, semantic.success),
                  _SeverityData(l10n.severityMedium, severity['medium'] ?? 0, semantic.warning),
                  _SeverityData(l10n.severityHigh, severity['high'] ?? 0, cs.tertiary),
                  _SeverityData(l10n.severityCritical, severity['critical'] ?? 0, cs.error),
                ];
                final total = sections.fold(0, (sum, s) => sum + s.count);

                if (total == 0) {
                  return SizedBox(
                    height: 160,
                    child: Center(
                      child: Text(l10n.noData,
                          style: theme.textTheme.bodySmall),
                    ),
                  );
                }

                return Column(
                  children: [
                    SizedBox(
                      height: 160,
                      child: Stack(
                        alignment: Alignment.center,
                        children: [
                          PieChart(
                            PieChartData(
                              sectionsSpace: 3,
                              centerSpaceRadius: 48,
                              sections: sections
                                  .where((s) => s.count > 0)
                                  .map((s) {
                                    final isDarkSlice =
                                        ThemeData.estimateBrightnessForColor(
                                              s.color,
                                            ) ==
                                            Brightness.dark;
                                    return PieChartSectionData(
                                      value: s.count.toDouble(),
                                      color: s.color,
                                      title: '${s.count}',
                                      titleStyle:
                                          theme.textTheme.labelSmall?.copyWith(
                                        fontWeight: FontWeight.bold,
                                        color: isDarkSlice
                                            ? Colors.white
                                            : Colors.black87,
                                      ),
                                      radius: 30,
                                    );
                                  })
                                  .toList(),
                            ),
                          ),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                '$total',
                                style: theme.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.bold),
                              ),
                              Text(
                                l10n.totalReports,
                                style: theme.textTheme.labelSmall?.copyWith(
                                    color:
                                        theme.colorScheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 16,
                      runSpacing: 8,
                      children: sections.map((s) {
                        final pct =
                            total == 0 ? 0 : (s.count * 100 / total).round();
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                  shape: BoxShape.circle, color: s.color),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              l10n.reportSeverityLegendItem(
                                s.label,
                                s.count,
                                pct,
                              ),
                              style: theme.textTheme.labelSmall?.copyWith(
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                  ],
                );
              },
              loading: () => const SizedBox(
                height: 160,
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, _) => Text(
                l10n.reportStatsLoadError,
                style: TextStyle(color: theme.colorScheme.error),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SeverityData {
  final String label;
  final int count;
  final Color color;
  const _SeverityData(this.label, this.count, this.color);
}
