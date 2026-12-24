import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:road_safety_app/config/api_config.dart';

class MapsRouteOption {
  const MapsRouteOption({
    required this.summary,
    required this.points,
    required this.distanceMeters,
    required this.durationText,
  });

  final String summary;
  final List<LatLng> points;
  final int distanceMeters;
  final String durationText;
}

class PlaceSuggestion {
  const PlaceSuggestion({
    required this.description,
    required this.placeId,
    this.latitude,
    this.longitude,
    this.distanceMeters,
  });

  final String description;
  final String placeId;
  final double? latitude;
  final double? longitude;
  final double? distanceMeters;

  String? get formattedDistance {
    final d = distanceMeters;
    if (d == null || !d.isFinite) return null;
    if (d < 1000) return '${d.round()} m';
    if (d < 10000) return '${(d / 1000).toStringAsFixed(1)} km';
    return '${(d / 1000).round()} km';
  }
}

enum LocationFixStatus { ok, serviceDisabled, permissionDenied, timeout }

class LocationFixResult {
  const LocationFixResult({
    required this.position,
    required this.status,
    this.accuracyMeters,
    this.isFallback = false,
  });

  final LatLng position;
  final LocationFixStatus status;
  final double? accuracyMeters;
  final bool isFallback;
}

/// Hybrid Map & Routing Service:
/// - Renders map tiles with OpenStreetMap (`flutter_map`) — no native SDK bloat.
/// - Uses Google Places API (New) + Routes API (New) when
///   `--dart-define=GOOGLE_MAPS_API_KEY=...` is supplied.
/// - Automatically falls back to free OpenStreetMap Nominatim + OSRM whenever
///   no API key is set or Google returns an error / quota limit.
class GoogleMapsService {
  GoogleMapsService._();

  static String? get _googleApiKey {
    final key = ApiConfig.googleMapsApiKey.trim();
    if (key.isEmpty || key == 'YOUR_GOOGLE_MAPS_API_KEY') return null;
    return key;
  }

  static const LatLng defaultAswanCenter = LatLng(24.0889, 32.8998);
  static LatLng? _lastRealFix;
  static LatLng? get lastKnownRealLocation => _lastRealFix;

  // Reused HTTP client + bounded TTL cache to avoid repeated TLS handshakes
  // and duplicate Nominatim / OSRM requests.
  static final HttpClient _httpClient = HttpClient()
    ..connectionTimeout = const Duration(seconds: 7)
    ..idleTimeout = const Duration(seconds: 30)
    ..maxConnectionsPerHost = 4
    ..autoUncompress = true;

  static final Map<String, ({dynamic value, DateTime expiresAt})> _jsonCache =
      <String, ({dynamic value, DateTime expiresAt})>{};
  static const int _maxCacheEntries = 64;

  static Future<bool> isLocationServiceEnabled() =>
      Geolocator.isLocationServiceEnabled();

  static Future<bool> openLocationSettings() =>
      Geolocator.openLocationSettings();

  static Future<bool> openAppSettings() => Geolocator.openAppSettings();

  static Stream<LatLng> watchPositionStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: 4,
      ),
    ).where((p) => p.accuracy <= 120).map((p) {
      final fix = LatLng(p.latitude, p.longitude);
      _lastRealFix = fix;
      return fix;
    });
  }

  /// Obtains the most accurate real GPS fix available with multi-stage
  /// fallback (`high` -> `lastKnown` -> `medium`), never silently discarding
  /// a valid fix with a too-short timeout.
  static Future<LocationFixResult> getCurrentLocationDetailed() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return LocationFixResult(
          position: _lastRealFix ?? defaultAswanCenter,
          status: LocationFixStatus.serviceDisabled,
          isFallback: _lastRealFix == null,
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return LocationFixResult(
          position: _lastRealFix ?? defaultAswanCenter,
          status: LocationFixStatus.permissionDenied,
          isFallback: _lastRealFix == null,
        );
      }

      // Stage 1: Accurate fresh GPS fix (up to 12s for real hardware lock)
      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 12),
          ),
        );
        final fix = LatLng(pos.latitude, pos.longitude);
        _lastRealFix = fix;
        return LocationFixResult(
          position: fix,
          status: LocationFixStatus.ok,
          accuracyMeters: pos.accuracy,
        );
      } catch (_) {}

      // Stage 2: Lower-power network/fused fix (fast indoors)
      try {
        final pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 6),
          ),
        );
        final fix = LatLng(pos.latitude, pos.longitude);
        _lastRealFix = fix;
        return LocationFixResult(
          position: fix,
          status: LocationFixStatus.ok,
          accuracyMeters: pos.accuracy,
        );
      } catch (_) {}

      // Stage 3: Cached last known OS position (much better than hardcoded center)
      try {
        final last = await Geolocator.getLastKnownPosition();
        if (last != null) {
          final fix = LatLng(last.latitude, last.longitude);
          _lastRealFix = fix;
          return LocationFixResult(
            position: fix,
            status: LocationFixStatus.ok,
            accuracyMeters: last.accuracy,
          );
        }
      } catch (_) {}

      return LocationFixResult(
        position: _lastRealFix ?? defaultAswanCenter,
        status: LocationFixStatus.timeout,
        isFallback: _lastRealFix == null,
      );
    } catch (e) {
      debugPrint('Geolocator fallback: $e');
      return LocationFixResult(
        position: _lastRealFix ?? defaultAswanCenter,
        status: LocationFixStatus.timeout,
        isFallback: _lastRealFix == null,
      );
    }
  }

  static Future<LatLng> getCurrentLocation() async {
    final result = await getCurrentLocationDetailed();
    return result.position;
  }

  /// Searches places using Google Places API (New) when a key is configured,
  /// otherwise falls back to OpenStreetMap Nominatim. Results are biased toward
  /// [near] (current GPS location) and sorted strictly nearest-first.
  static Future<List<PlaceSuggestion>> searchPlaces(
    String query, {
    LatLng? near,
  }) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return const [];
    final center = near ?? _lastRealFix ?? defaultAswanCenter;

    final googleKey = _googleApiKey;
    if (googleKey != null) {
      try {
        final uri = Uri.https('places.googleapis.com', '/v1/places:searchText');
        final data = await _postJsonDynamic(
          uri,
          body: {
            'textQuery': trimmed,
            'regionCode': 'EG',
            'maxResultCount': 10,
            'locationBias': {
              'circle': {
                'center': {
                  'latitude': center.latitude,
                  'longitude': center.longitude,
                },
                'radius': 40000.0,
              },
            },
          },
          headers: {
            'X-Goog-Api-Key': googleKey,
            'X-Goog-FieldMask':
                'places.id,places.displayName,places.formattedAddress,places.location',
          },
        );
        if (data is Map<String, dynamic>) {
          final places = data['places'] as List<dynamic>? ?? const [];
          final parsed = places.whereType<Map<String, dynamic>>().map((p) {
            final loc = p['location'] as Map<String, dynamic>?;
            final lat = (loc?['latitude'] as num?)?.toDouble();
            final lon = (loc?['longitude'] as num?)?.toDouble();
            final dist = (lat != null && lon != null)
                ? Geolocator.distanceBetween(
                    center.latitude,
                    center.longitude,
                    lat,
                    lon,
                  )
                : null;
            final displayName =
                (p['displayName'] as Map<String, dynamic>?)?['text']
                        ?.toString()
                        .trim() ??
                    '';
            final addr = (p['formattedAddress'] ?? '').toString().trim();
            final desc = displayName.isNotEmpty &&
                    addr.isNotEmpty &&
                    !addr.toLowerCase().startsWith(displayName.toLowerCase())
                ? '$displayName, $addr'
                : (addr.isNotEmpty ? addr : displayName);
            return PlaceSuggestion(
              description: desc,
              placeId: (p['id'] ?? '$lat,$lon').toString(),
              latitude: lat,
              longitude: lon,
              distanceMeters: dist,
            );
          }).where((s) => s.description.isNotEmpty).toList();
          if (parsed.isNotEmpty) {
            parsed.sort((a, b) {
              final dA = a.distanceMeters ?? double.infinity;
              final dB = b.distanceMeters ?? double.infinity;
              return dA.compareTo(dB);
            });
            return parsed.take(8).toList();
          }
        }
      } catch (e) {
        debugPrint('Google Places (New) fallback to Nominatim: $e');
      }
    }

    try {
      // ~40 km bounding box around the user's current position
      const delta = 0.38;
      final minLon = (center.longitude - delta).toStringAsFixed(4);
      final maxLon = (center.longitude + delta).toStringAsFixed(4);
      final minLat = (center.latitude - delta).toStringAsFixed(4);
      final maxLat = (center.latitude + delta).toStringAsFixed(4);

      Future<List<PlaceSuggestion>> queryNominatim({
        required bool bounded,
      }) async {
        final uri = Uri.https(
          'nominatim.openstreetmap.org',
          '/search',
          {
            'q': trimmed,
            'format': 'json',
            'limit': '12',
            'countrycodes': 'eg',
            'addressdetails': '1',
            'viewbox': '$minLon,$maxLat,$maxLon,$minLat',
            'bounded': bounded ? '1' : '0',
          },
        );
        final data = await _getJsonDynamic(uri);
        if (data is! List) return const [];
        return data.whereType<Map<String, dynamic>>().map((p) {
          final lat = double.tryParse((p['lat'] ?? '').toString());
          final lon = double.tryParse((p['lon'] ?? '').toString());
          final dist = (lat != null && lon != null)
              ? Geolocator.distanceBetween(
                  center.latitude,
                  center.longitude,
                  lat,
                  lon,
                )
              : null;
          return PlaceSuggestion(
            description: (p['display_name'] ?? '').toString(),
            placeId: '${p['lat']},${p['lon']}',
            latitude: lat,
            longitude: lon,
            distanceMeters: dist,
          );
        }).toList();
      }

      // First try strictly nearby results (~40 km), then widen & sort nearest-first
      final results = await queryNominatim(bounded: true);
      if (results.length < 5) {
        final wider = await queryNominatim(bounded: false);
        final seen = <String>{for (final r in results) r.placeId};
        for (final item in wider) {
          if (seen.add(item.placeId)) results.add(item);
        }
      }

      results.sort((a, b) {
        final dA = a.distanceMeters ?? double.infinity;
        final dB = b.distanceMeters ?? double.infinity;
        return dA.compareTo(dB);
      });
      return results.take(8).toList();
    } catch (e) {
      debugPrint('Nominatim search error: $e');
      return const [];
    }
  }

  /// Geocodes an address using OpenStreetMap Nominatim, biased nearest to [near].
  static Future<LatLng?> geocodeAddress(
    String address, {
    LatLng? near,
  }) async {
    if (address.trim().isEmpty) return null;
    final results = await searchPlaces(address.trim(), near: near);
    final withCoords = results
        .where((r) => r.latitude != null && r.longitude != null)
        .firstOrNull;
    if (withCoords == null) return null;
    return LatLng(withCoords.latitude!, withCoords.longitude!);
  }

  /// Reverse-geocodes GPS coordinates into a short readable address (Nominatim).
  static Future<String?> reverseGeocode(double lat, double lng) async {
    try {
      final uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/reverse',
        {
          'lat': lat.toStringAsFixed(6),
          'lon': lng.toStringAsFixed(6),
          'format': 'json',
          'zoom': '17',
          'addressdetails': '1',
        },
      );
      final data = await _getJsonDynamic(uri);
      if (data is! Map<String, dynamic>) return null;
      final addr = data['address'];
      if (addr is Map<String, dynamic>) {
        final parts = <String>[
          if ((addr['road'] ?? '').toString().trim().isNotEmpty)
            addr['road'].toString().trim(),
          if ((addr['suburb'] ??
                  addr['neighbourhood'] ??
                  addr['quarter'] ??
                  '')
              .toString()
              .trim()
              .isNotEmpty)
            (addr['suburb'] ?? addr['neighbourhood'] ?? addr['quarter'])
                .toString()
                .trim(),
          if ((addr['city'] ?? addr['town'] ?? addr['state'] ?? '')
              .toString()
              .trim()
              .isNotEmpty)
            (addr['city'] ?? addr['town'] ?? addr['state']).toString().trim(),
        ];
        if (parts.isNotEmpty) return parts.take(3).join(', ');
      }
      final display = (data['display_name'] ?? '').toString().trim();
      if (display.isNotEmpty) {
        return display.split(',').take(3).map((e) => e.trim()).join(', ');
      }
      return null;
    } catch (e) {
      debugPrint('Nominatim reverseGeocode error: $e');
      return null;
    }
  }

  /// Fetches real shortest routes + alternatives using Google Routes API (New)
  /// when a key is configured, falling back to OSRM open-source router.
  static Future<List<MapsRouteOption>> fetchDirections({
    required LatLng origin,
    required String destinationQuery,
    LatLng? destinationLatLng,
    String profile = 'driving', // 'driving' | 'foot' | 'bike'
  }) async {
    final target = destinationLatLng ??
        await geocodeAddress(destinationQuery, near: origin) ??
        LatLng(origin.latitude + 0.012, origin.longitude + 0.011);

    final googleKey = _googleApiKey;
    if (googleKey != null) {
      try {
        final travelMode = switch (profile) {
          'foot' => 'WALK',
          'bike' => 'BICYCLE',
          _ => 'DRIVE',
        };
        final uri =
            Uri.https('routes.googleapis.com', '/directions/v2:computeRoutes');
        final data = await _postJsonDynamic(
          uri,
          body: {
            'origin': {
              'location': {
                'latLng': {
                  'latitude': origin.latitude,
                  'longitude': origin.longitude,
                },
              },
            },
            'destination': {
              'location': {
                'latLng': {
                  'latitude': target.latitude,
                  'longitude': target.longitude,
                },
              },
            },
            'travelMode': travelMode,
            'computeAlternativeRoutes': true,
            'units': 'METRIC',
          },
          headers: {
            'X-Goog-Api-Key': googleKey,
            'X-Goog-FieldMask':
                'routes.distanceMeters,routes.duration,routes.polyline.encodedPolyline,routes.description',
          },
        );
        if (data is Map<String, dynamic>) {
          final routes = data['routes'] as List<dynamic>? ?? const [];
          if (routes.isNotEmpty) {
            final parsed = routes.asMap().entries.map((entry) {
              final idx = entry.key;
              final r = entry.value as Map<String, dynamic>;
              final distMeters = (r['distanceMeters'] as num?)?.round() ?? 1500;
              final durRaw = (r['duration'] ?? '300s').toString();
              final durSeconds =
                  int.tryParse(durRaw.replaceAll(RegExp(r'[^0-9]'), '')) ?? 300;
              final durMins = (durSeconds / 60).ceil().clamp(1, 300);
              final poly =
                  (r['polyline'] as Map<String, dynamic>?)?['encodedPolyline']
                          ?.toString() ??
                      '';
              final points = decodePolyline(poly);
              final desc = (r['description'] ?? '').toString().trim();
              return MapsRouteOption(
                summary: desc.isNotEmpty
                    ? desc
                    : (idx == 0 ? 'Shortest Route' : 'Alternative Route $idx'),
                points: points.isNotEmpty ? points : [origin, target],
                distanceMeters: distMeters,
                durationText: '$durMins mins',
              );
            }).toList();
            parsed.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
            return parsed;
          }
        }
      } catch (e) {
        debugPrint('Google Routes API fallback to OSRM: $e');
      }
    }

    try {
      final path =
          '/route/v1/$profile/${origin.longitude},${origin.latitude};${target.longitude},${target.latitude}';
      final uri = Uri.https(
        'router.project-osrm.org',
        path,
        {
          'alternatives': '3',
          'overview': 'full',
          'geometries': 'polyline',
          'steps': 'false',
        },
      );
      final data = await _getJsonDynamic(uri);
      if (data is Map<String, dynamic>) {
        final routes = data['routes'] as List<dynamic>? ?? const [];
        if (routes.isNotEmpty) {
          final parsed = routes.asMap().entries.map((entry) {
            final idx = entry.key;
            final r = entry.value as Map<String, dynamic>;
            final distMeters = (r['distance'] as num?)?.round() ?? 1500;
            final durSeconds = (r['duration'] as num?)?.round() ?? 300;
            final durMins = (durSeconds / 60).ceil().clamp(1, 300);
            final poly = (r['geometry'] ?? '').toString();
            final points = decodePolyline(poly);
            return MapsRouteOption(
              summary:
                  idx == 0 ? 'Shortest Route' : 'Alternative Route $idx',
              points: points.isNotEmpty ? points : [origin, target],
              distanceMeters: distMeters,
              durationText: '$durMins mins',
            );
          }).toList();
          // Always ensure shortest physical route comes first
          parsed.sort((a, b) => a.distanceMeters.compareTo(b.distanceMeters));
          return parsed;
        }
      }
    } catch (e) {
      debugPrint('OSRM route fallback: $e');
    }

    final dist = Geolocator.distanceBetween(
      origin.latitude,
      origin.longitude,
      target.latitude,
      target.longitude,
    ).round();
    return [
      MapsRouteOption(
        summary: 'Direct Route',
        points: [origin, target],
        distanceMeters: dist,
        durationText: '${(dist / 500).ceil().clamp(2, 45)} mins',
      ),
    ];
  }

  static List<LatLng> decodePolyline(String encoded) {
    final List<LatLng> poly = [];
    int index = 0;
    final len = encoded.length;
    int lat = 0;
    int lng = 0;

    while (index < len) {
      int b;
      int shift = 0;
      int result = 0;
      do {
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20 && index < len);
      final dlat = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lat += dlat;

      shift = 0;
      result = 0;
      do {
        if (index >= len) break;
        b = encoded.codeUnitAt(index++) - 63;
        result |= (b & 0x1f) << shift;
        shift += 5;
      } while (b >= 0x20 && index < len);
      final dlng = (result & 1) != 0 ? ~(result >> 1) : (result >> 1);
      lng += dlng;

      poly.add(LatLng(lat / 1E5, lng / 1E5));
    }
    return poly;
  }

  static Future<dynamic> _postJsonDynamic(
    Uri uri, {
    required Map<String, dynamic> body,
    required Map<String, String> headers,
    Duration ttl = const Duration(seconds: 90),
  }) async {
    final payload = jsonEncode(body);
    final key = 'POST:$uri:$payload';
    final now = DateTime.now();
    final hit = _jsonCache[key];
    if (hit != null && now.isBefore(hit.expiresAt)) {
      return hit.value;
    }

    final req =
        await _httpClient.postUrl(uri).timeout(const Duration(seconds: 8));
    req.headers.set('User-Agent', 'RoadSafetyApp/2.4');
    req.headers.set(
      HttpHeaders.contentTypeHeader,
      'application/json; charset=utf-8',
    );
    headers.forEach(req.headers.set);
    req.add(utf8.encode(payload));

    final res = await req.close().timeout(const Duration(seconds: 8));
    final raw = await res.transform(utf8.decoder).join();
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw HttpException('HTTP ${res.statusCode}: $raw', uri: uri);
    }
    final decoded = jsonDecode(raw);
    if (_jsonCache.length >= _maxCacheEntries) {
      _jsonCache.remove(_jsonCache.keys.first);
    }
    _jsonCache[key] = (value: decoded, expiresAt: now.add(ttl));
    return decoded;
  }

  static Future<dynamic> _getJsonDynamic(
    Uri uri, {
    Duration ttl = const Duration(seconds: 90),
  }) async {
    final key = uri.toString();
    final now = DateTime.now();
    final hit = _jsonCache[key];
    if (hit != null && now.isBefore(hit.expiresAt)) {
      return hit.value;
    }

    final req = await _httpClient.getUrl(uri).timeout(const Duration(seconds: 8));
    req.headers.set('User-Agent', 'RoadSafetyApp/2.4');
    final res = await req.close().timeout(const Duration(seconds: 8));
    final body = await res.transform(utf8.decoder).join();
    final decoded = jsonDecode(body);

    if (res.statusCode >= 200 && res.statusCode < 300) {
      if (_jsonCache.length >= _maxCacheEntries) {
        _jsonCache.remove(_jsonCache.keys.first);
      }
      _jsonCache[key] = (value: decoded, expiresAt: now.add(ttl));
    }
    return decoded;
  }
}

