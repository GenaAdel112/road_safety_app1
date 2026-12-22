import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart' as gmaps;
import 'package:latlong2/latlong.dart' as osm;
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/models/hazard_model.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/screens/map/map_hazard_details_sheet.dart';
import 'package:road_safety_app/services/google_maps_service.dart';
import 'package:road_safety_app/services/hazard_alert_sound.dart';
import 'package:road_safety_app/services/route_hazard_graph.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';
import 'package:road_safety_app/widgets/hazard_pin_widget.dart';
import 'package:road_safety_app/widgets/map_filter_bar.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';
import 'package:road_safety_app/widgets/road_safety_bottom_nav.dart';

class AlertScreen extends StatefulWidget {
  const AlertScreen({super.key});

  @override
  State<AlertScreen> createState() => _AlertScreenState();
}

class _AlertScreenState extends State<AlertScreen> {
  final MapController _mapController = MapController();
  String _selectedFilterKey = 'near_me';
  gmaps.LatLng _currentGps = GoogleMapsService.defaultAswanCenter;
  StreamSubscription<gmaps.LatLng>? _gpsSub;
  ({HazardModel hazard, double distanceMeters})? _nearbyAlert;
  String? _lastAlertedHazardId;
  bool _gpsStarted = false;
  bool _fittedRouteOnce = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_gpsStarted) {
      _gpsStarted = true;
      unawaited(_initTripTracking());
    }
  }

  @override
  void dispose() {
    _gpsSub?.cancel();
    HazardAlertSound.stop();
    _mapController.dispose();
    super.dispose();
  }

  Future<void> _initTripTracking() async {
    final arg = ModalRoute.of(context)?.settings.arguments;
    final scoredRoute = arg is ScoredRouteResult ? arg : null;
    final fix = await GoogleMapsService.getCurrentLocationDetailed();
    if (!mounted) return;
    setState(() => _currentGps = fix.position);
    _evaluateProximity(fix.position);
    _fitRouteOrCenter(scoredRoute, fix.position);

    _gpsSub?.cancel();
    _gpsSub = GoogleMapsService.watchPositionStream().listen((livePos) {
      if (!mounted) return;
      setState(() => _currentGps = livePos);
      _evaluateProximity(livePos);
    });
  }

  void _fitRouteOrCenter(ScoredRouteResult? scoredRoute, gmaps.LatLng pos) {
    try {
      final pts = scoredRoute?.route.points
              .map((p) => osm.LatLng(p.latitude, p.longitude))
              .toList() ??
          const <osm.LatLng>[];
      if (pts.length >= 2 && !_fittedRouteOnce) {
        _fittedRouteOnce = true;
        final bounds = LatLngBounds.fromPoints(pts);
        _mapController.fitCamera(
          CameraFit.bounds(
            bounds: bounds,
            padding: const EdgeInsets.fromLTRB(48, 120, 48, 110),
          ),
        );
      } else {
        _mapController.move(osm.LatLng(pos.latitude, pos.longitude), 15.0);
      }
    } catch (_) {}
  }

  void _evaluateProximity(gmaps.LatLng pos) {
    if (!mounted) return;
    final appState = AppStateScope.of(context);
    if (!appState.nearbyHazardAlerts) {
      if (_nearbyAlert != null) setState(() => _nearbyAlert = null);
      return;
    }
    final match = RouteHazardGraph.findNearestHazard(
      userPosition: pos,
      hazards: appState.hazards,
      maxAlertMeters: 120.0,
    );
    setState(() => _nearbyAlert = match);
    if (match != null && _lastAlertedHazardId != match.hazard.id) {
      _lastAlertedHazardId = match.hazard.id;
      HazardAlertSound.playFiveSecondAlert();
    } else if (match == null) {
      _lastAlertedHazardId = null;
    }
  }

  void _backToDirectionRoute() {
    if (Navigator.canPop(context)) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacementNamed(context, AppRoutes.directionRoute);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final arg = ModalRoute.of(context)?.settings.arguments;
    final scoredRoute = arg is ScoredRouteResult ? arg : null;
    final blueDotPoint = osm.LatLng(_currentGps.latitude, _currentGps.longitude);

    final rawRoutePoints = scoredRoute?.route.points
            .map((p) => osm.LatLng(p.latitude, p.longitude))
            .toList() ??
        const <osm.LatLng>[];
    // Preserve the exact shortest OSRM polyline without distorting the start point
    final List<osm.LatLng> routePoints =
        rawRoutePoints.isNotEmpty ? rawRoutePoints : [blueDotPoint];

    final filteredHazards = appState.hazards.where((h) {
      final typeLower = h.type.toLowerCase();
      final statusLower = h.resolutionStatus.toLowerCase();
      return switch (_selectedFilterKey) {
        'near_me' => Geolocator.distanceBetween(
              _currentGps.latitude,
              _currentGps.longitude,
              h.latitude,
              h.longitude,
            ) <=
            5000,
        'potholes' => typeLower.contains('pothole'),
        'speed_bumps' => typeLower.contains('speed'),
        'approved' =>
          statusLower.contains('active') || statusLower.contains('approved'),
        'pending' => statusLower.contains('pending'),
        _ => true,
      };
    }).toList();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const RoadSafetyAppBar(),
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  FlutterMap(
                    mapController: _mapController,
                    options: MapOptions(
                      initialCenter: blueDotPoint,
                      initialZoom: 14.0,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.roadsafety.app',
                      ),
                      if (routePoints.length >= 2)
                        PolylineLayer(
                          polylines: [
                            Polyline(
                              points: routePoints,
                              color: AppColors.primary,
                              strokeWidth: 5.5,
                            ),
                          ],
                        ),
                      MarkerLayer(
                        markers: [
                          // Blue dot for user's live GPS location
                          Marker(
                            point: blueDotPoint,
                            width: 26,
                            height: 26,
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
                          if (routePoints.length >= 2)
                            Marker(
                              point: routePoints.last,
                              width: 34,
                              height: 34,
                              child: const Icon(
                                Icons.location_on,
                                size: 32,
                                color: AppColors.accentRed,
                              ),
                            ),
                          ...filteredHazards.map((h) {
                            return Marker(
                              point: osm.LatLng(h.latitude, h.longitude),
                              width: 36,
                              height: 36,
                              child: HazardPinWidget(
                                isHighSeverity: h.isHighSeverity,
                                onTap: () => MapHazardDetailsSheet.show(
                                  context,
                                  hazard: h,
                                ),
                              ),
                            );
                          }),
                        ],
                      ),
                    ],
                  ),
                  // Back button + Filter chips
                  Positioned(
                    left: 0,
                    right: 0,
                    top: 10,
                    child: Row(
                      children: [
                        const SizedBox(width: 8),
                        Material(
                          color: isDark ? AppColors.cardDark : AppColors.white,
                          shape: const CircleBorder(),
                          elevation: 2,
                          child: IconButton(
                            tooltip: AppStrings.selectDirectionRoute(ar),
                            onPressed: _backToDirectionRoute,
                            icon: Icon(
                              Icons.chevron_left,
                              size: 26,
                              color: isDark
                                  ? AppColors.white
                                  : AppColors.secondary,
                            ),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(
                              minWidth: 36,
                              minHeight: 36,
                            ),
                          ),
                        ),
                        Expanded(
                          child: MapFilterBar(
                            selectedKey: _selectedFilterKey,
                            onSelected: (k) =>
                                setState(() => _selectedFilterKey = k),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // SLOW DOWN Alert card ONLY shown when near a real MongoDB hazard node
                  if (_nearbyAlert != null)
                    Positioned(
                      left: 16,
                      right: 16,
                      top: 58,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 12,
                        ),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.cardDark : AppColors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: AppColors.borderLight),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x40000000),
                              offset: Offset(0, 5),
                              blurRadius: 4,
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Image.asset(
                              AppAssets.sirenAlert,
                              width: 58,
                              height: 58,
                              fit: BoxFit.contain,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.center,
                                children: [
                                  Text(
                                    AppStrings.slowDown(ar),
                                    style: AppTextStyles.cardTitle.copyWith(
                                      fontSize: 16,
                                      color: isDark
                                          ? AppColors.white
                                          : AppColors.darkInk,
                                    ),
                                  ),
                                  Text(
                                    ar
                                        ? '${_nearbyAlert!.hazard.localizedType(true)} على بعد ${_nearbyAlert!.distanceMeters.round()} متر'
                                        : '${_nearbyAlert!.hazard.type} detected ${_nearbyAlert!.distanceMeters.round()} m ahead',
                                    textAlign: TextAlign.center,
                                    style: AppTextStyles.bodyMedium.copyWith(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w400,
                                      color: isDark
                                          ? AppColors.white
                                          : AppColors.darkInk,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  Positioned(
                    left: 18,
                    right: 18,
                    bottom: 14,
                    child: AppButton(
                      label: '+  ${AppStrings.reportHazard(ar)}',
                      height: 42,
                      borderRadius: 14,
                      variant: AppButtonVariant.blackPill,
                      onPressed: () => Navigator.pushNamed(
                        context,
                        AppRoutes.reportHazard,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: RoadSafetyBottomNav(
          currentIndex: 1,
          onTap: (index) {
            appState.setTabIndex(index);
            Navigator.pushNamedAndRemoveUntil(
              context,
              AppRoutes.mainShell,
              (_) => false,
              arguments: index,
            );
          },
        ),
      ),
    );
  }
}
