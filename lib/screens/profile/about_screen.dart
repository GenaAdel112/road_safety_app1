import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';

class AboutScreen extends StatelessWidget {
  const AboutScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ar = AppStateScope.of(context).isArabicHint;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const RoadSafetyAppBar(),
            ScreenBackHeader(
              title: AppStrings.aboutRoadSafety(ar),
              titleColor: AppColors.primary,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 8, 22, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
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
                        children: [
                          Image.asset(
                            AppAssets.iconAboutInfo,
                            width: 50,
                            height: 50,
                            color: isDark ? AppColors.white : null,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            AppStrings.byBool(
                              ar,
                              'RoadSafety Mobile',
                              'تطبيق سلامة الطريق',
                            ),
                            style: AppTextStyles.cardTitle.copyWith(
                              color: isDark
                                  ? AppColors.white
                                  : AppColors.darkInk,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            AppStrings.byBool(
                              ar,
                              'Version 2.4.0',
                              'الإصدار 2.4.0',
                            ),
                            style: AppTextStyles.bodySmall.copyWith(
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? AppColors.mutedLightText
                                  : AppColors.darkInk,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            AppStrings.byBool(
                              ar,
                              'AI-powered road hazard detection and community alert platform built to help drivers spot potholes, unmarked speed bumps, and road damage earlier.',
                              'منصة ذكية لرصد مخاطر الطرق وتنبيه السائقين بالذكاء الاصطناعي وتقارير المجتمع لاكتشاف الحفر والمطبات مبكرًا.',
                            ),
                            textAlign: TextAlign.center,
                            style: AppTextStyles.bodyRegular.copyWith(
                              color: isDark
                                  ? AppColors.mutedLightText
                                  : AppColors.darkInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      AppStrings.byBool(
                        ar,
                        'Detected hazard categories',
                        'فئات المخاطر المرصودة',
                      ),
                      style: AppTextStyles.buttonText.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isDark ? AppColors.white : AppColors.darkInk,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _HazardCategoryChip(
                            icon: Icons.warning_amber_rounded,
                            iconColor: AppColors.deleteBorder,
                            label: AppStrings.byBool(ar, 'Potholes', 'حفر'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _HazardCategoryChip(
                            icon: Icons.speed_rounded,
                            iconColor: AppColors.goldMuted,
                            label:
                                AppStrings.byBool(ar, 'Speed bumps', 'مطبات'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    _HazardCategoryChip(
                      icon: Icons.traffic_rounded,
                      iconColor: AppColors.verifiedGreen,
                      label: AppStrings.byBool(
                        ar,
                        'Other hazards',
                        'مخاطر أخرى',
                      ),
                    ),
                    const SizedBox(height: 14),
                    _AboutLinkTile(
                      label: AppStrings.privacyPolicy(ar),
                      onTap: () => Navigator.pushNamed(
                        context,
                        AppRoutes.privacyPolicy,
                      ),
                    ),
                    const SizedBox(height: 8),
                    _AboutLinkTile(
                      label: AppStrings.byBool(
                        ar,
                        'Help & Support',
                        'المساعدة والدعم',
                      ),
                      onTap: () =>
                          Navigator.pushNamed(context, AppRoutes.help),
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

class _HazardCategoryChip extends StatelessWidget {
  const _HazardCategoryChip({
    required this.icon,
    required this.iconColor,
    required this.label,
  });

  final IconData icon;
  final Color iconColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      height: 50,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.white,
        borderRadius: BorderRadius.circular(AppDimensions.radiusXLCard),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderMedium,
        ),
      ),
      child: Row(
        children: [
          Icon(icon, size: 22, color: iconColor),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.bodyRegular.copyWith(
                color: isDark ? AppColors.white : AppColors.darkInk,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _AboutLinkTile extends StatelessWidget {
  const _AboutLinkTile({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDimensions.radiusXLCard),
      child: Container(
        height: 50,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: isDark ? AppColors.cardDark : AppColors.white,
          borderRadius: BorderRadius.circular(AppDimensions.radiusXLCard),
          border: Border.all(
            color: isDark ? AppColors.borderDark : AppColors.borderMedium,
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: AppTextStyles.bodyRegular.copyWith(
                color: isDark ? AppColors.white : AppColors.darkInk,
              ),
            ),
            Icon(
              Icons.chevron_right,
              color: isDark ? AppColors.white : AppColors.darkInk,
            ),
          ],
        ),
      ),
    );
  }
}

