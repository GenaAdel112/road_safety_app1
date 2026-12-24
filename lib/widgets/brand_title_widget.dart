import 'package:flutter/material.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';

/// Centered "Road Safety" hero title matching Splash Screen2 & Welcome Screen.
class BrandHeroTitle extends StatelessWidget {
  const BrandHeroTitle({
    super.key,
    required this.roadColor,
    required this.safetyColor,
    this.outlineRoad = false,
  });

  final Color roadColor;
  final Color safetyColor;
  final bool outlineRoad;

  @override
  Widget build(BuildContext context) {
    final ar = AppStateScope.of(context).isArabicHint;
    final roadLabel = AppStrings.road(ar);
    final safetyLabel = AppStrings.safety(ar);

    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (outlineRoad)
            Stack(
              children: [
                Text(
                  roadLabel,
                  style: AppTextStyles.brandHero.copyWith(
                    foreground: Paint()
                      ..style = PaintingStyle.stroke
                      ..strokeWidth = 2.4
                      ..color = AppColors.secondary,
                  ),
                ),
                Text(
                  roadLabel,
                  style: AppTextStyles.brandHero.copyWith(color: roadColor),
                ),
              ],
            )
          else
            Text(
              roadLabel,
              style: AppTextStyles.brandHero.copyWith(color: roadColor),
            ),
          Text(
            safetyLabel,
            style: AppTextStyles.brandHero.copyWith(color: safetyColor),
          ),
        ],
      ),
    );
  }
}


