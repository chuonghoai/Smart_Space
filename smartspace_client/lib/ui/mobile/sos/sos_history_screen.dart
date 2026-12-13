import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_shared/core/theme/app_semantic_colors.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:smartspace_client/features/sos/providers/sos_history_provider.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/routes/router_path.dart';
import 'package:smartspace_client/ui/mobile/sos/widgets/sos_widgets.dart';

/// Màn hình Lịch sử SOS của Client (R6 & R7):
/// 2 tab (SOS đang hoạt động / Lịch sử đã đóng), cả 2 tab đều hỗ trợ infinite scroll.
/// Chạm vào một mục sẽ điều hướng bằng `context.push` sang màn Chi tiết SOS (R8).
class MobileSosHistoryScreen extends StatelessWidget {
  const MobileSosHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.sosHistory),
          centerTitle: true,
          bottom: TabBar(
            tabs: [
              Tab(text: l10n.sosHistoryTabActive),
              Tab(text: l10n.sosHistoryTabClosed),
            ],
          ),
        ),
        body: const TabBarView(
          children: [
            _SosHistoryTabList(tab: SosHistoryTab.active),
            _SosHistoryTabList(tab: SosHistoryTab.closed),
          ],
        ),
      ),
    );
  }
}

class _SosHistoryTabList extends ConsumerStatefulWidget {
  final SosHistoryTab tab;

  const _SosHistoryTabList({required this.tab});

  @override
  ConsumerState<_SosHistoryTabList> createState() => _SosHistoryTabListState();
}

class _SosHistoryTabListState extends ConsumerState<_SosHistoryTabList>
    with AutomaticKeepAliveClientMixin {
  final ScrollController _scrollController = ScrollController();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final state = ref.read(sosHistoryProvider(widget.tab));
    if (state.loadMoreError != null) return;
    if (_scrollController.position.extentAfter < 320) {
      ref.read(sosHistoryProvider(widget.tab).notifier).loadMore();
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final state = ref.watch(sosHistoryProvider(widget.tab));
    final notifier = ref.read(sosHistoryProvider(widget.tab).notifier);

    if (!state.hasLoaded && state.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (state.error != null && state.items.isEmpty) {
      return RefreshIndicator(
        onRefresh: notifier.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 64),
            Icon(Icons.error_outline_rounded, size: 44, color: scheme.error),
            const SizedBox(height: 12),
            Text(
              sanitizeSosErrorMessage(state.error, fallback: l10n.sosHistoryLoadFailed),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(color: scheme.onSurface),
            ),
            const SizedBox(height: 16),
            Center(
              child: FilledButton(
                onPressed: notifier.refresh,
                child: Text(l10n.retry),
              ),
            ),
          ],
        ),
      );
    }

    if (state.items.isEmpty) {
      final emptyText = widget.tab == SosHistoryTab.active
          ? l10n.sosHistoryEmptyActive
          : l10n.sosHistoryEmptyClosed;
      return RefreshIndicator(
        onRefresh: notifier.refresh,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 72),
            Center(
              child: Container(
                width: 64,
                height: 64,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  widget.tab == SosHistoryTab.active ? Icons.sos_rounded : Icons.history_rounded,
                  size: 32,
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              emptyText,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      );
    }

    final showFooter = state.isLoadingMore || state.loadMoreError != null;
    return RefreshIndicator(
      onRefresh: notifier.refresh,
      child: ListView.separated(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
        itemCount: state.items.length + (showFooter ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index >= state.items.length) {
            if (state.isLoadingMore) {
              return const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            return _LoadMoreRetryFooter(
              message: sanitizeSosErrorMessage(
                state.loadMoreError,
                fallback: l10n.sosHistoryLoadMoreFailed,
              ),
              retryLabel: l10n.retry,
              onRetry: notifier.retryLoadMore,
            );
          }
          final sos = state.items[index];
          return _SosHistoryItemCard(
            sos: sos,
            onTap: () => context.push(RouterPath.sosDetailWithId(sos.id)),
          );
        },
      ),
    );
  }
}

class _LoadMoreRetryFooter extends StatelessWidget {
  final String message;
  final String retryLabel;
  final VoidCallback onRetry;

  const _LoadMoreRetryFooter({
    required this.message,
    required this.retryLabel,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Material(
      color: scheme.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onRetry,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          child: Row(
            children: [
              Icon(Icons.error_outline_rounded, size: 20, color: scheme.error),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  message,
                  style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurface),
                ),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: onRetry,
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                child: Text(retryLabel),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SosHistoryItemCard extends StatelessWidget {
  final SosAlertModel sos;
  final VoidCallback onTap;

  const _SosHistoryItemCard({
    required this.sos,
    required this.onTap,
  });

  String? _reasonSummary(AppLocalizations l10n) {
    final note = sos.resolutionNote?.trim();
    if (note != null && note.isNotEmpty) return note;
    final clientNote = sos.clientCloseNote?.trim();
    if (clientNote != null && clientNote.isNotEmpty) return clientNote;
    return switch (sos.clientCloseReason) {
      ESosClientCloseReason.nowSafe => l10n.sosCloseReasonSafe,
      ESosClientCloseReason.falseAlarm => l10n.sosCloseReasonFalseAlarm,
      ESosClientCloseReason.other => l10n.sosCloseReasonOther,
      null => null,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);
    final assignedAdmin = resolveSosAssignedAdmin(sos);
    final isUrgent = sos.status == ESosStatus.active;
    final summary = _reasonSummary(l10n);

    return Material(
      color: isUrgent ? scheme.errorContainer.withValues(alpha: 0.45) : scheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: isUrgent ? scheme.error.withValues(alpha: 0.5) : scheme.outlineVariant,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: sos.isOpen ? scheme.error : scheme.surfaceContainerHighest,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      sos.isOpen ? Icons.sos_rounded : Icons.check_circle_outline_rounded,
                      size: 20,
                      color: sos.isOpen ? scheme.onError : semantic.success,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatSosDateTime(context, sos.createdAt),
                          style: theme.textTheme.titleSmall?.copyWith(
                            color: scheme.onSurface,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${sos.latitude.toStringAsFixed(5)}, ${sos.longitude.toStringAsFixed(5)}',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SosStatusChip(sos: sos),
                ],
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: scheme.outlineVariant),
              const SizedBox(height: 10),
              if (assignedAdmin != null)
                SosAssignedAdminTile(
                  admin: assignedAdmin,
                  label: l10n.sosAssignedAdminLabel,
                  avatarSize: 34,
                )
              else
                Row(
                  children: [
                    Icon(Icons.hourglass_top_rounded, size: 16, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.sosHistoryAwaitingAdmin,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              if (!sos.isOpen && summary != null && summary.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  summary,
                  style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
