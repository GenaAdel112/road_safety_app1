import 'dart:math' as math;

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:road_safety_app/models/hazard_model.dart';
import 'package:road_safety_app/services/google_maps_service.dart';

class GraphEdge {
  const GraphEdge({
    required this.toIndex,
    required this.weight,
    required this.hazardsNearEdge,
  });

  final int toIndex;
  final double weight;
  final List<HazardModel> hazardsNearEdge;
}

class ScoredRouteResult {
  const ScoredRouteResult({
    required this.route,
    required this.hazardsOnRoute,
    required this.safetyScorePercent,
    required this.graphCost,
    this.originLabel = 'Current Location',
    this.destinationLabel = 'Destination',
    this.followLiveGpsStart = true,
  });

  final MapsRouteOption route;
  final List<HazardModel> hazardsOnRoute;
  final int safetyScorePercent;
  final double graphCost;
  final String originLabel;
  final String destinationLabel;
  final bool followLiveGpsStart;

  ScoredRouteResult copyWithMetadata({
    String? originLabel,
    String? destinationLabel,
    bool? followLiveGpsStart,
  }) {
    return ScoredRouteResult(
      route: route,
      hazardsOnRoute: hazardsOnRoute,
      safetyScorePercent: safetyScorePercent,
      graphCost: graphCost,
      originLabel: originLabel ?? this.originLabel,
      destinationLabel: destinationLabel ?? this.destinationLabel,
      followLiveGpsStart: followLiveGpsStart ?? this.followLiveGpsStart,
    );
  }
}

/// Spatial Road-Hazard Graph using Google Maps route coordinates & MongoDB hazards.
///
/// Builds a weighted directed graph over candidate route segments, penalizes edges
/// passing near active potholes/speed bumps, and runs Dijkstra to select the safest path.
class RouteHazardGraph {
  RouteHazardGraph._();

  static const double _hazardInfluenceRadiusMeters = 120.0;

  /// Evaluates all candidate routes and selects the **accurate shortest path**,
  /// only picking an alternative when it is close in length (<= 1.25x shortest)
  /// and genuinely safer (avoids far, inaccurate detours).
  static List<ScoredRouteResult> rankRoutesByHazardGraph({
    required List<MapsRouteOption> candidates,
    required List<HazardModel> hazards,
  }) {
    if (candidates.isEmpty) return const [];

    final minDistanceMeters = candidates
        .map((r) => r.distanceMeters)
        .reduce((a, b) => a < b ? a : b);

    final results = candidates.map((route) {
      final points = route.points;
      if (points.length < 2) {
        return ScoredRouteResult(
          route: route,
          hazardsOnRoute: const [],
          safetyScorePercent: 100,
          graphCost: route.distanceMeters.toDouble(),
        );
      }

      // Build graph adjacency list using true point-to-segment distance
      final n = points.length;
      final adj = List<List<GraphEdge>>.generate(n, (_) => []);
      final matchedHazards = <String, HazardModel>{};

      for (int i = 0; i < n - 1; i++) {
        final a = points[i];
        final b = points[i + 1];
        final segMeters = _haversineMeters(a, b);
        final near = <HazardModel>[];
        double penalty = 0;

        for (final h in hazards) {
          final hPos = LatLng(h.latitude, h.longitude);
          final d = _distanceToSegmentMeters(hPos, a, b);
          if (d <= _hazardInfluenceRadiusMeters) {
            near.add(h);
            matchedHazards[h.id] = h;
            final severityFactor = h.isHighSeverity ? 90.0 : 45.0;
            penalty +=
                severityFactor * (1.0 - (d / (_hazardInfluenceRadiusMeters + 1)));
          }
        }

        adj[i].add(
          GraphEdge(
            toIndex: i + 1,
            weight: segMeters + penalty,
            hazardsNearEdge: near,
          ),
        );
      }

      final cost = _dijkstraShortestCost(adj, 0, n - 1);
      final hazardCount = matchedHazards.length;
      final highCount =
          matchedHazards.values.where((h) => h.isHighSeverity).length;
      final safetyScore =
          (100 - (hazardCount * 12) - (highCount * 8)).clamp(15, 100);

      // Penalize excessive detours (> 25% longer than the shortest route)
      final detourPenalty = route.distanceMeters > minDistanceMeters * 1.25
          ? (route.distanceMeters - minDistanceMeters) * 4.0
          : 0.0;

      return ScoredRouteResult(
        route: route,
        hazardsOnRoute: matchedHazards.values.toList(),
        safetyScorePercent: safetyScore,
        graphCost: cost + detourPenalty,
      );
    }).toList();

    results.sort((a, b) => a.graphCost.compareTo(b.graphCost));
    return results;
  }

  static double _dijkstraShortestCost(
    List<List<GraphEdge>> adj,
    int start,
    int target,
  ) {
    final n = adj.length;
    final dist = List<double>.filled(n, double.infinity);
    final visited = List<bool>.filled(n, false);
    dist[start] = 0;

    for (int step = 0; step < n; step++) {
      int u = -1;
      double best = double.infinity;
      for (int i = 0; i < n; i++) {
        if (!visited[i] && dist[i] < best) {
          best = dist[i];
          u = i;
        }
      }
      if (u == -1 || u == target) break;
      visited[u] = true;

      for (final edge in adj[u]) {
        final nd = dist[u] + edge.weight;
        if (nd < dist[edge.toIndex]) {
          dist[edge.toIndex] = nd;
        }
      }
    }
    return dist[target];
  }

  /// True perpendicular point-to-segment distance using local equirectangular projection.
  static double _distanceToSegmentMeters(LatLng p, LatLng a, LatLng b) {
    const r = 6371000.0;
    final cosLat = math.cos(_deg2rad(p.latitude));
    final ax = _deg2rad(a.longitude - p.longitude) * cosLat * r;
    final ay = _deg2rad(a.latitude - p.latitude) * r;
    final bx = _deg2rad(b.longitude - p.longitude) * cosLat * r;
    final by = _deg2rad(b.latitude - p.latitude) * r;

    final dx = bx - ax;
    final dy = by - ay;
    final lenSq = dx * dx + dy * dy;
    if (lenSq == 0) return math.sqrt(ax * ax + ay * ay);
    final t = (-(ax * dx + ay * dy) / lenSq).clamp(0.0, 1.0);
    final projX = ax + t * dx;
    final projY = ay + t * dy;
    return math.sqrt(projX * projX + projY * projY);
  }

  static double _haversineMeters(LatLng a, LatLng b) {
    const r = 6371000.0;
    final dLat = _deg2rad(b.latitude - a.latitude);
    final dLng = _deg2rad(b.longitude - a.longitude);
    final sinLat = math.sin(dLat / 2);
    final sinLng = math.sin(dLng / 2);
    final h = sinLat * sinLat +
        math.cos(_deg2rad(a.latitude)) *
            math.cos(_deg2rad(b.latitude)) *
            sinLng *
            sinLng;
    return 2 * r * math.atan2(math.sqrt(h), math.sqrt(1 - h));
  }

  static double _deg2rad(double deg) => deg * (math.pi / 180.0);

  /// Finds the nearest real hazard within [maxAlertMeters] of [userPosition].
  /// Returns null if the road ahead is clear (so no false alert is triggered).
  static ({HazardModel hazard, double distanceMeters})? findNearestHazard({
    required LatLng userPosition,
    required List<HazardModel> hazards,
    double maxAlertMeters = 120.0,
  }) {
    HazardModel? nearest;
    double bestDist = double.infinity;

    for (final h in hazards) {
      final d = _haversineMeters(
        userPosition,
        LatLng(h.latitude, h.longitude),
      );
      if (d <= maxAlertMeters && d < bestDist) {
        bestDist = d;
        nearest = h;
      }
    }

    if (nearest == null) return null;
    return (hazard: nearest, distanceMeters: bestDist);
  }
}
