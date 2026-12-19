import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_shared/mobile_shared.dart';
import 'package:smartspace_admin/features/category/application/category_providers.dart';
import 'package:smartspace_admin/features/category/models/category_model.dart';
import 'package:smartspace_admin/features/reports/application/report_providers.dart';
import 'package:smartspace_admin/features/reports/models/report_detail_model.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/ui/screen/reports/widgets/quick_assign_category_positions_dialog.dart';
import 'package:smartspace_admin/ui/shared/position/position_widgets.dart';

/// Modal dialog for selecting an active category and assigning it to a PENDING report.
class AssignReportCategoryDialog extends ConsumerStatefulWidget {
  final String reportId;

  const AssignReportCategoryDialog({super.key, required this.reportId});

  @override
  ConsumerState<AssignReportCategoryDialog> createState() =>
      _AssignReportCategoryDialogState();
}

class _AssignReportCategoryDialogState
    extends ConsumerState<AssignReportCategoryDialog> {
  String? _selectedCategoryId;
  bool _isSubmitting = false;

  Future<void> _submit(AppLocalizations l10n) async {
    final categoryId = _selectedCategoryId;
    if (categoryId == null || _isSubmitting) return;

    setState(() => _isSubmitting = true);
    final updated = await ref
        .read(reportAssignProvider.notifier)
        .assignReportCategory(reportId: widget.reportId, categoryId: categoryId);

    if (!mounted) return;
    setState(() => _isSubmitting = false);

    if (updated != null) {
      Navigator.of(context).pop<ReportDetailModel>(updated);
      final isAutoAssigned = updated.status.toUpperCase() == 'PROCESSING';
      Toast.show(
        ToastType.success,
        isAutoAssigned
            ? l10n.reportAssignCategoryAutoAssigned
            : l10n.reportAssignCategorySuccess,
      );
    } else {
      Toast.show(ToastType.error, l10n.reportAssignCategoryFailed);
    }
  }

  Future<void> _openQuickAssignPositionsDialog(CategoryModel cat) async {
    final updated = await showDialog<CategoryModel>(
      context: context,
      builder: (_) => QuickAssignCategoryPositionsDialog(
        category: cat,
        reportId: widget.reportId,
      ),
    );
    if (!mounted) return;
    if (updated != null) {
      setState(() => _selectedCategoryId = updated.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final locale = Localizations.localeOf(context);
    final categoriesAsync = ref.watch(activeCategoriesProvider);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Icon(Icons.category_outlined, size: 20, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.reportAssignCategoryModalTitle,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 520,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 420),
          child: categoriesAsync.when(
            loading: () => const SizedBox(
              height: 180,
              child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
            ),
            error: (_, _) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.error_outline_rounded, size: 36, color: cs.error),
                  const SizedBox(height: 10),
                  Text(
                    l10n.reportAssignCategoryFailed,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: () => ref.invalidate(activeCategoriesProvider),
                    child: Text(l10n.retry),
                  ),
                ],
              ),
            ),
            data: (categories) {
              if (categories.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.category_outlined,
                        size: 36,
                        color: cs.onSurfaceVariant,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        l10n.reportAssignCategoryEmpty,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                );
              }

              return ListView.separated(
                shrinkWrap: true,
                itemCount: categories.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (ctx, index) {
                  final cat = categories[index];
                  final isSelected = _selectedCategoryId == cat.id;
                  return _CategoryOptionTile(
                    category: cat,
                    locale: locale,
                    isSelected: isSelected,
                    isDisabled: _isSubmitting,
                    onTap: () => setState(() => _selectedCategoryId = cat.id),
                    onQuickAssignPositions: cat.positions.isEmpty
                        ? () => _openQuickAssignPositionsDialog(cat)
                        : null,
                  );
                },
              );
            },
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isSubmitting ? null : () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: (_isSubmitting || _selectedCategoryId == null)
              ? null
              : () => _submit(l10n),
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: _isSubmitting
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: cs.onPrimary,
                  ),
                )
              : Text(l10n.reportAssignCategoryConfirm),
        ),
      ],
    );
  }
}

class _CategoryOptionTile extends StatelessWidget {
  final CategoryModel category;
  final Locale locale;
  final bool isSelected;
  final bool isDisabled;
  final VoidCallback onTap;
  final VoidCallback? onQuickAssignPositions;

  const _CategoryOptionTile({
    required this.category,
    required this.locale,
    required this.isSelected,
    required this.isDisabled,
    required this.onTap,
    this.onQuickAssignPositions,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Material(
      color: isSelected
          ? cs.primaryContainer.withValues(alpha: 0.28)
          : cs.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: isDisabled ? null : onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected
                  ? cs.primary
                  : cs.outlineVariant.withValues(alpha: 0.7),
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor:
                    isSelected ? cs.primary : cs.surfaceContainerHighest,
                child: Icon(
                  ReportCategoryHelper.iconFor(category.iconKey),
                  size: 18,
                  color: isSelected ? cs.onPrimary : cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      category.localizedName(locale),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (category.positions.isEmpty)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.error_outline_rounded,
                                size: 13,
                                color: cs.error,
                              ),
                              const SizedBox(width: 4),
                              Flexible(
                                child: Text(
                                  l10n.categoryNoPositionsMapped,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: cs.error,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (onQuickAssignPositions != null) ...[
                            const SizedBox(height: 4),
                            TextButton.icon(
                              onPressed:
                                  isDisabled ? null : onQuickAssignPositions,
                              icon: const Icon(
                                Icons.add_link_rounded,
                                size: 15,
                              ),
                              label: Text(l10n.quickAssignPositionsButton),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                visualDensity: VisualDensity.compact,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8),
                                ),
                              ),
                            ),
                          ],
                        ],
                      )
                    else
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final pos in category.positions)
                            PositionChip(name: pos.name),
                        ],
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Icon(
                  isSelected
                      ? Icons.radio_button_checked
                      : Icons.radio_button_unchecked,
                  size: 20,
                  color: isSelected ? cs.primary : cs.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
