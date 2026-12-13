import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_shared/core/theme/app_semantic_colors.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:smartspace_client/l10n/app_localizations.dart';
import 'package:smartspace_client/ui/mobile/emergency/widgets/emergency_contact_widgets.dart';
import 'package:smartspace_client/ui/shared/image/app_network_image.dart';

/// Giờ:phút:giây theo ngôn ngữ đang dùng.
String formatSosTime(BuildContext context, DateTime? time) {
  if (time == null) return '—';
  return DateFormat.Hms(Localizations.localeOf(context).toLanguageTag()).format(time.toLocal());
}

/// Ngày và giờ đầy đủ cho lịch sử và chi tiết SOS.
String formatSosDateTime(BuildContext context, DateTime? time) {
  if (time == null) return '—';
  final locale = Localizations.localeOf(context).toLanguageTag();
  return DateFormat('HH:mm · dd/MM/yyyy', locale).format(time.toLocal());
}

/// Xác định Quản trị viên phụ trách SOS, loại trừ trường hợp client tự đóng (`resolvedBy` là chính user).
SosUserModel? resolveSosAssignedAdmin(SosAlertModel sos) {
  final resolvedByAdmin =
      (sos.resolution == ESosResolution.safeByUser || sos.resolvedBy?.id == sos.user.id)
          ? null
          : sos.resolvedBy;
  return sos.acknowledgedBy ?? resolvedByAdmin ?? sos.verifiedBy;
}

/// Chuyển chuỗi lỗi thô/exception kỹ thuật sang thông điệp thân thiện đã L10n.
String sanitizeSosErrorMessage(String? raw, {required String fallback}) {
  final trimmed = raw?.trim();
  if (trimmed == null || trimmed.isEmpty) return fallback;
  if (trimmed.contains('\n') || trimmed.length > 160) return fallback;
  final lower = trimmed.toLowerCase();
  const technicalMarkers = <String>[
    'exception',
    'error:',
    'typeerror',
    'stateerror',
    'rangeerror',
    'assertionerror',
    'null check operator',
    'is not a subtype of',
    'stacktrace',
    'package:',
    '.dart:',
    'dioexception',
    'status code of',
    'http status error',
    'requestoptions',
    'xmlhttprequest',
    'os error',
    'errno =',
    'connection refused',
    'failed host lookup',
  ];
  for (final marker in technicalMarkers) {
    if (lower.contains(marker)) return fallback;
  }
  if (RegExp(r'#\d+\s').hasMatch(trimmed) || RegExp(r'\b[A-Z]\w*Exception\b').hasMatch(trimmed)) {
    return fallback;
  }
  return trimmed;
}

/// Bốn số khẩn cấp quốc gia, mỗi nút gọi thẳng.
class SosEmergencyNumbers extends StatelessWidget {
  const SosEmergencyNumbers({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final numbers = [
      ('113', l10n.sosCallPolice),
      ('115', l10n.sosCallAmbulance),
      ('114', l10n.sosCallFire),
      ('112', l10n.sosCallRescue),
    ];
    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: numbers.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        mainAxisExtent: 52,
      ),
      itemBuilder: (context, index) {
        final (number, label) = numbers[index];
        return OutlinedButton.icon(
          onPressed: () => callEmergencyPhone(context, number),
          icon: const Icon(Icons.call_outlined, size: 20),
          label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          ),
        );
      },
    );
  }
}

/// Khối trạng thái lớn ở đầu màn hình SOS: nền đỏ khi còn mở, nền trung tính khi đã kết thúc.
class SosStatusPanel extends StatelessWidget {
  final bool open;
  final String title;
  final List<Widget> details;

  const SosStatusPanel({super.key, required this.open, required this.title, this.details = const []});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final background = open ? scheme.errorContainer : scheme.surfaceContainerLow;
    final foreground = open ? scheme.onErrorContainer : scheme.onSurface;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(16),
        border: open ? Border.all(color: scheme.error.withValues(alpha: 0.4)) : null,
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: foreground),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: open ? scheme.error : scheme.surfaceContainerHighest,
                shape: BoxShape.circle,
              ),
              child: Icon(
                open ? Icons.sos : Icons.check_circle_outline,
                color: open ? scheme.onError : foreground,
                size: 26,
              ),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              style: theme.textTheme.titleLarge?.copyWith(color: foreground, fontWeight: FontWeight.w700),
            ),
            if (details.isNotEmpty) ...[
              const SizedBox(height: 8),
              ...details,
            ],
          ],
        ),
      ),
    );
  }
}

/// Dòng phụ trong khối trạng thái, cùng màu chữ với khối.
class SosStatusLine extends StatelessWidget {
  final String text;
  final IconData? icon;

  const SosStatusLine(this.text, {super.key, this.icon});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = DefaultTextStyle.of(context).style.color;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 6),
          ],
          Expanded(child: Text(text, style: theme.textTheme.bodyMedium?.copyWith(color: color))),
        ],
      ),
    );
  }
}

/// Avatar tròn hiển thị quản trị viên tiếp nhận / xử lý SOS (fallback chữ cái đầu rõ nét cả 2 mode).
class SosAdminAvatar extends StatelessWidget {
  final SosUserModel admin;
  final double size;

  const SosAdminAvatar({
    super.key,
    required this.admin,
    this.size = 40,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final trimmed = admin.fullName.trim();
    final initial = trimmed.isNotEmpty ? trimmed.substring(0, 1).toUpperCase() : '?';

    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        shape: BoxShape.circle,
      ),
      child: Text(
        initial,
        style: theme.textTheme.titleSmall?.copyWith(
          color: scheme.onPrimaryContainer,
          fontWeight: FontWeight.w700,
          fontSize: size * 0.42,
        ),
      ),
    );

    return AppNetworkImage(
      url: admin.avatarUrl,
      width: size,
      height: size,
      isCircle: true,
      errorWidget: fallback,
      placeholderWidget: fallback,
    );
  }
}

/// Hàng hiển thị thông tin quản trị viên phụ trách (avatar + tên + chú thích).
class SosAssignedAdminTile extends StatelessWidget {
  final SosUserModel admin;
  final String? label;
  final String? subtitle;
  final bool onUrgentSurface;
  final double avatarSize;

  const SosAssignedAdminTile({
    super.key,
    required this.admin,
    this.label,
    this.subtitle,
    this.onUrgentSurface = false,
    this.avatarSize = 40,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final primaryText = onUrgentSurface ? scheme.onErrorContainer : scheme.onSurface;
    final secondaryText = onUrgentSurface
        ? scheme.onErrorContainer.withValues(alpha: 0.85)
        : scheme.onSurfaceVariant;

    return Row(
      children: [
        SosAdminAvatar(admin: admin, size: avatarSize),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              if (label != null && label!.isNotEmpty)
                Text(
                  label!,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: secondaryText,
                    fontWeight: FontWeight.w500,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              Text(
                admin.fullName,
                style: theme.textTheme.titleSmall?.copyWith(
                  color: primaryText,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (subtitle != null && subtitle!.isNotEmpty)
                Text(
                  subtitle!,
                  style: theme.textTheme.bodySmall?.copyWith(color: secondaryText),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Nhãn trạng thái SOS theo màu ngữ nghĩa (`AppSemanticColors`) đảm bảo tương phản Light & Dark.
class SosStatusChip extends StatelessWidget {
  final SosAlertModel sos;
  final bool onUrgentSurface;

  const SosStatusChip({
    super.key,
    required this.sos,
    this.onUrgentSurface = false,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final semantic = AppSemanticColors.of(context);

    final (Color dot, String label) = switch (sos.status) {
      ESosStatus.active => (
          onUrgentSurface ? scheme.onErrorContainer : scheme.error,
          l10n.sosStatusWaiting,
        ),
      ESosStatus.acknowledged => (
          onUrgentSurface ? scheme.onErrorContainer : semantic.warning,
          l10n.sosStatusHandling,
        ),
      ESosStatus.resolved => (
          semantic.success,
          l10n.sosStatusResolved,
        ),
    };

    final bg = onUrgentSurface
        ? scheme.error.withValues(alpha: 0.16)
        : dot.withValues(alpha: 0.12);
    final fg = onUrgentSurface ? scheme.onErrorContainer : scheme.onSurface;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: onUrgentSurface ? scheme.onErrorContainer.withValues(alpha: 0.35) : dot.withValues(alpha: 0.35),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: fg,
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// Hộp thoại hiển thị khi Quản trị viên đã hoàn tất SOS của Client (R4):
/// hiện avatar + tên Admin + ghi chú hoàn tất.
Future<void> showSosAdminCompletedDialog(BuildContext context, SosAlertModel sos) {
  final l10n = AppLocalizations.of(context)!;
  final theme = Theme.of(context);
  final scheme = theme.colorScheme;
  final semantic = AppSemanticColors.of(context);
  final admin = sos.resolvedBy ?? sos.acknowledgedBy;
  final note = sos.resolutionNote?.trim();

  return showDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => AlertDialog(
      icon: Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: semantic.success.withValues(alpha: 0.14),
          shape: BoxShape.circle,
        ),
        child: Icon(Icons.check_circle_outline_rounded, color: semantic.success, size: 28),
      ),
      title: Text(l10n.sosCompletedByAdminTitle),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (admin != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerLow,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: SosAssignedAdminTile(
                admin: admin,
                label: l10n.sosAssignedAdminLabel,
                subtitle: l10n.sosCompletedByAdminSubtitle(admin.fullName),
              ),
            ),
          ] else
            Text(
              l10n.sosEndedByAdmin,
              style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          const SizedBox(height: 12),
          Text(
            l10n.sosAdminNoteLabel,
            style: theme.textTheme.labelMedium?.copyWith(
              color: scheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: scheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: scheme.outlineVariant),
            ),
            child: Text(
              (note != null && note.isNotEmpty) ? note : l10n.sosAdminNoNote,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: (note != null && note.isNotEmpty) ? scheme.onSurface : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: Text(l10n.sosCloseAndReturnHome),
        ),
      ],
    ),
  );
}
