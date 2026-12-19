import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';

Widget buildSosMapboxMap({
  required BuildContext context,
  required SosAlertModel sos,
  double? adminLatitude,
  double? adminLongitude,
  bool showRecenterButton = true,
}) {
  return _MobileSosMapboxMap(
    sos: sos,
    adminLatitude: adminLatitude,
    adminLongitude: adminLongitude,
    showRecenterButton: showRecenterButton,
  );
}

class _MobileSosMapboxMap extends StatefulWidget {
  final SosAlertModel sos;
  final double? adminLatitude;
  final double? adminLongitude;
  final bool showRecenterButton;

  const _MobileSosMapboxMap({
    required this.sos,
    this.adminLatitude,
    this.adminLongitude,
    this.showRecenterButton = true,
  });

  @override
  State<_MobileSosMapboxMap> createState() => _MobileSosMapboxMapState();
}

class _MobileSosMapboxMapState extends State<_MobileSosMapboxMap> {
  static const _pointSourceId = 'admin-sos-point-source';
  static const _haloLayerId = 'admin-sos-point-halo-layer';
  static const _pinLayerId = 'admin-sos-point-pin-layer';
  static const _trackSourceId = 'admin-sos-track-source';
  static const _trackLayerId = 'admin-sos-track-line-layer';
  static const _adminPointSourceId = 'admin-sos-admin-point-source';
  static const _adminHaloLayerId = 'admin-sos-admin-halo-layer';
  static const _adminPinLayerId = 'admin-sos-admin-pin-layer';

  MapboxMap? _mapboxMap;
  bool _styleReady = false;

  bool get _hasAdminPos =>
      widget.adminLatitude != null && widget.adminLongitude != null;

  @override
  void didUpdateWidget(covariant _MobileSosMapboxMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final moved = oldWidget.sos.latitude != widget.sos.latitude ||
        oldWidget.sos.longitude != widget.sos.longitude;
    final trackChanged = oldWidget.sos.track.length != widget.sos.track.length;
    final adminChanged = oldWidget.adminLatitude != widget.adminLatitude ||
        oldWidget.adminLongitude != widget.adminLongitude;
    if (moved || trackChanged || adminChanged) {
      _syncData(refitCamera: moved || (adminChanged && oldWidget.adminLatitude == null));
    }
  }

  String _pointGeoJson(SosAlertModel sos) => jsonEncode({
        'type': 'FeatureCollection',
        'features': [
          {
            'type': 'Feature',
            'geometry': {
              'type': 'Point',
              'coordinates': [sos.longitude, sos.latitude],
            },
            'properties': <String, Object?>{},
          },
        ],
      });

  String _adminPointGeoJson() {
    if (!_hasAdminPos) {
      return jsonEncode({'type': 'FeatureCollection', 'features': <Object>[]});
    }
    return jsonEncode({
      'type': 'FeatureCollection',
      'features': [
        {
          'type': 'Feature',
          'geometry': {
            'type': 'Point',
            'coordinates': [widget.adminLongitude!, widget.adminLatitude!],
          },
          'properties': <String, Object?>{},
        },
      ],
    });
  }

  String _trackGeoJson(SosAlertModel sos) {
    final coords = sos.track.length > 1
        ? sos.track.reversed.map((p) => [p.longitude, p.latitude]).toList()
        : <List<double>>[];
    return jsonEncode({
      'type': 'FeatureCollection',
      'features': coords.length > 1
          ? [
              {
                'type': 'Feature',
                'geometry': {
                  'type': 'LineString',
                  'coordinates': coords,
                },
                'properties': <String, Object?>{},
              },
            ]
          : <Object>[],
    });
  }

  Future<void> _onMapCreated(MapboxMap mapboxMap) async {
    _styleReady = false;
    _mapboxMap = mapboxMap;
    try {
      await _fitCamera(animated: false);
    } catch (e) {
      debugPrint('[SosMapboxMobile] onMapCreated fitCamera error: $e');
    }
  }

  Future<void> _onStyleLoaded(StyleLoadedEventData _) async {
    final map = _mapboxMap;
    if (map == null || !mounted) return;
    final cs = Theme.of(context).colorScheme;
    final style = map.style;

    try {
      if (!await style.styleSourceExists(_trackSourceId)) {
        await style.addSource(
          GeoJsonSource(id: _trackSourceId, data: _trackGeoJson(widget.sos)),
        );
      }
      if (!mounted || _mapboxMap != map) return;
      if (!await style.styleLayerExists(_trackLayerId)) {
        await style.addLayer(
          LineLayer(
            id: _trackLayerId,
            sourceId: _trackSourceId,
            lineColor: cs.error.toARGB32(),
            lineWidth: 3.5,
            lineOpacity: 0.85,
            lineCap: LineCap.ROUND,
            lineJoin: LineJoin.ROUND,
          ),
        );
      }

      if (!mounted || _mapboxMap != map) return;
      if (!await style.styleSourceExists(_pointSourceId)) {
        await style.addSource(
          GeoJsonSource(id: _pointSourceId, data: _pointGeoJson(widget.sos)),
        );
      }
      if (!mounted || _mapboxMap != map) return;
      if (!await style.styleLayerExists(_haloLayerId)) {
        await style.addLayer(
          CircleLayer(
            id: _haloLayerId,
            sourceId: _pointSourceId,
            circleRadius: 22.0,
            circleColor: cs.error.toARGB32(),
            circleOpacity: 0.22,
          ),
        );
      }
      if (!mounted || _mapboxMap != map) return;
      if (!await style.styleLayerExists(_pinLayerId)) {
        await style.addLayer(
          CircleLayer(
            id: _pinLayerId,
            sourceId: _pointSourceId,
            circleRadius: 9.0,
            circleColor: cs.error.toARGB32(),
            circleStrokeWidth: 3.0,
            circleStrokeColor: cs.surface.toARGB32(),
          ),
        );
      }

      // Điểm vị trí hiện tại của Admin (R13) — màu Primary tách biệt hoàn toàn với chấm Đỏ của người gửi SOS
      if (!mounted || _mapboxMap != map) return;
      if (!await style.styleSourceExists(_adminPointSourceId)) {
        await style.addSource(
          GeoJsonSource(id: _adminPointSourceId, data: _adminPointGeoJson()),
        );
      }
      if (!mounted || _mapboxMap != map) return;
      if (!await style.styleLayerExists(_adminHaloLayerId)) {
        await style.addLayer(
          CircleLayer(
            id: _adminHaloLayerId,
            sourceId: _adminPointSourceId,
            circleRadius: 18.0,
            circleColor: cs.primary.toARGB32(),
            circleOpacity: 0.22,
          ),
        );
      }
      if (!mounted || _mapboxMap != map) return;
      if (!await style.styleLayerExists(_adminPinLayerId)) {
        await style.addLayer(
          CircleLayer(
            id: _adminPinLayerId,
            sourceId: _adminPointSourceId,
            circleRadius: 8.0,
            circleColor: cs.primary.toARGB32(),
            circleStrokeWidth: 3.0,
            circleStrokeColor: cs.surface.toARGB32(),
          ),
        );
      }
      if (!mounted || _mapboxMap != map) return;
      _styleReady = true;
    } catch (e) {
      debugPrint('[SosMapboxMobile] onStyleLoaded error: $e');
    }
  }

  Future<void> _syncData({required bool refitCamera}) async {
    final map = _mapboxMap;
    if (map == null || !_styleReady || !mounted) return;
    try {
      await map.style.setStyleSourceProperty(
        _pointSourceId,
        'data',
        _pointGeoJson(widget.sos),
      );
      if (!mounted) return;
      await map.style.setStyleSourceProperty(
        _trackSourceId,
        'data',
        _trackGeoJson(widget.sos),
      );
      if (!mounted) return;
      await map.style.setStyleSourceProperty(
        _adminPointSourceId,
        'data',
        _adminPointGeoJson(),
      );
      if (refitCamera && mounted) {
        await _fitCamera(animated: true);
      }
    } catch (e) {
      debugPrint('[SosMapboxMobile] syncData error: $e');
    }
  }

  Future<void> _fitCamera({required bool animated}) async {
    final map = _mapboxMap;
    if (map == null || !mounted) return;

    try {
      CameraOptions target;
      if (_hasAdminPos) {
        final minLat = math.min(widget.sos.latitude, widget.adminLatitude!);
        final maxLat = math.max(widget.sos.latitude, widget.adminLatitude!);
        final minLng = math.min(widget.sos.longitude, widget.adminLongitude!);
        final maxLng = math.max(widget.sos.longitude, widget.adminLongitude!);
        final span = math.max((maxLat - minLat).abs(), (maxLng - minLng).abs());
        if (span < 0.0004) {
          target = CameraOptions(
            center: Point(
              coordinates: Position(widget.sos.longitude, widget.sos.latitude),
            ),
            zoom: 16.0,
          );
        } else {
          target = await map.cameraForCoordinateBounds(
            CoordinateBounds(
              southwest: Point(coordinates: Position(minLng, minLat)),
              northeast: Point(coordinates: Position(maxLng, maxLat)),
              infiniteBounds: false,
            ),
            MbxEdgeInsets(top: 64, left: 64, bottom: 64, right: 64),
            null,
            null,
            16.5,
            null,
          );
          if (!mounted) return;
        }
      } else {
        target = CameraOptions(
          center: Point(
            coordinates: Position(widget.sos.longitude, widget.sos.latitude),
          ),
          zoom: 16.0,
        );
      }

      if (animated) {
        await map.flyTo(target, MapAnimationOptions(duration: 450));
      } else {
        await map.setCamera(target);
      }
    } catch (e) {
      debugPrint('[SosMapboxMobile] fitCamera error: $e');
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
          key: ValueKey('admin-sos-mapbox-${isDark ? 'dark' : 'light'}'),
          onMapCreated: _onMapCreated,
          onStyleLoadedListener: _onStyleLoaded,
          styleUri: isDark ? MapboxStyles.DARK : MapboxStyles.STANDARD,
          gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
            Factory<OneSequenceGestureRecognizer>(
              () => EagerGestureRecognizer(),
            ),
          },
        ),
        if (widget.showRecenterButton)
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
                tooltip: l10n.sosMapRecenterTooltip,
                onPressed: () => _fitCamera(animated: true),
                constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                icon: Icon(
                  Icons.my_location_rounded,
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
