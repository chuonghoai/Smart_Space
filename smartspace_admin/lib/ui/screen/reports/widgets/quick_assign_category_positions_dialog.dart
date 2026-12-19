import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_shared/mobile_shared.dart';
import 'package:smartspace_admin/features/category/application/category_providers.dart';
import 'package:smartspace_admin/features/category/data/category_repository.dart';
import 'package:smartspace_admin/features/category/models/category_model.dart';
import 'package:smartspace_admin/features/position/application/position_providers.dart';
import 'package:smartspace_admin/features/reports/application/report_providers.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';

/// Quick modal dialog to assign/update eligible staff positions on a report
/// category without leaving the report assignment flow.
class QuickAssignCategoryPositionsDialog extends ConsumerStatefulWidget {
  final CategoryModel category;
  final String? reportId;
  final Future<CategoryModel?> Function(List<String> positionIds)? onSaveOverride;

  const QuickAssignCategoryPositionsDialog({
    super.key,
    required this.category,
    this.reportId,
    this.onSaveOverride,
  });

  @override
  ConsumerState<QuickAssignCategoryPositionsDialog> createState() =>
      _QuickAssignCategoryPositionsDialogState();
}

class _QuickAssignCategoryPositionsDialogState
    extends ConsumerState<QuickAssignCategoryPositionsDialog> {
  late final Set<String> _selectedPositionIds;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _selectedPositionIds = widget.category.positions.map((p) => p.id).toSet();
  }

  Future<void> _submit(AppLocalizations l10n) async {
    if (_saving || _selectedPositionIds.isEmpty) return;

    setState(() => _saving = true);
    CategoryModel? updated;
    String? errorMessage;

    final positionIds = _selectedPositionIds.toList();
    try {
      if (widget.onSaveOverride != null) {
        updated = await widget.onSaveOverride!(positionIds);
      } else {
        final c = widget.category;
        final res = await categoryRepository.updateCategory(
          id: c.id,
          code: c.code,
          nameVi: c.nameVi,
          nameEn: c.nameEn,
          description: c.description,
          iconKey: c.iconKey,
          defaultSeverity: c.defaultSeverity,
          active: c.active,
          displayOrder: c.displayOrder,
          positionIds: positionIds,
        );
        if (res.success && res.data != null) {
          updated = res.data;
        } else {
          errorMessage = res.message;
        }
      }
    } catch (e) {
      errorMessage = e.toString();
    }

    if (!mounted) return;
    setState(() => _saving = false);

    if (updated != null) {
      ref.invalidate(categoryListProvider);
      ref.invalidate(activeCategoriesProvider);
      final reportId = widget.reportId;
      if (reportId != null && reportId.isNotEmpty) {
        ref.invalidate(reportRecommendationsProvider(reportId));
        ref.invalidate(reportDetailProvider(reportId));
      }
      Navigator.of(context).pop<CategoryModel>(updated);
      Toast.show(ToastType.success, l10n.quickAssignPositionsSuccess);
    } else {
      Toast.show(
        ToastType.error,
        (errorMessage != null && errorMessage.isNotEmpty)
            ? errorMessage
            : l10n.quickAssignPositionsFailed,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final locale = Localizations.localeOf(context);
    final positionsAsync = ref.watch(activePositionsProvider);
    final categoryName = widget.category.localizedName(locale);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Icon(Icons.badge_outlined, size: 20, color: cs.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              l10n.quickAssignPositionsTitle(categoryName),
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 380),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  l10n.categoryPositionsHint,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: cs.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 12),
                positionsAsync.when(
                  loading: () => const SizedBox(
                    height: 96,
                    child: Center(
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                  error: (_, _) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.error_outline_rounded,
                          size: 32,
                          color: cs.error,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          l10n.quickAssignPositionsFailed,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton(
                          onPressed: () =>
                              ref.invalidate(activePositionsProvider),
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(l10n.retry),
                        ),
                      ],
                    ),
                  ),
                  data: (positions) {
                    final combined = <PositionModel>[...positions];
                    for (final refPos in widget.category.positions) {
                      if (!combined.any((p) => p.id == refPos.id)) {
                        combined.add(
                          PositionModel(
                            id: refPos.id,
                            name: refPos.name,
                            code: refPos.code,
                            active: refPos.active,
                          ),
                        );
                      }
                    }

                    if (combined.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Text(
                          l10n.categoryNoActivePositions,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      );
                    }

                    return Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final pos in combined)
                          FilterChip(
                            label: Text(pos.name),
                            selected: _selectedPositionIds.contains(pos.id),
                            onSelected: _saving
                                ? null
                                : (selected) {
                                    setState(() {
                                      if (selected) {
                                        _selectedPositionIds.add(pos.id);
                                      } else {
                                        _selectedPositionIds.remove(pos.id);
                                      }
                                    });
                                  },
                          ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          style: TextButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed:
              (_saving || _selectedPositionIds.isEmpty) ? null : () => _submit(l10n),
          style: FilledButton.styleFrom(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
          child: _saving
              ? SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: cs.onPrimary,
                  ),
                )
              : Text(l10n.confirm),
        ),
      ],
    );
  }
}
