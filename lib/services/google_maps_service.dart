import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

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
  });

  final String description;
  final String placeId;
  final double? latitude;
  final double? longitude;
}

/// Open-Source Map & Routing Service (OpenStreetMap Nominatim + OSRM + GPS).
/// Works out of the box with zero paid API keys.
class GoogleMapsService {
  GoogleMapsService._();

  static const LatLng defaultAswanCenter = LatLng(24.0889, 32.8998);

  static Future<bool> isLocationServiceEnabled() =>
      Geolocator.isLocationServiceEnabled();

  static Future<bool> openLocationSettings() =>
      Geolocator.openLocationSettings();

  static Stream<LatLng> watchPositionStream() {
    return Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 5,
      ),
    ).map((p) => LatLng(p.latitude, p.longitude));
  }

  static Future<LatLng> getCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return defaultAswanCenter;

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        return defaultAswanCenter;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 5),
        ),
      );
      return LatLng(pos.latitude, pos.longitude);
    } catch (e) {
      debugPrint('Geolocator fallback to Aswan: $e');
      return defaultAswanCenter;
    }
  }

  /// Searches places using OpenStreetMap Nominatim.
  static Future<List<PlaceSuggestion>> searchPlaces(String query) async {
    final trimmed = query.trim();
    if (trimmed.length < 2) return const [];
    try {
      final uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/search',
        {
          'q': trimmed,
          'format': 'json',
          'limit': '5',
          'countrycodes': 'eg',
        },
      );
      final data = await _getJsonDynamic(uri);
      if (data is! List) return const [];
      return data.whereType<Map<String, dynamic>>().map((p) {
        final lat = double.tryParse((p['lat'] ?? '').toString());
        final lon = double.tryParse((p['lon'] ?? '').toString());
        return PlaceSuggestion(
          description: (p['display_name'] ?? '').toString(),
          placeId: '${p['lat']},${p['lon']}',
          latitude: lat,
          longitude: lon,
        );
      }).toList();
    } catch (e) {
      debugPrint('Nominatim search error: $e');
      return const [];
    }
  }

  /// Geocodes an address using OpenStreetMap Nominatim.
  static Future<LatLng?> geocodeAddress(String address) async {
    if (address.trim().isEmpty) return null;
    try {
      final uri = Uri.https(
        'nominatim.openstreetmap.org',
        '/search',
        {
          'q': address.trim(),
          'format': 'json',
          'limit': '1',
        },
      );
      final data = await _getJsonDynamic(uri);
      if (data is! List || data.isEmpty) return null;
      final first = data.first as Map<String, dynamic>;
      final lat = double.tryParse((first['lat'] ?? '').toString());
      final lon = double.tryParse((first['lon'] ?? '').toString());
      if (lat == null || lon == null) return null;
      return LatLng(lat, lon);
    } catch (e) {
      debugPrint('Nominatim geocode error: $e');
      return null;
    }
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
          if ((addr['suburb'] ?? addr['neighbourhood'] ?? addr['quarter'] ?? '')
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

  /// Fetches real driving routes + alternatives from OSRM open-source router.
  static Future<List<MapsRouteOption>> fetchDirections({
    required LatLng origin,
    required String destinationQuery,
    LatLng? destinationLatLng,
  }) async {
    final target = destinationLatLng ??
        await geocodeAddress(destinationQuery) ??
        LatLng(origin.latitude + 0.012, origin.longitude + 0.011);

    try {
      final path =
          '/route/v1/driving/${origin.longitude},${origin.latitude};${target.longitude},${target.latitude}';
      final uri = Uri.https(
        'router.project-osrm.org',
        path,
        {
          'alternatives': 'true',
          'overview': 'full',
          'geometries': 'polyline',
        },
      );
      final data = await _getJsonDynamic(uri);
      if (data is Map<String, dynamic>) {
        final routes = data['routes'] as List<dynamic>? ?? const [];
        if (routes.isNotEmpty) {
          return routes.asMap().entries.map((entry) {
            final idx = entry.key;
            final r = entry.value as Map<String, dynamic>;
            final distMeters = (r['distance'] as num?)?.round() ?? 1500;
            final durSeconds = (r['duration'] as num?)?.round() ?? 300;
            final durMins = (durSeconds / 60).ceil().clamp(1, 300);
            final poly = (r['geometry'] ?? '').toString();
            final points = decodePolyline(poly);
            return MapsRouteOption(
              summary: idx == 0 ? 'OSRM Primary Route' : 'OSRM Alternative $idx',
              points: points.isNotEmpty ? points : [origin, target],
              distanceMeters: distMeters,
              durationText: '$durMins mins',
            );
          }).toList();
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

  static Future<dynamic> _getJsonDynamic(Uri uri) async {
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 7);
    try {
      final req = await client.getUrl(uri);
      req.headers.set('User-Agent', 'RoadSafetyApp/2.4');
      final res = await req.close();
      final body = await res.transform(utf8.decoder).join();
      return jsonDecode(body);
    } finally {
      client.close(force: true);
    }
  }
}
