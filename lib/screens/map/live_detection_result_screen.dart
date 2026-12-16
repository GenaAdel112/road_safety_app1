import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/models/hazard_model.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/widgets/app_asset_image.dart';
import 'package:road_safety_app/widgets/confidence_or_hazard_badge.dart';
import 'package:road_safety_app/widgets/hazard_pin_widget.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';

class LiveDetectionResultScreen extends StatelessWidget {
  const LiveDetectionResultScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ar = AppStateScope.of(context).isArabicHint;
    final arg = ModalRoute.of(context)?.settings.arguments;
    final hazard = arg is HazardModel
        ? arg
        : const HazardModel(
            id: 'LIVE-1',
            type: 'Speed Bump',
            severityLabel: 'HIGH SEVERITY',
            distanceText: '120 m',
            location: 'Corniche El Nil, Aswan',
            confidencePercent: 94,
            verificationSource: 'CNN + motion verified',
            resolutionStatus: 'Active · Unresolved',
            mapPosition: Offset(0.5, 0.5),
            isHighSeverity: true,
            imageAssetPath: AppAssets.speedBumpSample,
          );

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const RoadSafetyAppBar(),
            ScreenBackHeader(
              title: AppStrings.liveDetectionResult(ar),
              titleColor: AppColors.titleGold,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: Column(
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isDark
                              ? AppColors.borderDark
                              : AppColors.secondary,
                          width: 2,
                        ),
                      ),
                      child: Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: AppAssetImage(
                              assetPath: hazard.imageAssetPath ??
                                  AppAssets.speedBumpSample,
                              width: double.infinity,
                              fit: BoxFit.fitWidth,
                            ),
                          ),
                          const Positioned(
                            left: 12,
                            top: 12,
                            child: HighDangerPillBadge(),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.cardDark : AppColors.white,
                        borderRadius: BorderRadius.circular(
                          AppDimensions.radiusXLCard,
                        ),
                        border: Border.all(
                          color: isDark
                              ? AppColors.borderDark
                              : AppColors.borderMedium,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: hazard.isHighSeverity
                                      ? AppColors.accentRed
                                      : AppColors.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.darkInk,
                                    width: 1.2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.warning_amber_rounded,
                                  color: AppColors.white,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      hazard.localizedSeverity(ar),
                                      style: AppTextStyles.caption.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: hazard.isHighSeverity
                                            ? AppColors.accentRed
                                            : AppColors.goldMuted,
                                      ),
                                    ),
                                    Text(
                                      hazard.localizedType(ar),
                                      style: AppTextStyles.cardTitle.copyWith(
                                        color: isDark
                                            ? AppColors.white
                                            : AppColors.darkInk,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Text(
                                hazard.localizedDistance(ar),
                                style: AppTextStyles.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: isDark
                                      ? AppColors.white
                                      : AppColors.darkInk,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            hazard.localizedLocation(ar),
                            style: AppTextStyles.bodyRegular.copyWith(
                              color: isDark
                                  ? AppColors.white
                                  : AppColors.darkInk,
                            ),
                          ),
                          const SizedBox(height: 12),
                          ConfidenceProgressBar(
                            percent: hazard.confidencePercent,
                            verificationLabel:
                                hazard.localizedVerificationSource(ar),
                          ),
                          const SizedBox(height: 12),
                          Divider(
                            height: 1,
                            color: isDark
                                ? AppColors.borderDark
                                : AppColors.darkInk,
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                AppStrings.byBool(
                                  ar,
                                  'Resolution status',
                                  'حالة المعالجة',
                                ),
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: isDark
                                      ? AppColors.mutedLightText
                                      : AppColors.darkInk,
                                ),
                              ),
                              Text(
                                hazard.localizedResolutionStatus(ar),
                                style: AppTextStyles.bodySmall.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: isDark
                                      ? AppColors.white
                                      : AppColors.darkInk,
                                ),
                              ),
                            ],
                          ),
                        ],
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
