import 'package:flutter/material.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';

/// Bottom sheet cài đặt lớp hiển thị trên bản đồ Admin (mật độ phản ánh).
/// Bộ lọc trạng thái / thời gian nằm tập trung trong [MapFilterBottomSheet].
class MapSettingsBottomSheet extends StatefulWidget {
  final bool isDensityEnabled;
  final ValueChanged<bool> onDensityToggle;

  const MapSettingsBottomSheet({
    super.key,
    required this.isDensityEnabled,
    required this.onDensityToggle,
  });

  static Future<void> show(
    BuildContext context, {
    required bool isDensityEnabled,
    required ValueChanged<bool> onDensityToggle,
  }) {
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      // Web: sheet nằm đè lên iframe bản đồ (HtmlElementView) — không có
      // PointerInterceptor thì click rơi xuống iframe, Switch không bấm được.
      builder: (sheetContext) => PointerInterceptor(
        child: MapSettingsBottomSheet(
          isDensityEnabled: isDensityEnabled,
          onDensityToggle: onDensityToggle,
        ),
      ),
    );
  }

  @override
  State<MapSettingsBottomSheet> createState() => _MapSettingsBottomSheetState();
}

class _MapSettingsBottomSheetState extends State<MapSettingsBottomSheet> {
  late bool _isDensityEnabled;

  @override
  void initState() {
    super.initState();
    _isDensityEnabled = widget.isDensityEnabled;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;

    return Material(
      color: colorScheme.surface,
      borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
      elevation: 10,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.only(top: 12, bottom: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag handle
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(
                    color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 12),

              // Header
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: Row(
                  children: [
                    Icon(Icons.tune_rounded, color: colorScheme.primary, size: 22),
                    const SizedBox(width: 10),
                    Text(
                      l10n.mapSettings,
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                        color: colorScheme.onSurface,
                      ),
                    ),
                    const Spacer(),
                    IconButton(
                      icon: const Icon(Icons.close, size: 20),
                      onPressed: () => Navigator.of(context).pop(),
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              const SizedBox(height: 12),

              // Density Map Layer Toggle
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: colorScheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: colorScheme.outlineVariant.withValues(alpha: 0.5),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: colorScheme.primary.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Icon(Icons.layers_rounded, color: colorScheme.primary, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.mapDensityToggle,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurface,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              l10n.mapDensityDescription,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Switch(
                        value: _isDensityEnabled,
                        onChanged: (val) {
                          setState(() => _isDensityEnabled = val);
                          widget.onDensityToggle(val);
                        },
                        activeThumbColor: colorScheme.onPrimary,
                        activeTrackColor: colorScheme.primary,
                        inactiveThumbColor: colorScheme.onSurfaceVariant,
                        inactiveTrackColor: colorScheme.surfaceContainerHighest,
                        trackOutlineColor: WidgetStateProperty.resolveWith<Color?>((states) {
                          if (states.contains(WidgetState.selected)) {
                            return Colors.transparent;
                          }
                          return colorScheme.outline;
                        }),
                        thumbIcon: WidgetStateProperty.resolveWith<Icon?>((states) {
                          if (states.contains(WidgetState.selected)) {
                            return Icon(Icons.check, size: 14, color: colorScheme.primary);
                          }
                          return Icon(
                            Icons.close,
                            size: 14,
                            color: colorScheme.surfaceContainerLowest,
                          );
                        }),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
