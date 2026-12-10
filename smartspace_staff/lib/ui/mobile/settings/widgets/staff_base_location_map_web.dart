// ignore: avoid_web_libraries_in_flutter
import 'dart:async';
import 'dart:convert';
// ignore: avoid_web_libraries_in_flutter, deprecated_member_use
import 'dart:html' as html;
import 'dart:ui_web' as ui_web;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:smartspace_staff/l10n/app_localizations.dart';
import 'package:smartspace_staff/ui/mobile/settings/widgets/staff_base_location_map_types.dart';

Widget buildStaffBaseLocationMap({
  required BuildContext context,
  required double initialLat,
  required double initialLng,
  required ValueListenable<StaffMapMoveRequest?> moveRequest,
  required void Function(double lat, double lng) onLocationChanged,
}) {
  return _WebStaffBaseLocationMap(
    initialLat: initialLat,
    initialLng: initialLng,
    moveRequest: moveRequest,
    onLocationChanged: onLocationChanged,
  );
}

class _WebStaffBaseLocationMap extends StatefulWidget {
  final double initialLat;
  final double initialLng;
  final ValueListenable<StaffMapMoveRequest?> moveRequest;
  final void Function(double lat, double lng) onLocationChanged;

  const _WebStaffBaseLocationMap({
    required this.initialLat,
    required this.initialLng,
    required this.moveRequest,
    required this.onLocationChanged,
  });

  @override
  State<_WebStaffBaseLocationMap> createState() =>
      _WebStaffBaseLocationMapState();
}

class _WebStaffBaseLocationMapState extends State<_WebStaffBaseLocationMap> {
  late final String _viewId;
  html.IFrameElement? _iframe;
  StreamSubscription<html.MessageEvent>? _sub;
  bool _registered = false;
  bool _ready = false;
  int _lastHandledSeq = -1;
  late String _token;

  @override
  void initState() {
    super.initState();
    _token = dotenv.env['MAPBOX_ACCESS_TOKEN'] ?? '';
    _viewId = 'staff-base-loc-picker-${identityHashCode(this)}';
    _sub = html.window.onMessage.listen(_onMessage);
    widget.moveRequest.addListener(_onMoveRequested);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_registered && _token.isNotEmpty) {
      _registered = true;
      _registerView();
    }
  }

  @override
  void dispose() {
    widget.moveRequest.removeListener(_onMoveRequested);
    _sub?.cancel();
    super.dispose();
  }

  void _onMoveRequested() {
    final req = widget.moveRequest.value;
    if (req == null || req.seq == _lastHandledSeq || !mounted) return;
    _lastHandledSeq = req.seq;
    widget.onLocationChanged(req.lat, req.lng);
    _pushCenter(req.lat, req.lng, zoom: req.zoom);
  }

  void _registerView() {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final primary = theme.colorScheme.primary;
    final primaryHex =
        '#${(primary.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

    final config = jsonEncode({
      'channel': _viewId,
      'token': _token,
      'lat': widget.initialLat,
      'lng': widget.initialLng,
      'color': primaryHex,
      'style': isDark
          ? 'mapbox://styles/mapbox/dark-v11'
          : 'mapbox://styles/mapbox/streets-v12',
    });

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
    final raw = event.data;
    if (raw is! String || !mounted) return;
    try {
      final data = jsonDecode(raw);
      if (data is! Map<String, dynamic> || data['channel'] != _viewId) return;
      if (data['type'] == 'ready') {
        _ready = true;
        final req = widget.moveRequest.value;
        if (req != null && req.seq != _lastHandledSeq) {
          _onMoveRequested();
        }
      } else if (data['type'] == 'picked') {
        final lat = (data['lat'] as num?)?.toDouble();
        final lng = (data['lng'] as num?)?.toDouble();
        if (lat != null && lng != null) {
          widget.onLocationChanged(lat, lng);
        }
      }
    } catch (_) {}
  }

  void _pushCenter(double lat, double lng, {double? zoom}) {
    final win = _iframe?.contentWindow;
    if (!_ready || win == null) return;
    win.postMessage(
      jsonEncode({
        'channel': _viewId,
        'type': 'set_pin',
        'lat': lat,
        'lng': lng,
        'zoom': ?zoom,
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
function post(m) { m.channel = cfg.channel; window.parent.postMessage(JSON.stringify(m), '*'); }
mapboxgl.accessToken = cfg.token;
var map = new mapboxgl.Map({
  container: 'map',
  style: cfg.style,
  center: [cfg.lng, cfg.lat],
  zoom: 15
});
map.addControl(new mapboxgl.NavigationControl(), 'top-right');
var marker = new mapboxgl.Marker({ color: cfg.color, draggable: true })
  .setLngLat([cfg.lng, cfg.lat])
  .addTo(map);
function emitMarkerPos() {
  var p = marker.getLngLat();
  post({ type: 'picked', lat: p.lat, lng: p.lng });
}
marker.on('drag', emitMarkerPos);
marker.on('dragend', emitMarkerPos);
map.on('click', function(e) {
  marker.setLngLat(e.lngLat);
  post({ type: 'picked', lat: e.lngLat.lat, lng: e.lngLat.lng });
});
map.on('load', function() { post({ type: 'ready' }); });
window.addEventListener('message', function(ev) {
  if (typeof ev.data !== 'string') return;
  try {
    var msg = JSON.parse(ev.data);
    if (msg.channel !== cfg.channel) return;
    if (msg.type === 'set_pin') {
      marker.setLngLat([msg.lng, msg.lat]);
      map.flyTo({ center: [msg.lng, msg.lat], zoom: msg.zoom || Math.max(map.getZoom(), 15) });
    }
  } catch (e) {}
});
</script>
</body>
</html>
''';

  @override
  Widget build(BuildContext context) {
    if (_token.isEmpty) {
      final theme = Theme.of(context);
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            AppLocalizations.of(context)!.staffLocationWebNoToken,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    return HtmlElementView(viewType: _viewId);
  }
}
