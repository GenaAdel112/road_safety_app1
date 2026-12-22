import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';

class PostSubmittedScreen extends StatelessWidget {
  const PostSubmittedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const RoadSafetyAppBar(),
            ScreenBackHeader(
              title: AppStrings.postSubmitted(ar),
              titleColor: AppColors.primary,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: Column(
                  children: [
                    Container(
                      width: 78,
                      height: 78,
                      decoration: const BoxDecoration(
                        color: AppColors.submittedGreenBg,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.check_circle_outline_rounded,
                        size: 38,
                        color: AppColors.darkInk,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppStrings.hazardRecordCreated(ar),
                      style: AppTextStyles.sectionTitle.copyWith(
                        color: isDark ? AppColors.white : AppColors.darkInk,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      AppStrings.byBool(
                        ar,
                        'Thank you for helping keep nearby drivers safe. Your submission is pending approval and will be verified shortly.',
                        'شكرًا لمساعدتك في الحفاظ على سلامة السائقين. بلاغك بانتظار الموافقة وسيتم التحقق منه قريبًا.',
                      ),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodyRegular.copyWith(
                        color: isDark
                            ? AppColors.mutedLightText
                            : AppColors.darkInk,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(16),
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
                          _SummaryRow(
                            label: AppStrings.byBool(ar, 'Record ID', 'رقم السجل'),
                            value: appState.lastSubmittedRecordId,
                            bold: true,
                          ),
                          const Divider(height: 20),
                          _SummaryRow(
                            label: AppStrings.byBool(ar, 'Hazard type', 'نوع الخطر'),
                            value: AppStrings.hazardType(
                              ar,
                              appState.lastSubmittedType,
                            ),
                            bold: true,
                          ),
                          const SizedBox(height: 12),
                          _SummaryRow(
                            label: AppStrings.byBool(ar, 'Location', 'الموقع'),
                            value: AppStrings.locationLabel(
                              ar,
                              appState.lastSubmittedLocation,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                AppStrings.byBool(
                                  ar,
                                  'Resolution status',
                                  'حالة المعالجة',
                                ),
                                style: AppTextStyles.bodyRegular.copyWith(
                                  color: isDark
                                      ? AppColors.mutedLightText
                                      : AppColors.darkInk,
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: AppColors.softYellowPill,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  AppStrings.byBool(
                                    ar,
                                    'Pending review',
                                    'قيد المراجعة',
                                  ),
                                  style: AppTextStyles.caption.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.darkInk,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 84),
                    AppButton(
                      label: AppStrings.returnToMap(ar),
                      variant: AppButtonVariant.blackPill,
                      onPressed: () {
                        appState.setTabIndex(1);
                        Navigator.pushNamedAndRemoveUntil(
                          context,
                          AppRoutes.mainShell,
                          (_) => false,
                          arguments: 1,
                        );
                      },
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

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({
    required this.label,
    required this.value,
    this.bold = false,
  });

  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? AppColors.white : AppColors.darkInk;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: AppTextStyles.bodyRegular.copyWith(
            fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
            color: textColor,
          ),
        ),
        const SizedBox(width: 12),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: AppTextStyles.bodyRegular.copyWith(
              fontWeight: bold ? FontWeight.w600 : FontWeight.w400,
              color: textColor,
            ),
          ),
        ),
      ],
    );
  }
}
