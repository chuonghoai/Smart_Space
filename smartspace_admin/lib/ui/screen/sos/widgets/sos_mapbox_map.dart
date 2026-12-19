import 'package:flutter/material.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import 'sos_mapbox_map_mobile.dart'
    if (dart.library.html) 'sos_mapbox_map_web.dart'
    as platform_map;

/// Khung bản đồ Mapbox hoàn toàn độc lập cho SOS (R10/R13/R14).
/// Chỉ hiển thị vị trí người gửi SOS, đường đi SOS và (tùy chọn) vị trí hiện tại của Admin.
class SosMapboxCard extends StatelessWidget {
  final SosAlertModel sos;
  final double? height;
  final double? adminLatitude;
  final double? adminLongitude;
  final BorderRadius? borderRadius;
  final bool showBorder;
  final VoidCallback? onTap;
  final String? tapTooltip;

  const SosMapboxCard({
    super.key,
    required this.sos,
    this.height = 300,
    this.adminLatitude,
    this.adminLongitude,
    this.borderRadius,
    this.showBorder = true,
    this.onTap,
    this.tapTooltip,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final radius = borderRadius ?? BorderRadius.circular(12);
    final mapChild = platform_map.buildSosMapboxMap(
      context: context,
      sos: sos,
      adminLatitude: adminLatitude,
      adminLongitude: adminLongitude,
      showRecenterButton: onTap == null,
    );

    final content = onTap == null
        ? mapChild
        : Stack(
            fit: StackFit.expand,
            children: [
              mapChild,
              Positioned.fill(
                child: PointerInterceptor(
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: onTap,
                      child: Semantics(
                        button: true,
                        label: tapTooltip,
                        child: const SizedBox.expand(),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 10,
                right: 10,
                child: IgnorePointer(
                  child: Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: cs.surface.withValues(alpha: 0.92),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: cs.outlineVariant),
                    ),
                    child: Icon(
                      Icons.open_in_full_rounded,
                      size: 18,
                      color: cs.onSurface,
                    ),
                  ),
                ),
              ),
            ],
          );

    final decorated = Container(
      height: height,
      decoration: showBorder
          ? BoxDecoration(
              border: Border.all(color: cs.outlineVariant),
              borderRadius: radius,
            )
          : null,
      child: content,
    );

    if (radius == BorderRadius.zero) return decorated;
    return ClipRRect(borderRadius: radius, child: decorated);
  }
}
