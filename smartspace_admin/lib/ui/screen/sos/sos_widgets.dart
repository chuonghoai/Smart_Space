import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_shared/core/theme/app_semantic_colors.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:smartspace_admin/features/sos/application/sos_admin_providers.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';
import 'package:smartspace_admin/ui/shared/image/person_avatar.dart';
import 'package:url_launcher/url_launcher.dart';

/// Quá lâu không có vị trí mới (client gửi mỗi 15 giây) thì coi như mất tín hiệu.
const Duration kSosSignalLostAfter = Duration(minutes: 2);

bool sosSignalLost(SosAlertModel sos) {
  final last = sos.lastLocationAt;
  return sos.isOpen &&
      last != null &&
      DateTime.now().difference(last.toLocal()) > kSosSignalLostAfter;
}

String formatSosDateTime(BuildContext context, DateTime? time) {
  if (time == null) return '—';
  final locale = Localizations.localeOf(context).toLanguageTag();
  return DateFormat('HH:mm:ss · dd/MM', locale).format(time.toLocal());
}

String formatSosShortDate(BuildContext context, DateTime? time) {
  if (time == null) return '—';
  final locale = Localizations.localeOf(context).toLanguageTag();
  return DateFormat('dd/MM/yyyy', locale).format(time.toLocal());
}

Future<void> callSosPhone(BuildContext context, String? phone) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);
  if (phone == null || phone.trim().isEmpty) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.noPhoneNumber)));
    return;
  }
  try {
    await launchUrl(Uri(scheme: 'tel', path: phone.replaceAll(RegExp(r'\s+'), '')));
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.cannotMakePhoneCall)));
  }
}

/// Mở chỉ đường Google Maps: ưu tiên app Google Maps đã cài, fallback sang web directions (R13).
Future<void> openSosGoogleMapsDirections(
  BuildContext context, {
  required double destLat,
  required double destLng,
  double? originLat,
  double? originLng,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final messenger = ScaffoldMessenger.of(context);

  final webQuery = <String, String>{
    'api': '1',
    'destination': '$destLat,$destLng',
    if (originLat != null && originLng != null) 'origin': '$originLat,$originLng',
    'travelmode': 'driving',
  };
  final webUri = Uri.https('www.google.com', '/maps/dir/', webQuery);

  if (!kIsWeb) {
    final List<Uri> nativeCandidates;
    if (defaultTargetPlatform == TargetPlatform.android) {
      nativeCandidates = [
        Uri.parse('google.navigation:q=$destLat,$destLng&mode=d'),
        Uri.parse('geo:$destLat,$destLng?q=$destLat,$destLng'),
      ];
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      nativeCandidates = [
        Uri.parse('comgooglemaps://?daddr=$destLat,$destLng&directionsmode=driving'),
      ];
    } else {
      nativeCandidates = const [];
    }

    for (final uri in nativeCandidates) {
      try {
        if (await canLaunchUrl(uri)) {
          final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
          if (launched) return;
        }
      } catch (_) {}
    }
  }

  try {
    final launched = await launchUrl(webUri, mode: LaunchMode.externalApplication);
    if (!launched) {
      messenger.showSnackBar(SnackBar(content: Text(l10n.sosCannotOpenMap)));
    }
  } catch (_) {
    messenger.showSnackBar(SnackBar(content: Text(l10n.sosCannotOpenMap)));
  }
}

/// Badge tròn biểu tượng SOS đảm bảo tương phản tốt ở cả Light và Dark Mode.
class SosIconBadge extends StatelessWidget {
  final bool open;
  final double size;

  const SosIconBadge({super.key, required this.open, this.size = 36});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: open ? scheme.error : scheme.surfaceContainerHighest,
        shape: BoxShape.circle,
      ),
      child: Icon(
        Icons.sos,
        color: open ? scheme.onError : scheme.onSurfaceVariant,
        size: size * 0.58,
      ),
    );
  }
}

/// Chip hiển thị Admin đang tiếp nhận (avatar + tên) hoặc trạng thái chưa ai tiếp nhận (R11/R12/R15).
class SosAssigneeChip extends StatelessWidget {
  final SosUserModel? assignee;
  final bool onUrgentSurface;
  final bool compact;

  const SosAssigneeChip({
    super.key,
    required this.assignee,
    this.onUrgentSurface = false,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);

    if (assignee == null) {
      final fg = onUrgentSurface ? cs.onErrorContainer : cs.error;
      final bg = onUrgentSurface
          ? cs.error.withValues(alpha: 0.14)
          : cs.error.withValues(alpha: 0.1);
      return Container(
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 10,
          vertical: compact ? 3 : 5,
        ),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: fg.withValues(alpha: 0.35)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.priority_high_rounded, size: compact ? 13 : 15, color: fg),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                l10n.sosUnassignedLabel,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: fg,
                  fontWeight: FontWeight.w600,
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );
    }

    final borderColor = onUrgentSurface
        ? cs.onErrorContainer.withValues(alpha: 0.25)
        : semantic.info.withValues(alpha: 0.35);
    final bgColor = onUrgentSurface
        ? cs.surface.withValues(alpha: 0.85)
        : Color.alphaBlend(semantic.info.withValues(alpha: 0.1), cs.surface);
    final textColor = onUrgentSurface ? cs.onSurface : cs.onSurface;

    return Container(
      padding: EdgeInsets.fromLTRB(
        compact ? 4 : 5,
        compact ? 3 : 4,
        compact ? 8 : 10,
        compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PersonAvatar(
            avatarUrl: assignee!.avatarUrl,
            name: assignee!.fullName,
            radius: compact ? 9 : 11,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              l10n.sosAcceptedByShort(assignee!.fullName),
              style: theme.textTheme.labelSmall?.copyWith(
                color: textColor,
                fontWeight: FontWeight.w600,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Nhãn trạng thái: chấm màu ngữ nghĩa + chữ rõ nét ở cả Light và Dark Mode.
class SosStatusLabel extends StatelessWidget {
  final SosAlertModel sos;
  final bool onUrgentSurface;

  const SosStatusLabel({
    super.key,
    required this.sos,
    this.onUrgentSurface = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final semantic = AppSemanticColors.of(context);

    final (Color dot, String label) = switch (sos.status) {
      ESosStatus.active => (
          onUrgentSurface
              ? theme.colorScheme.onErrorContainer
              : theme.colorScheme.error,
          l10n.sosStatusActive,
        ),
      ESosStatus.acknowledged => (semantic.warning, l10n.sosStatusAcknowledged),
      ESosStatus.resolved => switch (sos.verificationStatus) {
          ESosVerificationStatus.realSos => (
              semantic.success,
              l10n.sosVerificationReal,
            ),
          ESosVerificationStatus.falseAlarm => (
              theme.colorScheme.error,
              l10n.sosVerificationFalseAlarm,
            ),
          ESosVerificationStatus.unverified => (
              semantic.warning,
              l10n.sosVerificationPending,
            ),
        },
    };

    final textColor = onUrgentSurface
        ? theme.colorScheme.onErrorContainer
        : theme.colorScheme.onSurfaceVariant;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              color: textColor,
              fontWeight: FontWeight.w600,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

/// Returns a warning foreground color with >= 4.5:1 contrast on surfaces
/// in both Light and Dark themes (derived from theme semantic tokens).
Color sosWarningForeground(BuildContext context) {
  final theme = Theme.of(context);
  final semantic = AppSemanticColors.of(context);
  if (theme.brightness == Brightness.dark) {
    return semantic.warning;
  }
  return Color.lerp(semantic.warning, semantic.onWarning, 0.58)!;
}

/// Nhãn kết quả xác minh Admin (R16).
class SosVerificationBadge extends StatelessWidget {
  final ESosVerificationStatus status;

  const SosVerificationBadge({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);

    final (Color bgAccent, Color fgColor, IconData icon, String text) =
        switch (status) {
      ESosVerificationStatus.realSos => (
          semantic.success,
          semantic.success,
          Icons.verified_outlined,
          l10n.sosVerificationReal,
        ),
      ESosVerificationStatus.falseAlarm => (
          cs.error,
          cs.error,
          Icons.report_gmailerrorred_outlined,
          l10n.sosVerificationFalseAlarm,
        ),
      ESosVerificationStatus.unverified => (
          semantic.warning,
          sosWarningForeground(context),
          Icons.pending_actions_outlined,
          l10n.sosVerificationPending,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: bgAccent.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: bgAccent.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fgColor),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              text,
              style: theme.textTheme.labelSmall?.copyWith(
                color: fgColor,
                fontWeight: FontWeight.w700,
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class SosVerificationResult {
  final bool falseAlarm;
  final String? note;

  const SosVerificationResult({required this.falseAlarm, this.note});
}

/// Modal xác minh bắt buộc (R16): không chọn sẵn mặc định, Admin bắt buộc chọn 1 trong 2:
/// (1) "SOS đã được xử lý" (thật) hoặc (2) "SOS báo nhầm" + ghi chú tùy chọn.
Future<SosVerificationResult?> showSosVerificationDialog(
  BuildContext context, {
  required String senderName,
  bool isSupplement = false,
}) {
  return showDialog<SosVerificationResult>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PointerInterceptor(
      child: _SosVerificationDialog(
        senderName: senderName,
        isSupplement: isSupplement,
      ),
    ),
  );
}

class _SosVerificationDialog extends StatefulWidget {
  final String senderName;
  final bool isSupplement;

  const _SosVerificationDialog({
    required this.senderName,
    required this.isSupplement,
  });

  @override
  State<_SosVerificationDialog> createState() => _SosVerificationDialogState();
}

class _SosVerificationDialogState extends State<_SosVerificationDialog> {
  final _noteCtrl = TextEditingController();
  bool? _falseAlarm; // R16: bắt buộc Admin chọn rõ ràng, không chọn sẵn

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);

    return AlertDialog(
      title: Text(
        widget.isSupplement
            ? l10n.sosVerifySupplementTitle(widget.senderName)
            : l10n.sosResolveTitle(widget.senderName),
      ),
      content: SizedBox(
        width: 440,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.sosVerifyPromptSubtitle,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 14),
              _VerificationOptionCard(
                selected: _falseAlarm == false,
                accentColor: semantic.success,
                icon: Icons.verified_user_outlined,
                title: l10n.sosVerifyOptionReal,
                subtitle: l10n.sosVerifyOptionRealDesc,
                onTap: () => setState(() => _falseAlarm = false),
              ),
              const SizedBox(height: 10),
              _VerificationOptionCard(
                selected: _falseAlarm == true,
                accentColor: cs.error,
                icon: Icons.warning_amber_rounded,
                title: l10n.sosVerifyOptionFalse,
                subtitle: l10n.sosVerifyOptionFalseDesc,
                onTap: () => setState(() => _falseAlarm = true),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _noteCtrl,
                maxLength: kSosMaxNoteLength,
                maxLines: 3,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  labelText: l10n.sosResolveNote,
                  hintText: l10n.sosVerifyNoteHint,
                  border: const OutlineInputBorder(),
                ),
              ),
              if (_falseAlarm == null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 15,
                      color: cs.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        l10n.sosVerifySelectRequiredHint,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          onPressed: _falseAlarm == null
              ? null
              : () => Navigator.of(context).pop(
                    SosVerificationResult(
                      falseAlarm: _falseAlarm!,
                      note: _noteCtrl.text,
                    ),
                  ),
          child: Text(
            widget.isSupplement ? l10n.sosVerifySubmitButton : l10n.sosResolve,
          ),
        ),
      ],
    );
  }
}

class _VerificationOptionCard extends StatelessWidget {
  final bool selected;
  final Color accentColor;
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _VerificationOptionCard({
    required this.selected,
    required this.accentColor,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Material(
      color: selected
          ? Color.alphaBlend(accentColor.withValues(alpha: 0.12), cs.surface)
          : cs.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: selected ? accentColor : cs.outlineVariant,
              width: selected ? 1.8 : 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: selected ? accentColor : cs.onSurfaceVariant,
                size: 20,
              ),
              const SizedBox(width: 10),
              Icon(icon, color: accentColor, size: 20),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: cs.onSurface,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
