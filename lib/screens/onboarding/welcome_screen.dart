import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';
import 'package:road_safety_app/widgets/brand_title_widget.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ar = AppStateScope.of(context).isArabicHint;

    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Hero(
                  tag: 'road_safety_logo',
                  child: Image.asset(
                    AppAssets.logoWhiteBg,
                    width: 212,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 14),
                BrandHeroTitle(
                  roadColor: AppColors.primary,
                  safetyColor: isDark ? AppColors.white : AppColors.secondary,
                  outlineRoad: true,
                ),
                const SizedBox(height: 110),
                AppButton(
                  label: AppStrings.login(ar),
                  width: 210,
                  variant: AppButtonVariant.blackPill,
                  onPressed: () =>
                      Navigator.pushNamed(context, AppRoutes.login),
                ),
                const SizedBox(height: 24),
                AppButton(
                  label: AppStrings.signUp(ar),
                  width: 210,
                  variant: AppButtonVariant.yellowTintPill,
                  onPressed: () =>
                      Navigator.pushNamed(context, AppRoutes.signUp),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

