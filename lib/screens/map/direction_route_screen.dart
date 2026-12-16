import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/services/google_maps_service.dart';
import 'package:road_safety_app/services/route_hazard_graph.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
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
    AppAssets.iconModePlane,
  ];

  final _startController = TextEditingController();
  final _destController = TextEditingController();
  int _selectedModeIndex = 1;
  LatLng _originLatLng = GoogleMapsService.defaultAswanCenter;
  bool _isCalculatingRoute = false;

  @override
  void initState() {
    super.initState();
    _loadCurrentLocation();
  }

  Future<void> _loadCurrentLocation() async {
    final loc = await GoogleMapsService.getCurrentLocation();
    if (mounted) {
      setState(() => _originLatLng = loc);
    }
  }

  @override
  void dispose() {
    _startController.dispose();
    _destController.dispose();
    super.dispose();
  }

  void _swapPoints() {
    final temp = _startController.text;
    _startController.text = _destController.text;
    _destController.text = temp;
    setState(() {});
  }

  Future<void> _startRoute(String destination) async {
    if (_isCalculatingRoute) return;
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final destText = destination.trim().isEmpty
        ? _destController.text.trim()
        : destination.trim();
    if (destText.isEmpty) return;

    _destController.text = destText;
    setState(() => _isCalculatingRoute = true);
    try {
      final startText = _startController.text.trim();
      final originCoords = startText.isNotEmpty
          ? (await GoogleMapsService.geocodeAddress(startText)) ??
              _originLatLng
          : _originLatLng;
      final destCoords = await GoogleMapsService.geocodeAddress(destText);
      final candidates = await GoogleMapsService.fetchDirections(
        origin: originCoords,
        destinationQuery: destText,
        destinationLatLng: destCoords,
      );
      final ranked = RouteHazardGraph.rankRoutesByHazardGraph(
        candidates: candidates,
        hazards: appState.hazards,
      );
      if (!mounted) return;
      final best = ranked.isNotEmpty ? ranked.first : null;
      final summary = best != null
          ? AppStrings.byBool(
              ar,
              'Safest graph route: ${best.route.summary} (${best.safetyScorePercent}% safe · ${best.hazardsOnRoute.length} hazards)',
              'أكثر مسار أمانًا: ${best.route.summary} (أمان ${best.safetyScorePercent}% · ${best.hazardsOnRoute.length} مخاطر)',
            )
          : AppStrings.byBool(
              ar,
              'Route preview started to $destText',
              'بدأت معاينة المسار إلى $destText',
            );

      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(summary)));
      Navigator.pushNamed(context, AppRoutes.alert, arguments: best);
    } finally {
      if (mounted) setState(() => _isCalculatingRoute = false);
    }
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
                                color: isSelected
                                    ? AppColors.chipGreyBg
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(18),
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
                                suffix: const Icon(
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
                                onSubmitted: (value) {
                                  if (value.trim().isNotEmpty) {
                                    _startRoute(value.trim());
                                  }
                                },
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
                              onTap: () {
                                setState(() {
                                  _startController.text = AppStrings.byBool(
                                    ar,
                                    'Current GPS Location (Aswan)',
                                    'الموقع الحالي (أسوان)',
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
                            Expanded(
                              child: Material(
                                color: Colors.transparent,
                                child: ListView.separated(
                                  itemCount: places.length,
                                  separatorBuilder: (_, _) =>
                                      const SizedBox(height: 8),
                                  itemBuilder: (context, index) {
                                    final place = places[index];
                                    final placeTitle = place.localizedTitle(ar);
                                    final placeSubtitle =
                                        place.localizedSubtitle(ar);
                                    final placeStatusNote =
                                        place.localizedStatusNote(ar);
                                    return ListTile(
                                      contentPadding: EdgeInsets.zero,
                                      onTap: () => _startRoute(placeTitle),
                                      leading: CircleAvatar(
                                        radius: 18,
                                        backgroundColor: isDark
                                            ? AppColors.scaffoldDark
                                            : AppColors.communitySurface,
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
                                        overflow: TextOverflow.ellipsis,
                                        style:
                                            AppTextStyles.bodyMedium.copyWith(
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
                                            overflow: TextOverflow.ellipsis,
                                            style: AppTextStyles.bodySmall,
                                          ),
                                          if (placeStatusNote != null)
                                            Text(
                                              placeStatusNote,
                                              style: AppTextStyles.caption
                                                  .copyWith(
                                                color: AppColors.verifiedGreen,
                                              ),
                                            ),
                                        ],
                                      ),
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
    this.onSubmitted,
  });

  final TextEditingController controller;
  final String hintText;
  final bool isArabic;
  final Widget? suffix;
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
