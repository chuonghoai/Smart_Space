import 'dart:async';
import 'dart:convert';
// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:mobile_shared/features/sos/models/sos_alert_model.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';

Widget buildSosMapboxMap({
  required BuildContext context,
  required SosAlertModel sos,
  double? adminLatitude,
  double? adminLongitude,
  bool showRecenterButton = true,
}) {
  return _WebSosMapboxMap(
    sos: sos,
    adminLatitude: adminLatitude,
    adminLongitude: adminLongitude,
  );
}

class _WebSosMapboxMap extends StatefulWidget {
  final SosAlertModel sos;
  final double? adminLatitude;
  final double? adminLongitude;

  const _WebSosMapboxMap({
    required this.sos,
    this.adminLatitude,
    this.adminLongitude,
  });

  @override
  State<_WebSosMapboxMap> createState() => _WebSosMapboxMapState();
}

class _WebSosMapboxMapState extends State<_WebSosMapboxMap> {
  late final String _viewId;
  html.IFrameElement? _iframe;
  StreamSubscription<html.MessageEvent>? _sub;
  bool _registered = false;
  bool _ready = false;
  bool? _lastIsDark;
  late String _token;

  @override
  void initState() {
    super.initState();
    _token = dotenv.env['MAPBOX_ACCESS_TOKEN'] ?? '';
    _viewId = 'admin-sos-map-${identityHashCode(this)}';
    _sub = html.window.onMessage.listen(_onMessage);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (!_registered && _token.isNotEmpty) {
      _registered = true;
      _lastIsDark = isDark;
      _registerView();
    } else if (_lastIsDark != isDark) {
      _lastIsDark = isDark;
      _pushTheme();
    }
  }

  @override
  void didUpdateWidget(covariant _WebSosMapboxMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final moved = oldWidget.sos.latitude != widget.sos.latitude ||
        oldWidget.sos.longitude != widget.sos.longitude;
    final trackChanged = oldWidget.sos.track.length != widget.sos.track.length;
    final adminChanged = oldWidget.adminLatitude != widget.adminLatitude ||
        oldWidget.adminLongitude != widget.adminLongitude;
    if (moved || trackChanged || adminChanged) {
      _pushUpdate(fitBounds: moved || (adminChanged && oldWidget.adminLatitude == null));
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  List<List<double>> _trackCoords(SosAlertModel sos) {
    if (sos.track.length <= 1) return const [];
    return sos.track.reversed.map((p) => [p.longitude, p.latitude]).toList();
  }

  String _toHex(Color c) =>
      '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  void _registerView() {
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    final config = jsonEncode({
      'channel': _viewId,
      'token': _token,
      'style': isDark
          ? 'mapbox://styles/mapbox/dark-v11'
          : 'mapbox://styles/mapbox/streets-v12',
      'lat': widget.sos.latitude,
      'lng': widget.sos.longitude,
      'adminLat': widget.adminLatitude,
      'adminLng': widget.adminLongitude,
      'track': _trackCoords(widget.sos),
      'errorColor': _toHex(cs.error),
      'primaryColor': _toHex(cs.primary),
      'surfaceColor': _toHex(cs.surface),
    }).replaceAll('</', r'<\/');

    ui_web.platformViewRegistry.registerViewFactory(_viewId, (int viewId) {
      final iframe = html.IFrameElement()
        ..style.border = 'none'
        ..style.width = '100%'
        ..style.height = '100%'
        ..srcdoc = _html(config);
      _iframe = iframe;
      return iframe;
    });
  }

  void _onMessage(html.MessageEvent event) {
    final win = _iframe?.contentWindow;
    if (win == null || event.source != win) return;
    final raw = event.data;
    if (raw is! String || !mounted) return;
    try {
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic> || data['channel'] != _viewId) return;
      if (data['type'] == 'ready') {
        _ready = true;
        _pushTheme();
        _pushUpdate(fitBounds: true);
      }
    } catch (_) {}
  }

  void _pushTheme() {
    final win = _iframe?.contentWindow;
    if (!_ready || win == null || !mounted) return;
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    win.postMessage(
      jsonEncode({
        'channel': _viewId,
        'type': 'set_theme',
        'style': isDark
            ? 'mapbox://styles/mapbox/dark-v11'
            : 'mapbox://styles/mapbox/streets-v12',
        'errorColor': _toHex(cs.error),
        'primaryColor': _toHex(cs.primary),
        'surfaceColor': _toHex(cs.surface),
      }),
      '*',
    );
  }

  void _pushUpdate({required bool fitBounds}) {
    final win = _iframe?.contentWindow;
    if (!_ready || win == null) return;
    win.postMessage(
      jsonEncode({
        'channel': _viewId,
        'type': 'update_sos',
        'lat': widget.sos.latitude,
        'lng': widget.sos.longitude,
        'adminLat': widget.adminLatitude,
        'adminLng': widget.adminLongitude,
        'track': _trackCoords(widget.sos),
        'fitBounds': fitBounds,
      }),
      '*',
    );
  }

  String _html(String configJson) => '''
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8"/>
<meta name="viewport" content="width=device-width, initial-scale=1"/>
<link rel="stylesheet" href="https://api.mapbox.com/mapbox-gl-js/v3.9.4/mapbox-gl.css"/>
<script src="https://api.mapbox.com/mapbox-gl-js/v3.9.4/mapbox-gl.js"></script>
<style>
  * { margin: 0; padding: 0; box-sizing: border-box; }
  html, body, #map { width: 100%; height: 100%; overflow: hidden; }
</style>
</head>
<body>
<div id="map"></div>
<script>
var cfg = $configJson;
var currentStyle = cfg.style;
var latestState = {
  lng: cfg.lng,
  lat: cfg.lat,
  adminLng: cfg.adminLng,
  adminLat: cfg.adminLat,
  track: cfg.track
};
function post(m) { m.channel = cfg.channel; window.parent.postMessage(JSON.stringify(m), '*'); }
mapboxgl.accessToken = cfg.token;
var map = new mapboxgl.Map({
  container: 'map',
  style: cfg.style,
  center: [cfg.lng, cfg.lat],
  zoom: 16
});
map.addControl(new mapboxgl.NavigationControl(), 'top-right');

function pointGeoJson(lng, lat) {
  if (lng == null || lat == null) return { type: 'FeatureCollection', features: [] };
  return {
    type: 'FeatureCollection',
    features: [{ type: 'Feature', geometry: { type: 'Point', coordinates: [lng, lat] }, properties: {} }]
  };
}
function trackGeoJson(coords) {
  return {
    type: 'FeatureCollection',
    features: coords && coords.length > 1
      ? [{ type: 'Feature', geometry: { type: 'LineString', coordinates: coords }, properties: {} }]
      : []
  };
}
function fitView(lng, lat, adminLng, adminLat, animate) {
  if (adminLng != null && adminLat != null) {
    var bounds = new mapboxgl.LngLatBounds();
    bounds.extend([lng, lat]);
    bounds.extend([adminLng, adminLat]);
    map.fitBounds(bounds, { padding: 64, maxZoom: 16.5, duration: animate ? 450 : 0 });
  } else if (animate) {
    map.flyTo({ center: [lng, lat], zoom: 16, duration: 450 });
  } else {
    map.jumpTo({ center: [lng, lat], zoom: 16 });
  }
}

function ensureLayers() {
  if (!map.getSource('admin-sos-track')) {
    map.addSource('admin-sos-track', { type: 'geojson', data: trackGeoJson(latestState.track) });
    map.addLayer({
      id: 'admin-sos-track-line',
      type: 'line',
      source: 'admin-sos-track',
      layout: { 'line-cap': 'round', 'line-join': 'round' },
      paint: { 'line-color': cfg.errorColor, 'line-width': 3.5, 'line-opacity': 0.85 }
    });
  }
  if (!map.getSource('admin-sos-point')) {
    map.addSource('admin-sos-point', { type: 'geojson', data: pointGeoJson(latestState.lng, latestState.lat) });
    map.addLayer({
      id: 'admin-sos-point-halo',
      type: 'circle',
      source: 'admin-sos-point',
      paint: { 'circle-radius': 22, 'circle-color': cfg.errorColor, 'circle-opacity': 0.22 }
    });
    map.addLayer({
      id: 'admin-sos-point-pin',
      type: 'circle',
      source: 'admin-sos-point',
      paint: {
        'circle-radius': 9,
        'circle-color': cfg.errorColor,
        'circle-stroke-width': 3,
        'circle-stroke-color': cfg.surfaceColor
      }
    });
  }
  if (!map.getSource('admin-sos-admin-point')) {
    map.addSource('admin-sos-admin-point', { type: 'geojson', data: pointGeoJson(latestState.adminLng, latestState.adminLat) });
    map.addLayer({
      id: 'admin-sos-admin-halo',
      type: 'circle',
      source: 'admin-sos-admin-point',
      paint: { 'circle-radius': 18, 'circle-color': cfg.primaryColor, 'circle-opacity': 0.22 }
    });
    map.addLayer({
      id: 'admin-sos-admin-pin',
      type: 'circle',
      source: 'admin-sos-admin-point',
      paint: {
        'circle-radius': 8,
        'circle-color': cfg.primaryColor,
        'circle-stroke-width': 3,
        'circle-stroke-color': cfg.surfaceColor
      }
    });
  }
}

map.on('load', function() {
  ensureLayers();
  fitView(latestState.lng, latestState.lat, latestState.adminLng, latestState.adminLat, false);
  post({ type: 'ready' });
});

window.addEventListener('message', function(e) {
  if (typeof e.data !== 'string') return;
  try {
    var msg = JSON.parse(e.data);
    if (msg.channel !== cfg.channel) return;
    if (msg.type === 'update_sos') {
      latestState = {
        lng: msg.lng,
        lat: msg.lat,
        adminLng: msg.adminLng,
        adminLat: msg.adminLat,
        track: msg.track
      };
      var pt = map.getSource('admin-sos-point');
      if (pt) pt.setData(pointGeoJson(msg.lng, msg.lat));
      var tr = map.getSource('admin-sos-track');
      if (tr) tr.setData(trackGeoJson(msg.track));
      var ad = map.getSource('admin-sos-admin-point');
      if (ad) ad.setData(pointGeoJson(msg.adminLng, msg.adminLat));
      if (msg.fitBounds) fitView(msg.lng, msg.lat, msg.adminLng, msg.adminLat, true);
    } else if (msg.type === 'set_theme') {
      cfg.errorColor = msg.errorColor || cfg.errorColor;
      cfg.primaryColor = msg.primaryColor || cfg.primaryColor;
      cfg.surfaceColor = msg.surfaceColor || cfg.surfaceColor;
      if (msg.style && msg.style !== currentStyle) {
        currentStyle = msg.style;
        map.once('style.load', ensureLayers);
        map.setStyle(msg.style);
      }
    }
  } catch (_) {}
});
</script>
</body>
</html>
''';

  @override
  Widget build(BuildContext context) {
    if (_token.isEmpty) {
      final l10n = AppLocalizations.of(context)!;
      final cs = Theme.of(context).colorScheme;
      return Center(
        child: Text(
          l10n.sosCannotOpenMap,
          style: Theme.of(context)
              .textTheme
              .bodyMedium
              ?.copyWith(color: cs.onSurfaceVariant),
        ),
      );
    }
    return HtmlElementView(viewType: _viewId);
  }
}
