import 'package:flutter/material.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';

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

  const SosMapboxCard({
    super.key,
    required this.sos,
    this.height = 300,
    this.adminLatitude,
    this.adminLongitude,
    this.borderRadius,
    this.showBorder = true,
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
    );

    final decorated = Container(
      height: height,
      decoration: showBorder
          ? BoxDecoration(
              border: Border.all(color: cs.outlineVariant),
              borderRadius: radius,
            )
          : null,
      child: mapChild,
    );

    if (radius == BorderRadius.zero) return decorated;
    return ClipRRect(borderRadius: radius, child: decorated);
  }
}
