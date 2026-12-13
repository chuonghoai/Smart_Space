import 'dart:async';
import 'dart:convert';
// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:smartspace_admin/features/sos/models/sos_statistics_model.dart';
import 'package:smartspace_admin/l10n/app_localizations.dart';

Widget buildSosStatsHeatmap({
  required BuildContext context,
  required List<SosStatPoint> points,
}) {
  return _WebSosStatsHeatmap(points: points);
}

class _WebSosStatsHeatmap extends StatefulWidget {
  final List<SosStatPoint> points;

  const _WebSosStatsHeatmap({required this.points});

  @override
  State<_WebSosStatsHeatmap> createState() => _WebSosStatsHeatmapState();
}

class _WebSosStatsHeatmapState extends State<_WebSosStatsHeatmap> {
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
    _viewId = 'admin-sos-stats-map-${identityHashCode(this)}';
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
  void didUpdateWidget(covariant _WebSosStatsHeatmap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.points != widget.points) {
      _pushPoints();
    }
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  List<Map<String, dynamic>> _pointList(List<SosStatPoint> points) {
    return points
        .where((p) => p.latitude != 0 || p.longitude != 0)
        .map(
          (p) => {
            'id': p.id,
            'lat': p.latitude,
            'lng': p.longitude,
          },
        )
        .toList(growable: false);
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
      'points': _pointList(widget.points),
      'errorColor': _toHex(cs.error),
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
        _pushPoints();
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
        'surfaceColor': _toHex(cs.surface),
      }),
      '*',
    );
  }

  void _pushPoints() {
    final win = _iframe?.contentWindow;
    if (!_ready || win == null) return;
    win.postMessage(
      jsonEncode({
        'channel': _viewId,
        'type': 'update_points',
        'points': _pointList(widget.points),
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
var latestPoints = cfg.points || [];
function post(m) { m.channel = cfg.channel; window.parent.postMessage(JSON.stringify(m), '*'); }
mapboxgl.accessToken = cfg.token;
var map = new mapboxgl.Map({
  container: 'map',
  style: cfg.style,
  center: [106.6297, 10.8231],
  zoom: 11
});
map.addControl(new mapboxgl.NavigationControl(), 'top-right');

function toGeoJson(pts) {
  return {
    type: 'FeatureCollection',
    features: (pts || []).map(function(p) {
      return {
        type: 'Feature',
        geometry: { type: 'Point', coordinates: [p.lng, p.lat] },
        properties: { id: p.id }
      };
    })
  };
}

function fitPoints(pts) {
  if (!pts || pts.length === 0) return;
  if (pts.length === 1) {
    map.flyTo({ center: [pts[0].lng, pts[0].lat], zoom: 14, duration: 400 });
    return;
  }
  var bounds = new mapboxgl.LngLatBounds();
  pts.forEach(function(p) { bounds.extend([p.lng, p.lat]); });
  map.fitBounds(bounds, { padding: 48, maxZoom: 15, duration: 400 });
}

function ensureLayers() {
  var data = toGeoJson(latestPoints);
  if (!map.getSource('admin-sos-stats-heat')) {
    map.addSource('admin-sos-stats-heat', { type: 'geojson', data: data });
    map.addLayer({
      id: 'admin-sos-stats-heatmap-layer',
      type: 'heatmap',
      source: 'admin-sos-stats-heat',
      maxzoom: 16,
      paint: {
        'heatmap-weight': 1,
        'heatmap-intensity': ['interpolate', ['linear'], ['zoom'], 0, 1, 15, 3],
        'heatmap-radius': ['interpolate', ['linear'], ['zoom'], 0, 10, 12, 26, 15, 36],
        'heatmap-opacity': 0.78,
        'heatmap-color': [
          'interpolate', ['linear'], ['heatmap-density'],
          0.0, 'rgba(0,0,0,0)',
          0.2, 'rgba(255,202,40,0.55)',
          0.45, 'rgba(251,140,0,0.78)',
          0.7, 'rgba(229,57,53,0.90)',
          1.0, 'rgba(183,28,28,1.0)'
        ]
      }
    });
  }

  if (!map.getSource('admin-sos-stats-cluster')) {
    map.addSource('admin-sos-stats-cluster', {
      type: 'geojson',
      data: data,
      cluster: true,
      clusterMaxZoom: 15,
      clusterRadius: 48
    });
    map.addLayer({
      id: 'admin-sos-stats-cluster-circles',
      type: 'circle',
      source: 'admin-sos-stats-cluster',
      filter: ['has', 'point_count'],
      paint: {
        'circle-color': ['step', ['get', 'point_count'], '#F9A825', 5, '#EF6C00', 10, '#C62828'],
        'circle-radius': ['step', ['get', 'point_count'], 16, 5, 21, 10, 27],
        'circle-stroke-width': 2,
        'circle-stroke-color': cfg.surfaceColor
      }
    });
    map.addLayer({
      id: 'admin-sos-stats-cluster-count',
      type: 'symbol',
      source: 'admin-sos-stats-cluster',
      filter: ['has', 'point_count'],
      layout: {
        'text-field': ['get', 'point_count_abbreviated'],
        'text-size': 12
      },
      paint: { 'text-color': ['step', ['get', 'point_count'], '#17201E', 10, '#FFFFFF'] }
    });
    map.addLayer({
      id: 'admin-sos-stats-unclustered',
      type: 'circle',
      source: 'admin-sos-stats-cluster',
      filter: ['!', ['has', 'point_count']],
      paint: {
        'circle-radius': 6.5,
        'circle-color': cfg.errorColor,
        'circle-stroke-width': 2,
        'circle-stroke-color': cfg.surfaceColor
      }
    });
  }
}

map.on('load', function() {
  ensureLayers();
  fitPoints(latestPoints);
  post({ type: 'ready' });
});

window.addEventListener('message', function(e) {
  if (typeof e.data !== 'string') return;
  try {
    var msg = JSON.parse(e.data);
    if (msg.channel !== cfg.channel) return;
    if (msg.type === 'update_points') {
      latestPoints = msg.points || [];
      var data = toGeoJson(latestPoints);
      var hs = map.getSource('admin-sos-stats-heat');
      if (hs) hs.setData(data);
      var cs = map.getSource('admin-sos-stats-cluster');
      if (cs) cs.setData(data);
      fitPoints(latestPoints);
    } else if (msg.type === 'set_theme') {
      cfg.errorColor = msg.errorColor || cfg.errorColor;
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
      return Center(
        child: Text(
          l10n.sosCannotOpenMap,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
        ),
      );
    }
    return HtmlElementView(viewType: _viewId);
  }
}
