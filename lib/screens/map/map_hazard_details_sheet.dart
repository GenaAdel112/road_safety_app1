import 'package:flutter/material.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/models/community_post_model.dart';
import 'package:road_safety_app/models/hazard_model.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/screens/map/live_detection_result_screen.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/utils/app_feedback.dart';
import 'package:road_safety_app/widgets/app_asset_image.dart';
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

  CommunityPostModel? _findMatchingPost(
    AppState appState,
    HazardModel currentHazard,
  ) {
    if (currentHazard.postId != null && currentHazard.postId!.isNotEmpty) {
      final exactByPostId = appState.posts
          .where((p) => p.id == currentHazard.postId)
          .firstOrNull;
      if (exactByPostId != null) return exactByPostId;
    }
    final exactByHazardId = appState.posts
        .where((p) => p.hazardId == currentHazard.id)
        .firstOrNull;
    if (exactByHazardId != null) return exactByHazardId;

    // Fallback: match by coordinates or same location & type
    return appState.posts.where((p) {
      if (p.latitude != null && p.longitude != null) {
        final dLat = (p.latitude! - currentHazard.latitude).abs();
        final dLng = (p.longitude! - currentHazard.longitude).abs();
        if (dLat < 0.001 && dLng < 0.001) return true;
      }
      final sameLoc = p.location.toLowerCase() ==
          currentHazard.location.toLowerCase();
      final sameTag = p.tag.toLowerCase().contains(
            currentHazard.type.toLowerCase().split(' ').first,
          );
      return sameLoc && sameTag;
    }).firstOrNull;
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
    final matchingPost = _findMatchingPost(appState, currentHazard);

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
          InkWell(
            onTap: () {
              Navigator.pop(context);
              Navigator.pushNamed(
                context,
                AppRoutes.liveDetection,
                arguments: DetectionDetailsArgs(
                  hazard: currentHazard,
                  post: matchingPost,
                ),
              );
            },
            borderRadius: BorderRadius.circular(12),
            child: Row(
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
                        '${currentHazard.localizedSeverity(ar)} · ${currentHazard.localizedResolutionStatus(ar)}',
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
                if (currentHazard.imageAssetPath != null &&
                    currentHazard.imageAssetPath!.trim().isNotEmpty) ...[
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: AppAssetImage(
                      assetPath: currentHazard.imageAssetPath!,
                      width: 48,
                      height: 48,
                      fit: BoxFit.cover,
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Text(
                  currentHazard.localizedDistance(ar),
                  style: AppTextStyles.buttonText.copyWith(
                    fontWeight: FontWeight.w700,
                    color: isDark ? AppColors.white : AppColors.darkInk,
                  ),
                ),
              ],
            ),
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
          const SizedBox(height: 14),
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
                    if (matchingPost != null) {
                      appState.focusCommunityPost(matchingPost.id);
                    } else {
                      appState.setTabIndex(0);
                      AppFeedback.showInfo(
                        context,
                        AppStrings.byBool(
                          ar,
                          'Showing community updates for ${currentHazard.localizedType(ar)}.',
                          'عرض تحديثات المجتمع لهذا الخطر.',
                        ),
                      );
                    }
                    Navigator.pushNamedAndRemoveUntil(
                      context,
                      AppRoutes.mainShell,
                      (_) => false,
                      arguments: 0,
                    );
                  },
                ),
              ),
              const SizedBox(width: 10),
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
                        final wasConfirmed = currentHazard.isConfirmed;
                        appState.toggleConfirmHazard(currentHazard.id);
                        AppFeedback.showSuccess(
                          context,
                          wasConfirmed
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
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            height: 34,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pushNamed(
                  context,
                  AppRoutes.liveDetection,
                  arguments: DetectionDetailsArgs(
                    hazard: currentHazard,
                    post: matchingPost,
                  ),
                );
              },
              icon: const Icon(Icons.zoom_in_rounded, size: 16),
              label: Text(
                AppStrings.byBool(
                  ar,
                  'View Hazard & Photo Details',
                  'عرض تفاصيل وصورة الخطر',
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

