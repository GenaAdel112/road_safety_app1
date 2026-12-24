import 'dart:async';

import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/models/route_place_model.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/services/google_maps_service.dart';
import 'package:road_safety_app/services/route_hazard_graph.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/utils/app_feedback.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';

class DirectionRouteScreen extends StatefulWidget {
  const DirectionRouteScreen({super.key});

  @override
  State<DirectionRouteScreen> createState() => _DirectionRouteScreenState();
}

class _DirectionRouteScreenState extends State<DirectionRouteScreen> {
  static const List<String> _modeAssets = [
    AppAssets.iconModeTurn,
    AppAssets.iconModeCar,
    AppAssets.iconModeBus,
    AppAssets.iconModeWalk,
    AppAssets.iconModeBike,
  ];

  final _startController = TextEditingController();
  final _destController = TextEditingController();
  int _selectedModeIndex = 1;
  LatLng _originLatLng = GoogleMapsService.defaultAswanCenter;
  LatLng? _selectedOriginCoords;
  LatLng? _selectedDestCoords;
  bool _useCurrentGpsStart = true;
  bool _editingStart = false;
  bool _isCalculatingRoute = false;
  bool _isSearchingPlaces = false;
  bool _loadedHistory = false;
  List<PlaceSuggestion> _liveSuggestions = const [];
  Timer? _searchDebounce;

  @override
  void initState() {
    super.initState();
    _loadCurrentLocation();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_loadedHistory) {
      _loadedHistory = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          AppStateScope.of(context).refreshRecentRoutes();
        }
      });
    }
  }

  Future<void> _loadCurrentLocation() async {
    final loc = await GoogleMapsService.getCurrentLocation();
    if (mounted) {
      setState(() => _originLatLng = loc);
    }
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    _startController.dispose();
    _destController.dispose();
    super.dispose();
  }

  void _onQueryChanged(String value, {required bool isStart}) {
    _editingStart = isStart;
    if (isStart) {
      _selectedOriginCoords = null;
      _useCurrentGpsStart = value.trim().isEmpty;
    } else {
      _selectedDestCoords = null;
    }
    _searchDebounce?.cancel();
    final trimmed = value.trim();
    if (trimmed.length < 2) {
      if (_liveSuggestions.isNotEmpty || _isSearchingPlaces) {
        setState(() {
          _liveSuggestions = const [];
          _isSearchingPlaces = false;
        });
      }
      return;
    }
    setState(() => _isSearchingPlaces = true);
    _searchDebounce = Timer(const Duration(milliseconds: 300), () async {
      final biasCenter = _editingStart
          ? _originLatLng
          : (_selectedOriginCoords ?? _originLatLng);
      final results =
          await GoogleMapsService.searchPlaces(trimmed, near: biasCenter);
      if (!mounted) return;
      final activeText = _editingStart
          ? _startController.text.trim()
          : _destController.text.trim();
      if (activeText != trimmed) return;
      setState(() {
        _liveSuggestions = results;
        _isSearchingPlaces = false;
      });
    });
  }

  void _onSelectSuggestion(PlaceSuggestion s) {
    final coords = (s.latitude != null && s.longitude != null)
        ? LatLng(s.latitude!, s.longitude!)
        : null;
    if (_editingStart) {
      setState(() {
        _startController.text = s.description;
        _selectedOriginCoords = coords;
        _useCurrentGpsStart = false;
        _liveSuggestions = const [];
        _isSearchingPlaces = false;
      });
    } else {
      setState(() {
        _destController.text = s.description;
        _selectedDestCoords = coords;
        _liveSuggestions = const [];
        _isSearchingPlaces = false;
      });
      unawaited(_startRoute(s.description, explicitDestCoords: coords));
    }
  }

  void _swapPoints() {
    final tempText = _startController.text;
    _startController.text = _destController.text;
    _destController.text = tempText;
    final tempCoords = _selectedOriginCoords;
    _selectedOriginCoords = _selectedDestCoords;
    _selectedDestCoords = tempCoords;
    _useCurrentGpsStart = _startController.text.trim().isEmpty;
    setState(() => _liveSuggestions = const []);
  }

  Future<void> _startRoute(
    String destination, {
    LatLng? explicitDestCoords,
    LatLng? explicitOriginCoords,
    String? explicitOriginLabel,
  }) async {
    if (_isCalculatingRoute) return;
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final destText = destination.trim().isEmpty
        ? _destController.text.trim()
        : destination.trim();
    if (destText.isEmpty) return;

    _destController.text = destText;
    setState(() {
      _isCalculatingRoute = true;
      _liveSuggestions = const [];
    });
    try {
      final startText = (explicitOriginLabel ?? _startController.text).trim();
      final bool followLiveGps = explicitOriginCoords == null &&
          (_useCurrentGpsStart || startText.isEmpty);

      LatLng originCoords;
      String originLabel;
      if (explicitOriginCoords != null) {
        originCoords = explicitOriginCoords;
        originLabel = startText.isNotEmpty ? startText : 'Selected Origin';
      } else if (followLiveGps) {
        originCoords = await GoogleMapsService.getCurrentLocation();
        _originLatLng = originCoords;
        originLabel = AppStrings.byBool(
          ar,
          'Current GPS Location',
          'الموقع الحالي (GPS)',
        );
      } else {
        originCoords = _selectedOriginCoords ??
            (await GoogleMapsService.geocodeAddress(
              startText,
              near: _originLatLng,
            )) ??
            _originLatLng;
        originLabel = startText;
      }

      final destCoords = explicitDestCoords ??
          _selectedDestCoords ??
          await GoogleMapsService.geocodeAddress(destText, near: originCoords);
      if (destCoords == null) {
        if (!mounted) return;
        AppFeedback.showWarning(
          context,
          AppStrings.byBool(
            ar,
            'Could not find "$destText" on the map. Please pick a location from the list.',
            'تعذر العثور على "$destText" على الخريطة. اختر موقعًا من القائمة.',
          ),
        );
        return;
      }

      final profile = switch (_selectedModeIndex) {
        3 => 'foot',
        4 => 'bike',
        _ => 'driving',
      };
      final candidates = await GoogleMapsService.fetchDirections(
        origin: originCoords,
        destinationQuery: destText,
        destinationLatLng: destCoords,
        profile: profile,
      );
      final ranked = RouteHazardGraph.rankRoutesByHazardGraph(
        candidates: candidates,
        hazards: appState.hazards,
      );
      if (!mounted) return;
      final best = ranked.isNotEmpty
          ? ranked.first.copyWithMetadata(
              originLabel: originLabel,
              destinationLabel: destText,
              followLiveGpsStart: followLiveGps,
            )
          : null;

      if (best != null) {
        final note = AppStrings.byBool(
          ar,
          '${best.safetyScorePercent}% safe · ${best.hazardsOnRoute.length} hazards',
          'أمان ${best.safetyScorePercent}% · ${best.hazardsOnRoute.length} مخاطر',
        );
        unawaited(
          appState.saveRouteToHistoryAsync(
            originLatitude: originCoords.latitude,
            originLongitude: originCoords.longitude,
            destinationLatitude: destCoords.latitude,
            destinationLongitude: destCoords.longitude,
            routeDistanceMeters: best.route.distanceMeters,
            estimatedDurationSeconds:
                (best.route.distanceMeters / 10).round().clamp(60, 86400),
            originLabel: originLabel,
            destinationLabel: destText,
            statusNote: note,
            hazardIds: best.hazardsOnRoute.map((h) => h.id).toList(),
          ),
        );
      }

      Navigator.pushNamed(context, AppRoutes.alert, arguments: best);
    } finally {
      if (mounted) setState(() => _isCalculatingRoute = false);
    }
  }

  Future<void> _openSavedHistoryItem(RoutePlaceModel place, bool ar) async {
    final title = place.localizedTitle(ar);
    final hasDest = place.destinationLatitude != null &&
        place.destinationLongitude != null;
    final hasOrigin =
        place.originLatitude != null && place.originLongitude != null;
    await _startRoute(
      title,
      explicitDestCoords: hasDest
          ? LatLng(place.destinationLatitude!, place.destinationLongitude!)
          : null,
      explicitOriginCoords: hasOrigin
          ? LatLng(place.originLatitude!, place.originLongitude!)
          : null,
      explicitOriginLabel: place.localizedSubtitle(ar),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final places = appState.recentPlaces;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const RoadSafetyAppBar(),
            ScreenBackHeader(
              title: AppStrings.selectDirectionRoute(ar),
              titleColor: AppColors.titleGold,
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 6, 18, 14),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(_modeAssets.length, (index) {
                        final isSelected = index == _selectedModeIndex;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                          child: InkWell(
                            onTap: () =>
                                setState(() => _selectedModeIndex = index),
                            borderRadius: BorderRadius.circular(18),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.chipGreyBg,
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.primary
                                      : Colors.transparent,
                                  width: 1.5,
                                ),
                              ),
                              child: Image.asset(
                                _modeAssets[index],
                                width: 20,
                                height: 20,
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Column(
                          children: [
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.drag_indicator,
                                  size: 16,
                                  color: AppColors.borderMedium
                                      .withValues(alpha: 0.55),
                                ),
                                const SizedBox(width: 2),
                                Container(
                                  width: 18,
                                  height: 18,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: isDark
                                          ? AppColors.white
                                          : AppColors.secondary,
                                      width: 1.5,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            Padding(
                              padding: const EdgeInsetsDirectional.only(start: 18),
                              child: Column(
                                children: List.generate(
                                  3,
                                  (_) => Container(
                                    width: 4,
                                    height: 4,
                                    margin: const EdgeInsets.symmetric(
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isDark
                                          ? AppColors.white
                                          : AppColors.secondary,
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.drag_indicator,
                                  size: 16,
                                  color: AppColors.borderMedium
                                      .withValues(alpha: 0.55),
                                ),
                                const SizedBox(width: 2),
                                Icon(
                                  Icons.location_on,
                                  size: 20,
                                  color: isDark
                                      ? AppColors.white
                                      : AppColors.secondary,
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            children: [
                              _RouteInputBox(
                                controller: _startController,
                                isArabic: ar,
                                hintText: AppStrings.byBool(
                                  ar,
                                  'Choose starting point, or click on the map',
                                  'اختر نقطة البداية أو اضغط على الخريطة',
                                ),
                                onChanged: (v) =>
                                    _onQueryChanged(v, isStart: true),
                                suffix: _startController.text.isNotEmpty
                                    ? IconButton(
                                        padding: EdgeInsets.zero,
                                        iconSize: 18,
                                        onPressed: () {
                                          _startController.clear();
                                          _onQueryChanged('', isStart: true);
                                        },
                                        icon: const Icon(
                                          Icons.close,
                                          size: 18,
                                          color: AppColors.mutedSlate,
                                        ),
                                      )
                                    : const Icon(
                                        Icons.search,
                                        size: 20,
                                        color: AppColors.secondary,
                                      ),
                              ),
                              const SizedBox(height: 10),
                              _RouteInputBox(
                                controller: _destController,
                                isArabic: ar,
                                hintText: AppStrings.byBool(
                                  ar,
                                  'Choose destination',
                                  'اختر الوجهة',
                                ),
                                onChanged: (v) =>
                                    _onQueryChanged(v, isStart: false),
                                onSubmitted: (value) {
                                  if (value.trim().isNotEmpty) {
                                    _startRoute(value.trim());
                                  }
                                },
                                suffix: _destController.text.isNotEmpty
                                    ? IconButton(
                                        padding: EdgeInsets.zero,
                                        iconSize: 18,
                                        onPressed: () {
                                          _destController.clear();
                                          _onQueryChanged('', isStart: false);
                                        },
                                        icon: const Icon(
                                          Icons.close,
                                          size: 18,
                                          color: AppColors.mutedSlate,
                                        ),
                                      )
                                    : null,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        IconButton(
                          tooltip: AppStrings.byBool(ar, 'Swap points', 'تبديل'),
                          onPressed: _swapPoints,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 34,
                            minHeight: 34,
                          ),
                          icon: Icon(
                            Icons.swap_vert_rounded,
                            color: isDark
                                ? AppColors.white
                                : AppColors.secondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                        decoration: BoxDecoration(
                          color: isDark ? AppColors.cardDark : AppColors.white,
                          borderRadius:
                              BorderRadius.circular(AppDimensions.radiusCard),
                          border: Border.all(
                            color: isDark
                                ? AppColors.borderDark
                                : AppColors.borderLight,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            InkWell(
                              onTap: () async {
                                final loc =
                                    await GoogleMapsService.getCurrentLocation();
                                if (!mounted) return;
                                setState(() {
                                  _originLatLng = loc;
                                  _selectedOriginCoords = loc;
                                  _useCurrentGpsStart = true;
                                  _liveSuggestions = const [];
                                  _startController.text = AppStrings.byBool(
                                    ar,
                                    'Current GPS Location',
                                    'الموقع الحالي (GPS)',
                                  );
                                });
                              },
                              borderRadius: BorderRadius.circular(24),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: isDark
                                      ? AppColors.borderDark
                                      : AppColors.chipGreyBg,
                                  borderRadius: BorderRadius.circular(24),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Image.asset(
                                      AppAssets.iconPreciseLocation,
                                      width: 18,
                                      height: 18,
                                    ),
                                    const SizedBox(width: 8),
                                    Text(
                                      AppStrings.byBool(
                                        ar,
                                        'Use precise location',
                                        'استخدام الموقع الدقيق',
                                      ),
                                      style: AppTextStyles.caption.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: isDark
                                            ? AppColors.white
                                            : AppColors.mutedSlate,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 12),
                            if (_isCalculatingRoute || _isSearchingPlaces)
                              const LinearProgressIndicator(minHeight: 2),
                            Expanded(
                              child: Material(
                                color: Colors.transparent,
                                child: _liveSuggestions.isNotEmpty
                                    ? ListView.separated(
                                        itemCount: _liveSuggestions.length,
                                        separatorBuilder: (_, _) =>
                                            const SizedBox(height: 6),
                                        itemBuilder: (context, index) {
                                          final s = _liveSuggestions[index];
                                          return ListTile(
                                            contentPadding: EdgeInsets.zero,
                                            onTap: () => _onSelectSuggestion(s),
                                            leading: CircleAvatar(
                                              radius: 18,
                                              backgroundColor: isDark
                                                  ? AppColors.scaffoldDark
                                                  : AppColors.communitySurface,
                                              child: Icon(
                                                Icons.location_on_outlined,
                                                size: 18,
                                                color: isDark
                                                    ? AppColors.white
                                                    : AppColors.secondary,
                                              ),
                                            ),
                                            title: Text(
                                              s.description,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: AppTextStyles.bodySmall
                                                  .copyWith(
                                                color: isDark
                                                    ? AppColors.white
                                                    : AppColors.darkInk,
                                              ),
                                            ),
                                            trailing: s.formattedDistance != null
                                                ? Text(
                                                    s.formattedDistance!,
                                                    style: AppTextStyles.caption
                                                        .copyWith(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                      color: AppColors.primary,
                                                    ),
                                                  )
                                                : null,
                                          );
                                        },
                                      )
                                    : places.isEmpty
                                        ? Center(
                                            child: Text(
                                              AppStrings.byBool(
                                                ar,
                                                'Type a location above to search real map places.\nYour past searches from MongoDB appear here.',
                                                'اكتب اسم المنطقة بالأعلى للبحث على الخريطة.\nسيظهر هنا سجل رحلاتك المحفوظ في قاعدة البيانات.',
                                              ),
                                              textAlign: TextAlign.center,
                                              style: AppTextStyles.bodySmall,
                                            ),
                                          )
                                        : ListView.separated(
                                            itemCount: places.length,
                                            separatorBuilder: (_, _) =>
                                                const SizedBox(height: 8),
                                            itemBuilder: (context, index) {
                                              final place = places[index];
                                              final placeTitle =
                                                  place.localizedTitle(ar);
                                              final placeSubtitle =
                                                  place.localizedSubtitle(ar);
                                              final placeStatusNote =
                                                  place.localizedStatusNote(ar);
                                              return ListTile(
                                                contentPadding: EdgeInsets.zero,
                                                onTap: () =>
                                                    _openSavedHistoryItem(
                                                        place, ar),
                                                leading: CircleAvatar(
                                                  radius: 18,
                                                  backgroundColor: isDark
                                                      ? AppColors.scaffoldDark
                                                      : AppColors
                                                          .communitySurface,
                                                  child: Icon(
                                                    Icons.access_time,
                                                    size: 18,
                                                    color: isDark
                                                        ? AppColors.white
                                                        : AppColors.secondary,
                                                  ),
                                                ),
                                                title: Text(
                                                  placeTitle,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: AppTextStyles
                                                      .bodyMedium
                                                      .copyWith(
                                                    color: isDark
                                                        ? AppColors.white
                                                        : AppColors.darkInk,
                                                  ),
                                                ),
                                                subtitle: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      placeSubtitle,
                                                      maxLines: 1,
                                                      overflow:
                                                          TextOverflow.ellipsis,
                                                      style: AppTextStyles
                                                          .bodySmall,
                                                    ),
                                                    if (placeStatusNote != null)
                                                      Text(
                                                        placeStatusNote,
                                                        style: AppTextStyles
                                                            .caption
                                                            .copyWith(
                                                          color: AppColors
                                                              .verifiedGreen,
                                                        ),
                                                      ),
                                                  ],
                                                ),
                                                trailing: appState.isAuthenticated
                                                    ? IconButton(
                                                        icon: const Icon(
                                                          Icons.close,
                                                          size: 16,
                                                          color: AppColors
                                                              .mutedSlate,
                                                        ),
                                                        onPressed: () => appState
                                                            .deleteRouteFromHistoryAsync(
                                                                place.id),
                                                      )
                                                    : null,
                                              );
                                            },
                                          ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RouteInputBox extends StatelessWidget {
  const _RouteInputBox({
    required this.controller,
    required this.hintText,
    required this.isArabic,
    this.suffix,
    this.onChanged,
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hintText;
  final bool isArabic;
  final Widget? suffix;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.white,
        borderRadius: BorderRadius.circular(AppDimensions.radiusCard),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderMedium,
          width: 1.3,
        ),
      ),
      child: TextField(
        controller: controller,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        textDirection: isArabic ? TextDirection.rtl : TextDirection.ltr,
        textAlign: TextAlign.start,
        keyboardType: TextInputType.text,
        textInputAction: TextInputAction.search,
        minLines: 1,
        maxLines: 2,
        style: AppTextStyles.bodySmall.copyWith(
          color: isDark ? AppColors.white : AppColors.darkInk,
        ),
        decoration: InputDecoration(
          hintText: hintText,
          hintMaxLines: 2,
          hintStyle: AppTextStyles.bodySmall,
          suffixIcon: suffix,
          suffixIconConstraints: const BoxConstraints(
            minWidth: 36,
            minHeight: 36,
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 12,
            vertical: 13,
          ),
        ),
      ),
    );
  }
}

