import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/core/theme/app_semantic_colors.dart';
import 'package:mobile_shared/core/toast/toast_service.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:smartspace_admin/features/sos/application/sos_admin_providers.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/routes/router_path.dart';
import 'package:smartspace_admin/ui/layout/app_layout.dart';
import 'package:smartspace_admin/ui/screen/sos/sos_widgets.dart';
import 'package:smartspace_admin/ui/screen/sos/widgets/sos_statistics_tab.dart';
import 'package:smartspace_admin/ui/shared/image/person_avatar.dart';

/// Trung tâm SOS Admin: 3 tab — Đang mở, Lịch sử (có lọc Chưa xác minh) và Thống kê (R12/R16/R18).
class SosCenterScreen extends ConsumerStatefulWidget {
  final String? initialTab;
  final bool initialUnverifiedOnly;

  const SosCenterScreen({
    super.key,
    this.initialTab,
    this.initialUnverifiedOnly = false,
  });

  @override
  ConsumerState<SosCenterScreen> createState() => _SosCenterScreenState();
}

class _SosCenterScreenState extends ConsumerState<SosCenterScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  late bool _unverifiedOnly;

  @override
  void initState() {
    super.initState();
    _unverifiedOnly = widget.initialUnverifiedOnly;
    final initialIndex = switch (widget.initialTab?.toLowerCase()) {
      'resolved' || 'history' || 'unverified' => 1,
      'statistics' || 'stats' => 2,
      _ => widget.initialUnverifiedOnly ? 1 : 0,
    };
    _tabController = TabController(
      length: 3,
      vsync: this,
      initialIndex: initialIndex,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);
    final counts = ref.watch(sosCountsProvider).valueOrNull;
    final openCount = counts?.openCount ?? 0;
    final unverifiedCount = counts?.unverifiedCount ?? 0;
    final onWarning = semantic.onWarning;

    return AppLayout(
      customAppBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: MaterialLocalizations.of(context).backButtonTooltip,
          onPressed: () =>
              context.canPop() ? context.pop() : context.go(RouterPath.home),
        ),
        title: Text(
          l10n.routeSosCenter,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        elevation: 0,
      ),
      child: Column(
        children: [
          Material(
            color: cs.surface,
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              dividerColor: theme.dividerColor,
              tabs: [
                Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(l10n.sosTabOpen),
                      if (openCount > 0) ...[
                        const SizedBox(width: 8),
                        Badge(
                          label: Text('$openCount'),
                          backgroundColor: cs.error,
                          textColor: cs.onError,
                        ),
                      ],
                    ],
                  ),
                ),
                Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(l10n.sosTabResolved),
                      if (unverifiedCount > 0) ...[
                        const SizedBox(width: 8),
                        Badge(
                          label: Text('$unverifiedCount'),
                          backgroundColor: semantic.warning,
                          textColor: onWarning,
                        ),
                      ],
                    ],
                  ),
                ),
                Tab(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.bar_chart_rounded, size: 18),
                      const SizedBox(width: 6),
                      Text(l10n.sosTabStatistics),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                const _SosList(filter: SosFilter.open),
                _SosHistoryTab(
                  unverifiedOnly: _unverifiedOnly,
                  unverifiedCount: unverifiedCount,
                  onToggleUnverified: (val) =>
                      setState(() => _unverifiedOnly = val),
                ),
                const SosStatisticsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SosHistoryTab extends StatelessWidget {
  final bool unverifiedOnly;
  final int unverifiedCount;
  final ValueChanged<bool> onToggleUnverified;

  const _SosHistoryTab({
    required this.unverifiedOnly,
    required this.unverifiedCount,
    required this.onToggleUnverified,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);

    return Column(
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          alignment: Alignment.center,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilterChip(
                      selected: !unverifiedOnly,
                      label: Text(l10n.sosHistoryFilterAll),
                      onSelected: (_) => onToggleUnverified(false),
                    ),
                    FilterChip(
                      selected: unverifiedOnly,
                      avatar: Icon(
                        Icons.pending_actions_outlined,
                        size: 16,
                        color: unverifiedOnly
                            ? cs.onSecondaryContainer
                            : cs.onSurfaceVariant,
                      ),
                      label: Text(
                        unverifiedCount > 0
                            ? l10n.sosHistoryFilterUnverifiedCount(
                                unverifiedCount,
                              )
                            : l10n.sosHistoryFilterUnverified,
                      ),
                      onSelected: (_) => onToggleUnverified(true),
                    ),
                  ],
                ),
                if (unverifiedOnly) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: semantic.info.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: semantic.info.withValues(alpha: 0.35),
                      ),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 16,
                          color: semantic.info,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.sosHistoryUnverifiedHint,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: cs.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
        Expanded(
          child: _SosList(
            filter: unverifiedOnly ? SosFilter.unverified : SosFilter.resolved,
          ),
        ),
      ],
    );
  }
}

class _SosList extends ConsumerWidget {
  final SosFilter filter;

  const _SosList({required this.filter});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final state = ref.watch(sosListProvider(filter));
    final notifier = ref.read(sosListProvider(filter).notifier);

    if (state.isLoading && state.items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.error != null && state.items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(l10n.sosLoadFailed, style: theme.textTheme.bodyLarge),
            const SizedBox(height: 8),
            TextButton(onPressed: notifier.refresh, child: Text(l10n.retry)),
          ],
        ),
      );
    }

    final emptyMessage = switch (filter) {
      SosFilter.open => l10n.sosEmptyOpen,
      SosFilter.resolved => l10n.sosEmptyResolved,
      SosFilter.unverified => l10n.sosEmptyUnverified,
    };

    return RefreshIndicator(
      onRefresh: notifier.refresh,
      child: state.items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 48, 24, 24),
                  child: Text(
                    emptyMessage,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                ),
              ],
            )
          : Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 880),
                child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  itemCount: state.items.length + (state.hasMore ? 1 : 0),
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    if (index >= state.items.length) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Center(
                          child: OutlinedButton(
                            onPressed:
                                state.isLoadingMore ? null : notifier.loadMore,
                            child: state.isLoadingMore
                                ? const SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                    ),
                                  )
                                : Text(l10n.loadMore),
                          ),
                        ),
                      );
                    }
                    return _SosRow(sos: state.items[index]);
                  },
                ),
              ),
            ),
    );
  }
}

/// Dòng hiển thị tín hiệu SOS đã được thiết kế lại rõ ràng, chống tràn chữ (R12/R16).
class _SosRow extends ConsumerStatefulWidget {
  final SosAlertModel sos;

  const _SosRow({required this.sos});

  @override
  ConsumerState<_SosRow> createState() => _SosRowState();
}

class _SosRowState extends ConsumerState<_SosRow> {
  bool _submitting = false;

  SosAlertModel get sos => widget.sos;

  Future<void> _supplementVerification(BuildContext context) async {
    if (_submitting) return;
    final l10n = AppLocalizations.of(context)!;
    final result = await showSosVerificationDialog(
      context,
      senderName: sos.user.fullName,
      isSupplement: true,
    );
    if (result == null || !context.mounted) return;
    setState(() => _submitting = true);
    final error = await ref.read(sosAdminActionsProvider).verify(
          sos.id,
          falseAlarm: result.falseAlarm,
          note: result.note,
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (!context.mounted) return;
    Toast.show(
      error == null ? ToastType.success : ToastType.error,
      error ?? l10n.sosVerifiedToast,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);
    final urgent = sos.status == ESosStatus.active;
    final lost = sosSignalLost(sos);

    final Color bgColor;
    final Color borderColor;
    if (urgent) {
      bgColor = Color.alphaBlend(cs.error.withValues(alpha: 0.08), cs.surface);
      borderColor = cs.error.withValues(alpha: 0.45);
    } else if (sos.isOpen) {
      bgColor = Color.alphaBlend(semantic.warning.withValues(alpha: 0.07), cs.surface);
      borderColor = semantic.warning.withValues(alpha: 0.4);
    } else if (sos.needsAdminVerification) {
      bgColor = Color.alphaBlend(semantic.warning.withValues(alpha: 0.06), cs.surface);
      borderColor = semantic.warning.withValues(alpha: 0.4);
    } else {
      bgColor = cs.surface;
      borderColor = cs.outlineVariant;
    }

    return Material(
      color: bgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: borderColor, width: urgent ? 1.4 : 1.0),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push(RouterPath.sosDetailWithId(sos.id)),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Hàng 1: Avatar/badge + Tên người gửi + Trạng thái + Mũi tên
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      PersonAvatar(
                        avatarUrl: sos.user.avatarUrl,
                        name: sos.user.fullName,
                        radius: 21,
                      ),
                      if (sos.isOpen)
                        Positioned(
                          right: -2,
                          bottom: -2,
                          child: Container(
                            width: 14,
                            height: 14,
                            decoration: BoxDecoration(
                              color: urgent ? cs.error : semantic.warning,
                              shape: BoxShape.circle,
                              border: Border.all(color: cs.surface, width: 2),
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          sos.user.fullName,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: cs.onSurface,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          lost
                              ? l10n.sosSignalLost(
                                  formatSosDateTime(context, sos.lastLocationAt),
                                )
                              : l10n.sosSentAt(
                                  formatSosDateTime(context, sos.createdAt),
                                ),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: lost ? cs.error : cs.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SosStatusLabel(sos: sos),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
                ],
              ),

              // Hàng 2: Tọa độ + tin nhắn nếu có
              const SizedBox(height: 10),
              Row(
                children: [
                  Icon(
                    Icons.location_on_outlined,
                    size: 15,
                    color: cs.onSurfaceVariant,
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      '${sos.latitude.toStringAsFixed(5)}, ${sos.longitude.toStringAsFixed(5)}'
                      '${sos.message != null && sos.message!.trim().isNotEmpty ? ' · ${sos.message!.trim()}' : ''}',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: cs.onSurfaceVariant,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),

              // Hàng 3: Admin tiếp nhận (R12) hoặc trạng thái xác minh + nút bổ sung (R16)
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (sos.isOpen)
                    SosAssigneeChip(assignee: sos.acknowledgedBy)
                  else ...[
                    SosVerificationBadge(status: sos.verificationStatus),
                    if (sos.verifiedBy != null)
                      SosAssigneeChip(assignee: sos.verifiedBy, compact: true)
                    else if (sos.acknowledgedBy != null)
                      SosAssigneeChip(
                        assignee: sos.acknowledgedBy,
                        compact: true,
                      ),
                    if (sos.needsAdminVerification)
                      FilledButton.tonalIcon(
                        onPressed: _submitting
                            ? null
                            : () => _supplementVerification(context),
                        style: FilledButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                        ),
                        icon: _submitting
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.fact_check_outlined, size: 16),
                        label: Text(l10n.sosVerifySupplementButton),
                      ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
