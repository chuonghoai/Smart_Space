import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import 'package:smartspace_admin/features/sos/models/sos_statistics_model.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';

Widget buildSosStatsHeatmap({
  required BuildContext context,
  required List<SosStatPoint> points,
}) {
  return _MobileSosStatsHeatmap(points: points);
}

class _MobileSosStatsHeatmap extends StatefulWidget {
  final List<SosStatPoint> points;

  const _MobileSosStatsHeatmap({required this.points});

  @override
  State<_MobileSosStatsHeatmap> createState() => _MobileSosStatsHeatmapState();
}

class _MobileSosStatsHeatmapState extends State<_MobileSosStatsHeatmap> {
  static const _heatSourceId = 'admin-sos-stats-heat-source';
  static const _heatLayerId = 'admin-sos-stats-heatmap-layer';
  static const _clusterSourceId = 'admin-sos-stats-cluster-source';
  static const _clusterCircleLayerId = 'admin-sos-stats-cluster-circles';
  static const _clusterCountLayerId = 'admin-sos-stats-cluster-count';
  static const _unclusteredLayerId = 'admin-sos-stats-unclustered-points';

  static final _defaultCenter = Point(coordinates: Position(106.6297, 10.8231));

  MapboxMap? _mapboxMap;
  bool _styleReady = false;

  @override
  void didUpdateWidget(covariant _MobileSosStatsHeatmap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.points != widget.points) {
      _syncData(fit: true);
    }
  }

  String _geoJson(List<SosStatPoint> points) {
    final valid = points
        .where((p) => p.latitude != 0 || p.longitude != 0)
        .map(
          (p) => {
            'type': 'Feature',
            'geometry': {
              'type': 'Point',
              'coordinates': [p.longitude, p.latitude],
            },
            'properties': {
              'id': p.id,
              'verification': p.verificationStatus.apiValue,
            },
          },
        )
        .toList(growable: false);
    return jsonEncode({'type': 'FeatureCollection', 'features': valid});
  }

  Future<void> _onMapCreated(MapboxMap mapboxMap) async {
    _styleReady = false;
    _mapboxMap = mapboxMap;
    try {
      await _fitCamera(animated: false);
    } catch (e) {
      debugPrint('[SosStatsHeatmapMobile] onMapCreated fitCamera error: $e');
    }
  }

  Future<void> _onStyleLoaded(StyleLoadedEventData _) async {
    final map = _mapboxMap;
    if (map == null || !mounted) return;
    final cs = Theme.of(context).colorScheme;
    final style = map.style;
    final data = _geoJson(widget.points);

    try {
      // 1. Source không cluster dành riêng cho Heatmap mật độ đỏ (R18)
      if (!await style.styleSourceExists(_heatSourceId)) {
        await style.addSource(GeoJsonSource(id: _heatSourceId, data: data));
      }
      if (!mounted || _mapboxMap != map) return;
      if (!await style.styleLayerExists(_heatLayerId)) {
        await style.addLayer(
          HeatmapLayer(
            id: _heatLayerId,
            sourceId: _heatSourceId,
            maxZoom: 16.0,
            heatmapWeight: 1.0,
            heatmapIntensityExpression: [
              'interpolate',
              ['linear'],
              ['zoom'],
              0,
              1,
              15,
              3,
            ],
            heatmapRadiusExpression: [
              'interpolate',
              ['linear'],
              ['zoom'],
              0,
              10,
              12,
              26,
              15,
              36,
            ],
            heatmapOpacity: 0.78,
            heatmapColorExpression: [
              'interpolate',
              ['linear'],
              ['heatmap-density'],
              0.0,
              'rgba(0, 0, 0, 0)',
              0.2,
              'rgba(255, 202, 40, 0.55)',
              0.45,
              'rgba(251, 140, 0, 0.78)',
              0.7,
              'rgba(229, 57, 53, 0.90)',
              1.0,
              'rgba(183, 28, 28, 1.0)',
            ],
          ),
        );
      }

      // 2. Source cluster cho các cụm điểm SOS với màu đỏ ở mật độ cao
      if (!mounted || _mapboxMap != map) return;
      if (!await style.styleSourceExists(_clusterSourceId)) {
        await style.addSource(
          GeoJsonSource(
            id: _clusterSourceId,
            data: data,
            cluster: true,
            clusterRadius: 48,
            clusterMaxZoom: 15,
          ),
        );
      }
      if (!mounted || _mapboxMap != map) return;
      if (!await style.styleLayerExists(_clusterCircleLayerId)) {
        await style.addLayer(
          CircleLayer(
            id: _clusterCircleLayerId,
            sourceId: _clusterSourceId,
            filter: ['has', 'point_count'],
            circleColorExpression: [
              'step',
              ['get', 'point_count'],
              '#F9A825',
              5,
              '#EF6C00',
              10,
              '#C62828',
            ],
            circleRadiusExpression: [
              'step',
              ['get', 'point_count'],
              16,
              5,
              21,
              10,
              27,
            ],
            circleStrokeWidth: 2.0,
            circleStrokeColor: cs.surface.toARGB32(),
          ),
        );
      }
      if (!mounted || _mapboxMap != map) return;
      if (!await style.styleLayerExists(_clusterCountLayerId)) {
        await style.addLayer(
          SymbolLayer(
            id: _clusterCountLayerId,
            sourceId: _clusterSourceId,
            filter: ['has', 'point_count'],
            textFieldExpression: ['get', 'point_count_abbreviated'],
            textSize: 12.0,
            textColorExpression: [
              'step',
              ['get', 'point_count'],
              '#17201E',
              10,
              '#FFFFFF',
            ],
            textAllowOverlap: true,
          ),
        );
      }
      if (!mounted || _mapboxMap != map) return;
      if (!await style.styleLayerExists(_unclusteredLayerId)) {
        await style.addLayer(
          CircleLayer(
            id: _unclusteredLayerId,
            sourceId: _clusterSourceId,
            filter: [
              '!',
              ['has', 'point_count'],
            ],
            circleRadius: 6.5,
            circleColor: cs.error.toARGB32(),
            circleStrokeWidth: 2.0,
            circleStrokeColor: cs.surface.toARGB32(),
          ),
        );
      }
      if (!mounted || _mapboxMap != map) return;
      _styleReady = true;
    } catch (e) {
      debugPrint('[SosStatsHeatmapMobile] onStyleLoaded error: $e');
    }
  }

  Future<void> _syncData({required bool fit}) async {
    final map = _mapboxMap;
    if (map == null || !_styleReady || !mounted) return;
    try {
      final data = _geoJson(widget.points);
      await map.style.setStyleSourceProperty(_heatSourceId, 'data', data);
      if (!mounted) return;
      await map.style.setStyleSourceProperty(_clusterSourceId, 'data', data);
      if (fit && mounted) {
        await _fitCamera(animated: true);
      }
    } catch (e) {
      debugPrint('[SosStatsHeatmapMobile] syncData error: $e');
    }
  }

  Future<void> _fitCamera({required bool animated}) async {
    final map = _mapboxMap;
    if (map == null || !mounted) return;
    try {
      final valid = widget.points
          .where((p) => p.latitude != 0 || p.longitude != 0)
          .toList();
      CameraOptions target;
      if (valid.isEmpty) {
        target = CameraOptions(center: _defaultCenter, zoom: 11.0);
      } else if (valid.length == 1) {
        target = CameraOptions(
          center: Point(
            coordinates: Position(valid.first.longitude, valid.first.latitude),
          ),
          zoom: 14.0,
        );
      } else {
        double minLat = valid.first.latitude;
        double maxLat = valid.first.latitude;
        double minLng = valid.first.longitude;
        double maxLng = valid.first.longitude;
        for (final p in valid) {
          minLat = math.min(minLat, p.latitude);
          maxLat = math.max(maxLat, p.latitude);
          minLng = math.min(minLng, p.longitude);
          maxLng = math.max(maxLng, p.longitude);
        }
        final span = math.max((maxLat - minLat).abs(), (maxLng - minLng).abs());
        if (span < 0.0005) {
          target = CameraOptions(
            center: Point(coordinates: Position(minLng, minLat)),
            zoom: 14.5,
          );
        } else {
          target = await map.cameraForCoordinateBounds(
            CoordinateBounds(
              southwest: Point(coordinates: Position(minLng, minLat)),
              northeast: Point(coordinates: Position(maxLng, maxLat)),
              infiniteBounds: false,
            ),
            MbxEdgeInsets(top: 48, left: 48, bottom: 48, right: 48),
            null,
            null,
            15.0,
            null,
          );
          if (!mounted) return;
        }
      }

      if (animated) {
        await map.flyTo(target, MapAnimationOptions(duration: 450));
      } else {
        await map.setCamera(target);
      }
    } catch (e) {
      debugPrint('[SosStatsHeatmapMobile] fitCamera error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Stack(
      children: [
        MapWidget(
          key: ValueKey('admin-sos-stats-map-${isDark ? 'dark' : 'light'}'),
          onMapCreated: _onMapCreated,
          onStyleLoadedListener: _onStyleLoaded,
          styleUri: isDark ? MapboxStyles.DARK : MapboxStyles.STANDARD,
          gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
            Factory<OneSequenceGestureRecognizer>(
              () => EagerGestureRecognizer(),
            ),
          },
        ),
        Positioned(
          top: 10,
          right: 10,
          child: Material(
            color: cs.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
              side: BorderSide(color: cs.outlineVariant),
            ),
            child: IconButton(
              tooltip: l10n.sosStatsMapFitBoundsTooltip,
              onPressed: () => _fitCamera(animated: true),
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              icon: Icon(
                Icons.fit_screen_rounded,
                size: 20,
                color: cs.onSurface,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
