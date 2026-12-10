import 'package:flutter/material.dart';
import 'package:mobile_shared/util/location_service.dart';
import 'package:smartspace_staff/l10n/app_localizations.dart';
import 'package:smartspace_staff/ui/mobile/settings/widgets/staff_base_location_map_mobile.dart'
    if (dart.library.html) 'package:smartspace_staff/ui/mobile/settings/widgets/staff_base_location_map_web.dart'
    as platform_map;
import 'package:smartspace_staff/ui/mobile/settings/widgets/staff_base_location_map_types.dart';

Future<({double lat, double lng})?> showStaffBaseLocationPickerModal(
  BuildContext context, {
  double? initialLat,
  double? initialLng,
}) {
  return showDialog<({double lat, double lng})>(
    context: context,
    barrierDismissible: true,
    builder: (_) => _StaffBaseLocationPickerModal(
      initialLat: initialLat ?? 10.8231,
      initialLng: initialLng ?? 106.6297,
    ),
  );
}

class _StaffBaseLocationPickerModal extends StatefulWidget {
  final double initialLat;
  final double initialLng;

  const _StaffBaseLocationPickerModal({
    required this.initialLat,
    required this.initialLng,
  });

  @override
  State<_StaffBaseLocationPickerModal> createState() =>
      _StaffBaseLocationPickerModalState();
}

class _StaffBaseLocationPickerModalState
    extends State<_StaffBaseLocationPickerModal> {
  late double _lat = widget.initialLat;
  late double _lng = widget.initialLng;
  bool _locating = false;
  String? _gpsError;
  int _moveSeq = 0;
  final ValueNotifier<StaffMapMoveRequest?> _moveRequest = ValueNotifier(null);

  @override
  void dispose() {
    _moveRequest.dispose();
    super.dispose();
  }

  Future<void> _locateMe(AppLocalizations l10n) async {
    if (_locating) return;
    setState(() {
      _locating = true;
      _gpsError = null;
    });
    final pos = await locationService.getCurrentPosition();
    if (!mounted) return;
    if (pos == null) {
      setState(() {
        _locating = false;
        _gpsError = l10n.staffLocationGpsFailed;
      });
      return;
    }
    _moveSeq++;
    setState(() {
      _locating = false;
      _lat = pos.latitude;
      _lng = pos.longitude;
    });
    _moveRequest.value = (
      lat: pos.latitude,
      lng: pos.longitude,
      zoom: 16.0,
      seq: _moveSeq,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;

    return Dialog(
      insetPadding: const EdgeInsets.all(6),
      backgroundColor: cs.surface,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      child: SizedBox(
        width: double.infinity,
        height: double.infinity,
        child: Column(
          children: [
            // Compact header
            Container(
              padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
              decoration: BoxDecoration(
                color: cs.surface,
                border: Border(bottom: BorderSide(color: theme.dividerColor)),
              ),
              child: Row(
                children: [
                  Icon(Icons.location_on_outlined, size: 20, color: cs.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.staffLocationPickerTitle,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, size: 20),
                    tooltip: l10n.cancel,
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Edge-to-edge Mapbox canvas
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    child: platform_map.buildStaffBaseLocationMap(
                      context: context,
                      initialLat: widget.initialLat,
                      initialLng: widget.initialLng,
                      moveRequest: _moveRequest,
                      onLocationChanged: (lat, lng) {
                        if (!mounted) return;
                        if (_lat != lat || _lng != lng || _gpsError != null) {
                          setState(() {
                            _lat = lat;
                            _lng = lng;
                            _gpsError = null;
                          });
                        }
                      },
                    ),
                  ),

                  // Compact floating hint pill
                  Positioned(
                    top: 10,
                    left: 10,
                    right: 56,
                    child: IgnorePointer(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: cs.surface.withValues(alpha: 0.92),
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(color: theme.dividerColor),
                          ),
                          child: Text(
                            l10n.staffLocationPickerHint,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: cs.onSurface,
                              fontWeight: FontWeight.w500,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Inline GPS failure message
                  if (_gpsError != null)
                    Positioned(
                      left: 10,
                      right: 72,
                      bottom: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: cs.errorContainer,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: cs.error.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          _gpsError!,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: cs.onErrorContainer,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),

                  // Mandatory My Location floating button (48x48dp touch target)
                  Positioned(
                    right: 12,
                    bottom: 12,
                    child: Tooltip(
                      message: l10n.myLocation,
                      child: Material(
                        color: cs.surface,
                        elevation: 2,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: theme.dividerColor),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: _locating ? null : () => _locateMe(l10n),
                          child: SizedBox(
                            width: 48,
                            height: 48,
                            child: Center(
                              child: _locating
                                  ? SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: cs.primary,
                                      ),
                                    )
                                  : Icon(
                                      Icons.my_location,
                                      color: cs.primary,
                                      size: 22,
                                    ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Compact bottom bar with live local coordinates & OK/Cancel
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              decoration: BoxDecoration(
                color: cs.surface,
                border: Border(top: BorderSide(color: theme.dividerColor)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerLow,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: theme.dividerColor),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.my_location_outlined,
                          size: 15,
                          color: cs.primary,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${l10n.staffBaseLatitudeLabel}: ${_lat.toStringAsFixed(6)}   ·   ${l10n.staffBaseLongitudeLabel}: ${_lng.toStringAsFixed(6)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: cs.onSurface,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          child: Text(l10n.cancel),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: FilledButton.icon(
                          onPressed: () =>
                              Navigator.pop(context, (lat: _lat, lng: _lng)),
                          icon: const Icon(Icons.check, size: 18),
                          label: Text(l10n.staffLocationPickerOk),
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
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
