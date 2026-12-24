import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart' as osm;
import 'package:road_safety_app/config/api_config.dart';
import 'package:road_safety_app/models/hazard_model.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/widgets/hazard_pin_widget.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Controller for commanding [GoogleJsMapView] from Flutter screens.
class GoogleJsMapController {
  _GoogleJsMapViewState? _state;
  final MapController fallbackMapController = MapController();

  void _attach(_GoogleJsMapViewState state) => _state = state;
  void _detach(_GoogleJsMapViewState state) {
    if (_state == state) _state = null;
  }

  void move(osm.LatLng center, {double? zoom}) {
    final s = _state;
    if (s != null && s._usingGoogleMap) {
      s._moveCamera(center, zoom: zoom);
    } else {
      try {
        fallbackMapController.move(
          center,
          zoom ?? fallbackMapController.camera.zoom,
        );
      } catch (_) {}
    }
  }

  void fitBounds(List<osm.LatLng> points, {double padding = 56}) {
    if (points.length < 2) return;
    final s = _state;
    if (s != null && s._usingGoogleMap) {
      s._fitBounds(points, padding: padding);
    } else {
      try {
        final bounds = LatLngBounds.fromPoints(points);
        fallbackMapController.fitCamera(
          CameraFit.bounds(
            bounds: bounds,
            padding: EdgeInsets.all(padding),
          ),
        );
      } catch (_) {}
    }
  }

  void setMapType(String mapType) {
    _state?._setMapType(mapType);
  }

  void dispose() {
    _state = null;
    fallbackMapController.dispose();
  }
}

/// Interactive Google Map powered by the Google Maps JavaScript API inside
/// `webview_flutter` (supports Roadmap / Satellite / Terrain, dark styling,
/// custom SVG hazard pins, route polyline, and blue GPS dot above hazard pins).
///
/// Automatically falls back to OpenStreetMap (`flutter_map`) in headless tests
/// or if Google Maps JS reports an authentication/load failure.
class GoogleJsMapView extends StatefulWidget {
  const GoogleJsMapView({
    super.key,
    required this.controller,
    required this.userLocation,
    required this.hazards,
    this.initialZoom = 14.5,
    this.routePoints = const [],
    this.isDark = false,
    this.mapType = 'roadmap',
    this.onHazardTap,
    this.onUserPan,
  });

  final GoogleJsMapController controller;
  final osm.LatLng userLocation;
  final List<HazardModel> hazards;
  final double initialZoom;
  final List<osm.LatLng> routePoints;
  final bool isDark;
  final String mapType; // 'roadmap' | 'satellite' | 'terrain'
  final ValueChanged<HazardModel>? onHazardTap;
  final VoidCallback? onUserPan;

  @override
  State<GoogleJsMapView> createState() => _GoogleJsMapViewState();
}

class _GoogleJsMapViewState extends State<GoogleJsMapView> {
  WebViewController? _webController;
  bool _mapReady = false;
  bool _fallbackToOsm = false;
  String? _pendingJs;

  bool get _usingGoogleMap => !_fallbackToOsm && _webController != null;

  @override
  void initState() {
    super.initState();
    widget.controller._attach(this);
    _initWebView();
  }

  @override
  void didUpdateWidget(covariant GoogleJsMapView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller._detach(this);
      widget.controller._attach(this);
    }
    if (_usingGoogleMap) {
      _pushStateToJs();
    }
  }

  @override
  void dispose() {
    widget.controller._detach(this);
    super.dispose();
  }

  void _initWebView() {
    final key = ApiConfig.googleMapsApiKey.trim();
    if (key.isEmpty ||
        key == 'YOUR_GOOGLE_MAPS_API_KEY' ||
        WebViewPlatform.instance == null) {
      _fallbackToOsm = true;
      return;
    }

    try {
      final wc = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(
          widget.isDark ? AppColors.scaffoldDark : AppColors.communitySurface,
        )
        ..addJavaScriptChannel(
          'RoadSafetyBridge',
          onMessageReceived: (JavaScriptMessage msg) {
            _handleJsMessage(msg.message);
          },
        )
        ..setNavigationDelegate(
          NavigationDelegate(
            onWebResourceError: (WebResourceError error) {
              if (error.isForMainFrame == true && mounted && !_fallbackToOsm) {
                debugPrint('GoogleJsMapView fallback: ${error.description}');
                setState(() => _fallbackToOsm = true);
              }
            },
          ),
        )
        ..loadHtmlString(
          _buildHtml(
            apiKey: key,
            center: widget.userLocation,
            zoom: widget.initialZoom,
            isDark: widget.isDark,
            mapType: widget.mapType,
          ),
          baseUrl: 'https://localhost/',
        );
      _webController = wc;
    } catch (e) {
      debugPrint('GoogleJsMapView init fallback: $e');
      _fallbackToOsm = true;
    }
  }

  void _handleJsMessage(String raw) {
    if (!mounted) return;
    try {
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final type = data['type']?.toString();
      switch (type) {
        case 'ready':
          _mapReady = true;
          _pushStateToJs();
          if (_pendingJs != null) {
            final pending = _pendingJs!;
            _pendingJs = null;
            _runJs(pending);
          }
          break;
        case 'hazardTap':
          final id = data['id']?.toString();
          if (id != null && widget.onHazardTap != null) {
            final hazard =
                widget.hazards.where((h) => h.id == id).firstOrNull;
            if (hazard != null) widget.onHazardTap!(hazard);
          }
          break;
        case 'userPan':
          widget.onUserPan?.call();
          break;
        case 'authFailure':
          debugPrint('Google Maps JS auth failure — falling back to OSM');
          setState(() => _fallbackToOsm = true);
          break;
      }
    } catch (e) {
      debugPrint('GoogleJsMapView message error: $e');
    }
  }

  void _runJs(String script) {
    final wc = _webController;
    if (wc == null || _fallbackToOsm) return;
    if (!_mapReady) {
      _pendingJs = script;
      return;
    }
    wc.runJavaScript(script).catchError((Object e) {
      debugPrint('GoogleJsMapView JS error: $e');
    });
  }

  void _pushStateToJs() {
    if (!_mapReady || _webController == null || _fallbackToOsm) return;
    final payload = {
      'user': {
        'lat': widget.userLocation.latitude,
        'lng': widget.userLocation.longitude,
      },
      'hazards': widget.hazards
          .map((h) => {
                'id': h.id,
                'lat': h.latitude,
                'lng': h.longitude,
                'high': h.isHighSeverity,
                'type': h.type,
              })
          .toList(),
      'route': widget.routePoints
          .map((p) => {'lat': p.latitude, 'lng': p.longitude})
          .toList(),
      'isDark': widget.isDark,
      'mapType': widget.mapType,
    };
    final encoded = jsonEncode(payload);
    _runJs('window.rsUpdateState && window.rsUpdateState($encoded);');
  }

  void _moveCamera(osm.LatLng center, {double? zoom}) {
    final z = zoom != null ? zoom.toStringAsFixed(2) : 'null';
    _runJs(
      'window.rsMove && window.rsMove(${center.latitude}, ${center.longitude}, $z);',
    );
  }

  void _fitBounds(List<osm.LatLng> points, {double padding = 56}) {
    final encoded = jsonEncode(
      points.map((p) => {'lat': p.latitude, 'lng': p.longitude}).toList(),
    );
    _runJs('window.rsFitBounds && window.rsFitBounds($encoded, $padding);');
  }

  void _setMapType(String mapType) {
    _runJs('window.rsSetMapType && window.rsSetMapType(${jsonEncode(mapType)});');
  }

  @override
  Widget build(BuildContext context) {
    if (_fallbackToOsm || _webController == null) {
      return _buildOsmFallback(context);
    }
    return WebViewWidget(
      controller: _webController!,
      gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
        Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer()),
      },
    );
  }

  Widget _buildOsmFallback(BuildContext context) {
    return FlutterMap(
      mapController: widget.controller.fallbackMapController,
      options: MapOptions(
        initialCenter: widget.userLocation,
        initialZoom: widget.initialZoom,
        onPositionChanged: (_, hasGesture) {
          if (hasGesture) widget.onUserPan?.call();
        },
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.roadsafety.app',
        ),
        if (widget.routePoints.length >= 2)
          PolylineLayer(
            polylines: [
              Polyline(
                points: widget.routePoints,
                color: AppColors.primary,
                strokeWidth: 5.5,
              ),
            ],
          ),
        MarkerLayer(
          markers: [
            if (widget.routePoints.length >= 2)
              Marker(
                point: widget.routePoints.last,
                width: 34,
                height: 34,
                child: const Icon(
                  Icons.location_on,
                  size: 32,
                  color: AppColors.accentRed,
                ),
              ),
            ...widget.hazards.map((hazard) {
              return Marker(
                point: osm.LatLng(hazard.latitude, hazard.longitude),
                width: 36,
                height: 36,
                child: HazardPinWidget(
                  isHighSeverity: hazard.isHighSeverity,
                  onTap: () => widget.onHazardTap?.call(hazard),
                ),
              );
            }),
            // Keep the user's blue GPS dot painted above all hazard pins.
            Marker(
              point: widget.userLocation,
              width: 28,
              height: 28,
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.blueAccent,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 3),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x44000000),
                      blurRadius: 6,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  String _buildHtml({
    required String apiKey,
    required osm.LatLng center,
    required double zoom,
    required bool isDark,
    required String mapType,
  }) {
    final safeKey = Uri.encodeQueryComponent(apiKey);
    return '''
<!DOCTYPE html>
<html>
<head>
<meta charset="utf-8" />
<meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no" />
<style>
  html, body, #map {
    height: 100%;
    width: 100%;
    margin: 0;
    padding: 0;
    overflow: hidden;
    background: ${isDark ? '#0E1117' : '#F5F6F8'};
  }
  .gm-style-cc, a[href^="https://maps.google.com/maps"] { display: none !important; }
</style>
</head>
<body>
<div id="map"></div>
<script>
  var map = null;
  var userMarker = null;
  var destMarker = null;
  var routeLine = null;
  var routeOutline = null;
  var hazardMarkers = [];
  var currentDark = ${isDark ? 'true' : 'false'};
  var currentMapType = ${jsonEncode(mapType)};

  var darkStyles = [
    { elementType: 'geometry', stylers: [{ color: '#1a202c' }] },
    { elementType: 'labels.text.stroke', stylers: [{ color: '#1a202c' }] },
    { elementType: 'labels.text.fill', stylers: [{ color: '#9aa5b1' }] },
    { featureType: 'road', elementType: 'geometry', stylers: [{ color: '#2d3748' }] },
    { featureType: 'road.highway', elementType: 'geometry', stylers: [{ color: '#3b4a63' }] },
    { featureType: 'water', elementType: 'geometry', stylers: [{ color: '#0f172a' }] },
    { featureType: 'poi.park', elementType: 'geometry', stylers: [{ color: '#1f332c' }] }
  ];

  function postMsg(obj) {
    try {
      if (window.RoadSafetyBridge) {
        window.RoadSafetyBridge.postMessage(JSON.stringify(obj));
      }
    } catch (e) {}
  }

  window.gm_authFailure = function() {
    postMsg({ type: 'authFailure' });
  };

  function makeHazardIcon(isHigh) {
    var bg = isHigh ? '#FF383C' : '#FBC002';
    var fg = isHigh ? '#FFFFFF' : '#171C25';
    var svg = '<svg xmlns="http://www.w3.org/2000/svg" width="38" height="38" viewBox="0 0 38 38">' +
      '<circle cx="19" cy="19" r="16" fill="' + bg + '" stroke="#171C25" stroke-width="2.2"/>' +
      '<path d="M19 10 L29 27 L9 27 Z" fill="none" stroke="' + fg + '" stroke-width="2.2" stroke-linejoin="round"/>' +
      '<line x1="19" y1="16" x2="19" y2="21.5" stroke="' + fg + '" stroke-width="2.2" stroke-linecap="round"/>' +
      '<circle cx="19" cy="24.5" r="1.2" fill="' + fg + '"/>' +
      '</svg>';
    return {
      url: 'data:image/svg+xml;charset=UTF-8,' + encodeURIComponent(svg),
      scaledSize: new google.maps.Size(36, 36),
      anchor: new google.maps.Point(18, 18)
    };
  }

  function makeUserDotIcon() {
    var svg = '<svg xmlns="http://www.w3.org/2000/svg" width="30" height="30" viewBox="0 0 30 30">' +
      '<circle cx="15" cy="15" r="13" fill="rgba(68,138,255,0.22)"/>' +
      '<circle cx="15" cy="15" r="9" fill="#448AFF" stroke="#FFFFFF" stroke-width="3"/>' +
      '</svg>';
    return {
      url: 'data:image/svg+xml;charset=UTF-8,' + encodeURIComponent(svg),
      scaledSize: new google.maps.Size(30, 30),
      anchor: new google.maps.Point(15, 15)
    };
  }

  function initMap() {
    map = new google.maps.Map(document.getElementById('map'), {
      center: { lat: ${center.latitude}, lng: ${center.longitude} },
      zoom: $zoom,
      mapTypeId: currentMapType,
      disableDefaultUI: true,
      gestureHandling: 'greedy',
      clickableIcons: false,
      styles: currentDark ? darkStyles : null
    });

    map.addListener('dragstart', function() {
      postMsg({ type: 'userPan' });
    });

    userMarker = new google.maps.Marker({
      position: { lat: ${center.latitude}, lng: ${center.longitude} },
      map: map,
      icon: makeUserDotIcon(),
      zIndex: 999999,
      optimized: false
    });

    postMsg({ type: 'ready' });
  }

  window.rsUpdateState = function(state) {
    if (!map || !state) return;

    if (typeof state.isDark === 'boolean' && state.isDark !== currentDark) {
      currentDark = state.isDark;
      map.setOptions({ styles: currentDark ? darkStyles : null });
    }
    if (state.mapType && state.mapType !== currentMapType) {
      currentMapType = state.mapType;
      map.setMapTypeId(currentMapType);
    }

    // Update user blue dot (always above hazard pins)
    if (state.user && userMarker) {
      userMarker.setPosition({ lat: state.user.lat, lng: state.user.lng });
      userMarker.setZIndex(999999);
    }

    // Update hazard pins
    for (var i = 0; i < hazardMarkers.length; i++) {
      hazardMarkers[i].setMap(null);
    }
    hazardMarkers = [];
    var hazards = state.hazards || [];
    for (var j = 0; j < hazards.length; j++) {
      (function(h) {
        var m = new google.maps.Marker({
          position: { lat: h.lat, lng: h.lng },
          map: map,
          icon: makeHazardIcon(!!h.high),
          title: h.type || 'Hazard',
          zIndex: h.high ? 500 : 300
        });
        m.addListener('click', function() {
          postMsg({ type: 'hazardTap', id: h.id });
        });
        hazardMarkers.push(m);
      })(hazards[j]);
    }

    // Update route polyline + destination pin
    if (routeLine) { routeLine.setMap(null); routeLine = null; }
    if (routeOutline) { routeOutline.setMap(null); routeOutline = null; }
    if (destMarker) { destMarker.setMap(null); destMarker = null; }

    var route = state.route || [];
    if (route.length >= 2) {
      routeOutline = new google.maps.Polyline({
        path: route,
        geodesic: true,
        strokeColor: '#171C25',
        strokeOpacity: 0.45,
        strokeWeight: 8,
        zIndex: 100,
        map: map
      });
      routeLine = new google.maps.Polyline({
        path: route,
        geodesic: true,
        strokeColor: '#FBC002',
        strokeOpacity: 1.0,
        strokeWeight: 5.5,
        zIndex: 110,
        map: map
      });
      var last = route[route.length - 1];
      destMarker = new google.maps.Marker({
        position: { lat: last.lat, lng: last.lng },
        map: map,
        zIndex: 800
      });
    }
  };

  window.rsMove = function(lat, lng, zoom) {
    if (!map) return;
    map.panTo({ lat: lat, lng: lng });
    if (zoom !== null && zoom !== undefined) {
      map.setZoom(zoom);
    }
  };

  window.rsFitBounds = function(points, padding) {
    if (!map || !points || points.length < 2) return;
    var bounds = new google.maps.LatLngBounds();
    for (var i = 0; i < points.length; i++) {
      bounds.extend({ lat: points[i].lat, lng: points[i].lng });
    }
    map.fitBounds(bounds, padding || 56);
  };

  window.rsSetMapType = function(type) {
    if (!map || !type) return;
    currentMapType = type;
    map.setMapTypeId(type);
  };
</script>
<script src="https://maps.googleapis.com/maps/api/js?key=$safeKey&callback=initMap" async defer
  onerror="postMsg({ type: 'authFailure' })"></script>
</body>
</html>
''';
  }
}

