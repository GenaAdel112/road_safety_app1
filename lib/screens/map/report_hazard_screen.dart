import 'dart:async';

import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/services/google_maps_service.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/utils/app_feedback.dart';
import 'package:road_safety_app/widgets/app_asset_image.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';
import 'package:road_safety_app/widgets/app_text_fields.dart';
import 'package:road_safety_app/widgets/photo_capture_sheet.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';

class ReportHazardScreen extends StatefulWidget {
  const ReportHazardScreen({super.key});

  @override
  State<ReportHazardScreen> createState() => _ReportHazardScreenState();
}

class _ReportHazardScreenState extends State<ReportHazardScreen> {
  static const List<String> _hazardKeys = [
    'Pothole',
    'Speed bump',
    'Others',
  ];

  static const String _defaultEnLocation = 'Nagaa Al Karur, Aswan';
  static const String _defaultArLocation = 'نجع الكرور، أسوان';
  static const String _defaultEnDesc =
      'Hazard is in the right lane. Please approach slowly.';
  static const String _defaultArDesc =
      'الخطر في الحارة اليمنى. يرجى الاقتراب ببطء.';

  final _formKey = GlobalKey<FormState>();
  final _locationController =
      TextEditingController(text: _defaultEnLocation);
  final _descriptionController =
      TextEditingController(text: _defaultEnDesc);
  bool _initialized = false;

  String _selectedType = 'Pothole';
  String? _selectedPhotoAsset;
  bool _confirmedAccurate = false;
  double? _gpsLat;
  double? _gpsLng;

  @override
  void initState() {
    super.initState();
    unawaited(_loadLiveLocation());
  }

  Future<void> _loadLiveLocation() async {
    try {
      final pos = await GoogleMapsService.getCurrentLocation();
      _gpsLat = pos.latitude;
      _gpsLng = pos.longitude;
      final addr =
          await GoogleMapsService.reverseGeocode(pos.latitude, pos.longitude);
      if (mounted && addr != null && addr.isNotEmpty) {
        setState(() => _locationController.text = addr);
      }
    } catch (_) {}
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ar = AppStateScope.of(context).isArabicHint;
    if (!_initialized) {
      _initialized = true;
      _locationController.text = ar ? _defaultArLocation : _defaultEnLocation;
      _descriptionController.text = ar ? _defaultArDesc : _defaultEnDesc;
    } else {
      if (ar && _locationController.text == _defaultEnLocation) {
        _locationController.text = _defaultArLocation;
      } else if (!ar && _locationController.text == _defaultArLocation) {
        _locationController.text = _defaultEnLocation;
      }
      if (ar && _descriptionController.text == _defaultEnDesc) {
        _descriptionController.text = _defaultArDesc;
      } else if (!ar && _descriptionController.text == _defaultArDesc) {
        _descriptionController.text = _defaultEnDesc;
      }
    }
  }

  @override
  void dispose() {
    _locationController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  String _hazardLabel(String key, bool ar) {
    if (!ar) return key;
    return switch (key) {
      'Pothole' => 'حفرة',
      'Speed bump' => 'مطب',
      _ => 'أخرى',
    };
  }

  Future<void> _openCamera() async {
    final captured = await SimulatedCameraSheet.show(context);
    if (captured != null && mounted) {
      setState(() => _selectedPhotoAsset = captured);
    }
  }

  Future<void> _submit() async {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_confirmedAccurate) {
      AppFeedback.showWarning(
        context,
        AppStrings.byBool(
          ar,
          'Please confirm the report is accurate before submitting.',
          'يرجى تأكيد صحة البلاغ قبل الإرسال.',
        ),
      );
      return;
    }

    if (_gpsLat == null || _gpsLng == null) {
      final pos = await GoogleMapsService.getCurrentLocation();
      _gpsLat = pos.latitude;
      _gpsLng = pos.longitude;
    }

    if (!mounted) return;
    final ok = await appState.submitHazardReportAsync(
      hazardType: _selectedType,
      location: _locationController.text,
      description: _descriptionController.text,
      imageAssetPath: _selectedPhotoAsset,
      latitude: _gpsLat ?? 24.0889,
      longitude: _gpsLng ?? 32.8998,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.pushReplacementNamed(context, AppRoutes.postSubmitted);
    } else {
      AppFeedback.showError(
        context,
        appState.lastActionError ??
            AppStrings.byBool(
              ar,
              'Failed to submit hazard report. Please try again.',
              'فشل إرسال البلاغ إلى قاعدة البيانات.',
            ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ar = AppStateScope.of(context).isArabicHint;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const RoadSafetyAppBar(),
            ScreenBackHeader(
              title: AppStrings.reportHazard(ar),
              titleColor: AppColors.titleGold,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 6, 22, 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.nearBlack,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: AppColors.borderSubtle),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 48,
                              height: 48,
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                              padding: const EdgeInsets.all(9),
                              child: Image.asset(AppAssets.iconReportIntro),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    AppStrings.byBool(
                                      ar,
                                      'Help drivers nearby',
                                      'ساعد السائقين القريبين',
                                    ),
                                    style: AppTextStyles.cardTitle.copyWith(
                                      color: AppColors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    AppStrings.byBool(
                                      ar,
                                      'Only submit when safely parked. Data remains simulated.',
                                      'أرسل البلاغ فقط أثناء التوقف الآمن. البيانات محاكاة.',
                                    ),
                                    style: AppTextStyles.bodySmall.copyWith(
                                      color: AppColors.mutedLightText,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        AppStrings.byBool(ar, 'Hazard type', 'نوع الخطر'),
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: isDark ? AppColors.white : AppColors.darkInk,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: _hazardKeys.map((type) {
                          return Expanded(
                            child: Padding(
                              padding: EdgeInsetsDirectional.only(
                                end: type == _hazardKeys.last ? 0 : 8,
                              ),
                              child: AppFilterChip(
                                label: _hazardLabel(type, ar),
                                isSelected: _selectedType == type,
                                onTap: () =>
                                    setState(() => _selectedType = type),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      OutlinedAppField(
                        label: AppStrings.byBool(ar, 'Location', 'الموقع'),
                        hintText: AppStrings.byBool(
                          ar,
                          'Nagaa Al Karur, Aswan',
                          'نجع الكرور، أسوان',
                        ),
                        controller: _locationController,
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? AppStrings.byBool(
                                ar,
                                'Enter the hazard location',
                                'أدخل موقع الخطر',
                              )
                            : null,
                      ),
                      const SizedBox(height: 14),
                      OutlinedAppField(
                        label: AppStrings.byBool(ar, 'Description', 'الوصف'),
                        hintText: AppStrings.byBool(
                          ar,
                          'Hazard is in the right lane. Please approach slowly.',
                          'الخطر في الحارة اليمنى. يرجى الاقتراب ببطء.',
                        ),
                        controller: _descriptionController,
                        maxLines: 3,
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? AppStrings.byBool(
                                ar,
                                'Enter a brief description',
                                'أدخل وصفًا مختصرًا',
                              )
                            : null,
                      ),
                      const SizedBox(height: 14),
                      InkWell(
                        onTap: _openCamera,
                        borderRadius: BorderRadius.circular(18),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          decoration: BoxDecoration(
                            color: isDark ? AppColors.cardDark : AppColors.white,
                            borderRadius: BorderRadius.circular(18),
                            border: Border.all(
                              color: isDark
                                  ? AppColors.borderDark
                                  : AppColors.borderMedium,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: const BoxDecoration(
                                  color: AppColors.softYellowCircle,
                                  shape: BoxShape.circle,
                                ),
                                child: const Icon(
                                  Icons.add_a_photo_outlined,
                                  size: 18,
                                  color: AppColors.darkInk,
                                ),
                              ),
                              const SizedBox(width: 14),
                              Text(
                                _selectedPhotoAsset == null
                                    ? AppStrings.openCamera(ar)
                                    : AppStrings.byBool(
                                        ar,
                                        'Photo captured (tap to retake)',
                                        'تم التقاط الصورة (اضغط للإعادة)',
                                      ),
                                style: AppTextStyles.buttonText.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: isDark
                                      ? AppColors.white
                                      : AppColors.darkInk,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (_selectedPhotoAsset != null) ...[
                        const SizedBox(height: 12),
                        Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: AppAssetImage(
                                assetPath: _selectedPhotoAsset!,
                                width: double.infinity,
                                fit: BoxFit.fitWidth,
                              ),
                            ),
                            PositionedDirectional(
                              top: 6,
                              end: 6,
                              child: CircleAvatar(
                                radius: 14,
                                backgroundColor: AppColors.secondary,
                                child: IconButton(
                                  padding: EdgeInsets.zero,
                                  iconSize: 16,
                                  onPressed: () =>
                                      setState(() => _selectedPhotoAsset = null),
                                  icon: const Icon(
                                    Icons.close,
                                    color: AppColors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                      const SizedBox(height: 14),
                      Row(
                        children: [
                          SizedBox(
                            width: 24,
                            height: 24,
                            child: Checkbox(
                              value: _confirmedAccurate,
                              onChanged: (v) => setState(
                                  () => _confirmedAccurate = v ?? false),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              AppStrings.byBool(
                                ar,
                                'I confirm this report is accurate to the best of my knowledge.',
                                'أؤكد أن هذا البلاغ دقيق حسب معرفتي.',
                              ),
                              style: AppTextStyles.bodySmall,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 18),
                      AppButton(
                        label: AppStrings.byBool(
                          ar,
                          'Submit for review',
                          'إرسال للمراجعة',
                        ),
                        borderRadius: AppDimensions.radiusButton,
                        onPressed: _submit,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
