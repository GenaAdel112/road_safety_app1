import 'package:flutter/material.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/models/hazard_model.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';
import 'package:road_safety_app/widgets/hazard_pin_widget.dart';

class MapHazardDetailsSheet extends StatelessWidget {
  const MapHazardDetailsSheet({
    super.key,
    required this.hazard,
  });

  final HazardModel hazard;

  static Future<void> show(
    BuildContext context, {
    required HazardModel hazard,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => MapHazardDetailsSheet(hazard: hazard),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final currentHazard = appState.hazards.firstWhere(
      (h) => h.id == hazard.id,
      orElse: () => hazard,
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Center(
            child: Container(
              width: 72,
              height: 4,
              decoration: BoxDecoration(
                color: AppColors.borderSubtle,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              HazardPinWidget(
                isHighSeverity: currentHazard.isHighSeverity,
                size: 32,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      currentHazard.localizedSeverity(ar),
                      style: AppTextStyles.caption.copyWith(
                        fontWeight: FontWeight.w600,
                        color: currentHazard.isHighSeverity
                            ? AppColors.dangerText
                            : AppColors.goldMuted,
                      ),
                    ),
                    Text(
                      currentHazard.localizedType(ar),
                      style: AppTextStyles.screenHeader.copyWith(
                        color: isDark ? AppColors.white : AppColors.darkInk,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                currentHazard.localizedDistance(ar),
                style: AppTextStyles.buttonText.copyWith(
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.white : AppColors.darkInk,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            currentHazard.localizedLocation(ar),
            style: AppTextStyles.bodyRegular.copyWith(
              color: isDark ? AppColors.mutedLightText : AppColors.mutedSlate,
            ),
          ),
          const SizedBox(height: 10),
          ConfidenceProgressBar(
            percent: currentHazard.confidencePercent,
            verificationLabel: currentHazard.modelName != null &&
                    currentHazard.modelName!.isNotEmpty
                ? '≈  ${currentHazard.modelName} · ${currentHazard.localizedVerificationSource(ar)}'
                : '≈  ${currentHazard.localizedVerificationSource(ar)}',
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  label: AppStrings.viewCommunity(ar),
                  height: 36,
                  borderRadius: 14,
                  variant: AppButtonVariant.yellowSolid,
                  onPressed: () {
                    Navigator.pop(context);
                    appState.setTabIndex(0);
                  },
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SizedBox(
                  height: 36,
                  child: Material(
                    color: currentHazard.isConfirmed
                        ? AppColors.confirmedMintBg
                        : AppColors.otpGreyBg,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      onTap: () {
                        appState.toggleConfirmHazard(currentHazard.id);
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              content: Text(
                                currentHazard.isConfirmed
                                    ? AppStrings.byBool(
                                        ar,
                                        'Confirmation removed',
                                        'تم إلغاء التأكيد',
                                      )
                                    : AppStrings.byBool(
                                        ar,
                                        'Hazard confirmed — thank you!',
                                        'تم تأكيد الخطر — شكرًا لك!',
                                      ),
                              ),
                            ),
                          );
                      },
                      borderRadius: BorderRadius.circular(14),
                      child: Center(
                        child: Text(
                          currentHazard.isConfirmed
                              ? AppStrings.confirmed(ar)
                              : AppStrings.confirm(ar),
                          style: AppTextStyles.buttonText.copyWith(
                            color: currentHazard.isConfirmed
                                ? AppColors.verifiedGreen
                                : AppColors.darkInk,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
