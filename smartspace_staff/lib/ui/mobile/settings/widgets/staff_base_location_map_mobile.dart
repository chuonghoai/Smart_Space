import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import 'package:mobile_shared/core/theme/app_semantic_colors.dart';
import 'package:smartspace_staff/ui/mobile/settings/widgets/staff_base_location_map_types.dart';

Widget buildStaffBaseLocationMap({
  required BuildContext context,
  required double initialLat,
  required double initialLng,
  required ValueListenable<StaffMapMoveRequest?> moveRequest,
  required void Function(double lat, double lng) onLocationChanged,
}) {
  return _MobileStaffBaseLocationMap(
    initialLat: initialLat,
    initialLng: initialLng,
    moveRequest: moveRequest,
    onLocationChanged: onLocationChanged,
  );
}

class _MobileStaffBaseLocationMap extends StatefulWidget {
  final double initialLat;
  final double initialLng;
  final ValueListenable<StaffMapMoveRequest?> moveRequest;
  final void Function(double lat, double lng) onLocationChanged;

  const _MobileStaffBaseLocationMap({
    required this.initialLat,
    required this.initialLng,
    required this.moveRequest,
    required this.onLocationChanged,
  });

  @override
  State<_MobileStaffBaseLocationMap> createState() =>
      _MobileStaffBaseLocationMapState();
}

class _MobileStaffBaseLocationMapState
    extends State<_MobileStaffBaseLocationMap> {
  MapboxMap? _mapboxMap;
  int _lastHandledSeq = -1;

  @override
  void initState() {
    super.initState();
    widget.moveRequest.addListener(_onMoveRequested);
  }

  @override
  void dispose() {
    widget.moveRequest.removeListener(_onMoveRequested);
    super.dispose();
  }

  Future<void> _onMoveRequested() async {
    final req = widget.moveRequest.value;
    final map = _mapboxMap;
    if (req == null || req.seq == _lastHandledSeq || map == null || !mounted) {
      return;
    }
    _lastHandledSeq = req.seq;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    widget.onLocationChanged(req.lat, req.lng);
    await map.flyTo(
      CameraOptions(
        center: Point(coordinates: Position(req.lng, req.lat)),
        zoom: req.zoom ?? 16.0,
      ),
      MapAnimationOptions(duration: reduceMotion ? 0 : 600),
    );
  }

  Future<void> _onMapCreated(MapboxMap mapboxMap) async {
    _mapboxMap = mapboxMap;

    mapboxMap.addInteraction(
      TapInteraction.onMap((gestureContext) async {
        final coords = gestureContext.point.coordinates;
        final lat = coords.lat.toDouble();
        final lng = coords.lng.toDouble();
        if (!mounted) return;
        widget.onLocationChanged(lat, lng);
        final reduceMotion = MediaQuery.of(context).disableAnimations;
        await mapboxMap.easeTo(
          CameraOptions(center: Point(coordinates: Position(lng, lat))),
          MapAnimationOptions(duration: reduceMotion ? 0 : 300),
        );
      }, stopPropagation: false),
    );

    await mapboxMap.setCamera(
      CameraOptions(
        center: Point(
          coordinates: Position(widget.initialLng, widget.initialLat),
        ),
        zoom: 15.0,
        pitch: 0.0,
        bearing: 0.0,
      ),
    );

    await _enableLocationPuck(mapboxMap);
    await _onMoveRequested();
  }

  Future<void> _enableLocationPuck(MapboxMap map) async {
    if (!mounted) return;
    final info = AppSemanticColors.of(context).info;
    try {
      await map.location.updateSettings(
        LocationComponentSettings(
          enabled: true,
          pulsingEnabled: true,
          pulsingColor: info.toARGB32(),
          pulsingMaxRadius: 28.0,
          showAccuracyRing: true,
          accuracyRingColor: info.withValues(alpha: 0.15).toARGB32(),
          accuracyRingBorderColor: info.withValues(alpha: 0.3).toARGB32(),
        ),
      );
    } catch (_) {
      // Ignore if location permission is not granted yet.
    }
  }

  void _onCameraChanged(CameraChangedEventData eventData) {
    if (!mounted) return;
    final coords = eventData.cameraState.center.coordinates;
    widget.onLocationChanged(coords.lat.toDouble(), coords.lng.toDouble());
  }

  Future<void> _onMapIdle(MapIdleEventData _) async {
    final map = _mapboxMap;
    if (map == null || !mounted) return;
    try {
      final cam = await map.getCameraState();
      if (!mounted) return;
      final coords = cam.center.coordinates;
      widget.onLocationChanged(coords.lat.toDouble(), coords.lng.toDouble());
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return Stack(
      alignment: Alignment.center,
      children: [
        MapWidget(
          onMapCreated: _onMapCreated,
          onCameraChangeListener: _onCameraChanged,
          onMapIdleListener: _onMapIdle,
          styleUri: isDark ? MapboxStyles.DARK : MapboxStyles.STANDARD,
          gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
            Factory<EagerGestureRecognizer>(() => EagerGestureRecognizer()),
          },
        ),
        IgnorePointer(
          child: Transform.translate(
            offset: const Offset(0, -18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: cs.primary,
                    shape: BoxShape.circle,
                    border: Border.all(color: cs.surface, width: 2.5),
                    boxShadow: [
                      BoxShadow(
                        color: cs.shadow.withValues(alpha: 0.28),
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.location_on,
                    size: 22,
                    color: cs.onPrimary,
                  ),
                ),
                Container(
                  width: 6,
                  height: 6,
                  margin: const EdgeInsets.only(top: 2),
                  decoration: BoxDecoration(
                    color: cs.primary.withValues(alpha: 0.45),
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
