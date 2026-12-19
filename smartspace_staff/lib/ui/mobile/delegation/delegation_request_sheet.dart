import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:smartspace_staff/features/chat/data/chat_repository.dart';
import 'package:smartspace_staff/features/chat/models/conversation_model.dart';
import 'package:smartspace_staff/features/delegation/models/delegation_model.dart';
import 'package:smartspace_staff/features/delegation/providers/delegation_providers.dart';
import 'package:smartspace_staff/l10n/app_localizations.dart';
import 'package:smartspace_staff/routes/router_path.dart';

/// Bottom sheet nhờ đồng nghiệp làm giùm: chọn người → ghi chú → gửi.
/// Trả về true khi gửi thành công.
class DelegationRequestSheet extends ConsumerStatefulWidget {
  final String reportId;
  final DelegationReportStateModel state;

  const DelegationRequestSheet({super.key, required this.reportId, required this.state});

  static Future<bool?> show(BuildContext context, {required String reportId, required DelegationReportStateModel state}) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => DelegationRequestSheet(reportId: reportId, state: state),
    );
  }

  @override
  ConsumerState<DelegationRequestSheet> createState() => _DelegationRequestSheetState();
}

class _DelegationRequestSheetState extends ConsumerState<DelegationRequestSheet> {
  final _noteCtrl = TextEditingController();
  ColleagueModel? _selected;
  bool _sending = false;
  String? _openingChatForId;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _openChatWithColleague(ColleagueModel colleague) async {
    if (_openingChatForId != null || _sending) return;
    final l10n = AppLocalizations.of(context)!;
    final errorColor = Theme.of(context).colorScheme.error;
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final router = GoRouter.of(context);

    setState(() => _openingChatForId = colleague.id);
    try {
      final res = await ref.read(chatRepositoryProvider).createOrGetConversation(
            participantIds: [colleague.id],
          );
      if (!mounted) return;
      if (res.success && res.data != null) {
        final partner = ParticipantModel(
          userId: colleague.id,
          name: colleague.fullName,
          avatarUrl: colleague.avatarUrl,
          role: 'staff',
        );
        setState(() => _openingChatForId = null);
        navigator.pop();
        router.push(RouterPath.chatDetailWithId(res.data!.id), extra: partner);
        return;
      }
      setState(() => _openingChatForId = null);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              res.message.isNotEmpty ? res.message : l10n.delegationChatOpenFailed,
            ),
            backgroundColor: errorColor,
          ),
        );
    } catch (_) {
      if (!mounted) return;
      setState(() => _openingChatForId = null);
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(l10n.delegationChatOpenFailed),
            backgroundColor: errorColor,
          ),
        );
    }
  }

  Future<void> _send() async {
    final helper = _selected;
    if (helper == null || _sending) return;
    setState(() => _sending = true);

    final error = await ref.read(delegationActionsProvider).request(
          reportId: widget.reportId,
          helperId: helper.id,
          note: _noteCtrl.text,
        );
    if (!mounted) return;
    setState(() => _sending = false);

    if (error == null) {
      Navigator.of(context).pop(true);
      return;
    }
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(error), backgroundColor: Theme.of(context).colorScheme.error));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final colleagues = ref.watch(colleagueSearchProvider);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.85,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(
                l10n.delegationSheetTitle,
                style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: TextField(
                onChanged: (value) => ref.read(colleagueSearchProvider.notifier).search(value),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  hintText: l10n.delegationSearchHint,
                  prefixIcon: const Icon(Icons.search),
                  isDense: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Expanded(child: _ColleagueList(
              state: colleagues,
              selectedId: _selected?.id,
              openingChatForId: _openingChatForId,
              onSelected: (colleague) => setState(() => _selected = colleague),
              onMessageTap: _openChatWithColleague,
              onLoadMore: () => ref.read(colleagueSearchProvider.notifier).loadMore(),
              onRetry: () => ref.read(colleagueSearchProvider.notifier).loadFirst(),
            )),
            Divider(height: 1, color: cs.outlineVariant),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _noteCtrl,
                    maxLength: 500,
                    maxLines: 2,
                    minLines: 1,
                    decoration: InputDecoration(
                      labelText: l10n.delegationNoteLabel,
                      isDense: true,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_selected == null)
                    FilledButton.icon(
                      onPressed: null,
                      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                      icon: const Icon(Icons.send_rounded, size: 18),
                      label: Text(l10n.delegationChooseColleague),
                    )
                  else
                    Row(
                      children: [
                        OutlinedButton.icon(
                          onPressed: _openingChatForId != null || _sending
                              ? null
                              : () => _openChatWithColleague(_selected!),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 14),
                          ),
                          icon: _openingChatForId == _selected!.id
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(strokeWidth: 2),
                                )
                              : const Icon(Icons.chat_bubble_outline_rounded, size: 18),
                          label: Text(l10n.delegationChatAction),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: _sending ? null : _send,
                            style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(48)),
                            icon: _sending
                                ? SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: cs.onPrimary,
                                    ),
                                  )
                                : const Icon(Icons.send_rounded, size: 18),
                            label: Text(
                              l10n.delegationSendAction,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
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
}

class _ColleagueList extends StatelessWidget {
  final PagedState<ColleagueModel> state;
  final String? selectedId;
  final String? openingChatForId;
  final ValueChanged<ColleagueModel> onSelected;
  final ValueChanged<ColleagueModel> onMessageTap;
  final VoidCallback onLoadMore;
  final VoidCallback onRetry;

  const _ColleagueList({
    required this.state,
    required this.selectedId,
    required this.openingChatForId,
    required this.onSelected,
    required this.onMessageTap,
    required this.onLoadMore,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    if (state.isLoading && state.items.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.error != null && state.items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(state.error!, textAlign: TextAlign.center, style: theme.textTheme.bodyMedium),
            const SizedBox(height: 8),
            OutlinedButton(onPressed: onRetry, child: Text(l10n.retry)),
          ],
        ),
      );
    }
    if (state.items.isEmpty) {
      return Center(
        child: Text(l10n.delegationNoColleagues, style: theme.textTheme.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
      );
    }

    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.metrics.extentAfter < 200) onLoadMore();
        return false;
      },
      child: ListView.builder(
        itemCount: state.items.length + (state.isLoadingMore ? 1 : 0),
        itemBuilder: (context, index) {
          if (index >= state.items.length) {
            return const Padding(
              padding: EdgeInsets.all(12),
              child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
            );
          }
          final colleague = state.items[index];
          final selected = colleague.id == selectedId;
          return ListTile(
            onTap: () => onSelected(colleague),
            selected: selected,
            selectedTileColor: cs.primaryContainer.withValues(alpha: 0.35),
            contentPadding: const EdgeInsets.symmetric(horizontal: 20),
            leading: CircleAvatar(
              backgroundColor: cs.primaryContainer,
              foregroundImage: colleague.avatarUrl != null ? NetworkImage(colleague.avatarUrl!) : null,
              child: Icon(Icons.person, color: cs.onPrimaryContainer),
            ),
            title: Text(colleague.fullName, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: colleague.positionName != null
                ? Text(colleague.positionName!, maxLines: 1, overflow: TextOverflow.ellipsis)
                : null,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: l10n.delegationChatAction,
                  icon: openingChatForId == colleague.id
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          Icons.chat_bubble_outline_rounded,
                          size: 20,
                          color: cs.primary,
                        ),
                  onPressed: openingChatForId != null
                      ? null
                      : () => onMessageTap(colleague),
                ),
                const SizedBox(width: 4),
                Icon(
                  selected ? Icons.check_circle : Icons.radio_button_unchecked,
                  color: selected ? cs.primary : cs.outline,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
