import 'package:flutter/material.dart';
import 'package:smartspace_admin/features/sos/models/sos_statistics_model.dart';

import 'sos_stats_heatmap_mobile.dart'
    if (dart.library.html) 'sos_stats_heatmap_web.dart'
    as platform_heatmap;

/// Bản đồ Mapbox thống kê mật độ SOS hoàn toàn độc lập (R14/R18).
/// Hiển thị cụm & heatmap làm nổi bật khu vực mật độ cao bằng màu ĐỎ.
class SosStatsHeatmapCard extends StatelessWidget {
  final List<SosStatPoint> points;
  final double height;

  const SosStatsHeatmapCard({
    super.key,
    required this.points,
    this.height = 340,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: Container(
        height: height,
        decoration: BoxDecoration(
          border: Border.all(color: cs.outlineVariant),
          borderRadius: BorderRadius.circular(14),
        ),
        child: platform_heatmap.buildSosStatsHeatmap(
          context: context,
          points: points,
        ),
      ),
    );
  }
}
