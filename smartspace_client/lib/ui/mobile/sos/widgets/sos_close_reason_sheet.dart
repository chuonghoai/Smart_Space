import 'package:flutter/material.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';

class SosCloseReasonResult {
  final ESosClientCloseReason reasonType;
  final String? reasonNote;

  const SosCloseReasonResult({
    required this.reasonType,
    this.reasonNote,
  });
}

/// Hiển thị biểu mẫu chọn lý do khi Client chủ động kết thúc SOS (R5).
Future<SosCloseReasonResult?> showSosCloseReasonSheet(BuildContext context) {
  return showModalBottomSheet<SosCloseReasonResult>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => const _SosCloseReasonSheet(),
  );
}

class _SosCloseReasonSheet extends StatefulWidget {
  const _SosCloseReasonSheet();

  @override
  State<_SosCloseReasonSheet> createState() => _SosCloseReasonSheetState();
}

class _SosCloseReasonSheetState extends State<_SosCloseReasonSheet> {
  static const int _maxNoteLength = 500;

  ESosClientCloseReason _selected = ESosClientCloseReason.nowSafe;
  final TextEditingController _noteCtrl = TextEditingController();
  String? _validationError;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final l10n = AppLocalizations.of(context)!;
    final trimmed = _noteCtrl.text.trim();
    if (_selected == ESosClientCloseReason.other && trimmed.isEmpty) {
      setState(() => _validationError = l10n.sosCloseReasonOtherRequired);
      return;
    }
    Navigator.of(context).pop(
      SosCloseReasonResult(
        reasonType: _selected,
        reasonNote: trimmed.isEmpty ? null : trimmed,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;

    final options = <(ESosClientCloseReason, String, IconData)>[
      (ESosClientCloseReason.nowSafe, l10n.sosCloseReasonSafe, Icons.verified_user_outlined),
      (ESosClientCloseReason.falseAlarm, l10n.sosCloseReasonFalseAlarm, Icons.notifications_off_outlined),
      (ESosClientCloseReason.other, l10n.sosCloseReasonOther, Icons.edit_note_rounded),
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 4, 20, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.sosCloseReasonTitle,
              style: theme.textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Text(
              l10n.sosCloseReasonSubtitle,
              style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: 16),
            for (final (reason, label, icon) in options) ...[
              _ReasonOptionTile(
                label: label,
                icon: icon,
                selected: _selected == reason,
                onTap: () {
                  setState(() {
                    _selected = reason;
                    if (_selected != ESosClientCloseReason.other) {
                      _validationError = null;
                    }
                  });
                },
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 8),
            TextField(
              controller: _noteCtrl,
              maxLength: _maxNoteLength,
              maxLines: 3,
              textInputAction: TextInputAction.done,
              onChanged: (_) {
                if (_validationError != null) {
                  setState(() => _validationError = null);
                }
              },
              decoration: InputDecoration(
                labelText: _selected == ESosClientCloseReason.other
                    ? l10n.sosCloseReasonOther
                    : l10n.sosCloseReasonNoteLabel,
                hintText: l10n.sosCloseReasonOtherHint,
                errorText: _validationError,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    child: Text(l10n.cancel),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: _submit,
                    style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
                    child: Text(l10n.sosConfirmEndAction),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ReasonOptionTile extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  const _ReasonOptionTile({
    required this.label,
    required this.icon,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      selected: selected,
      inMutuallyExclusiveGroup: true,
      button: true,
      child: Material(
        color: selected ? scheme.primaryContainer.withValues(alpha: 0.45) : scheme.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected ? 1.5 : 1,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Icon(
                  icon,
                  size: 20,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    label,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      color: scheme.onSurface,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ),
                Icon(
                  selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  size: 22,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
