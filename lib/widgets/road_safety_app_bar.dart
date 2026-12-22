import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/utils/app_feedback.dart';

/// Top bar matching the Figma "Title / Large" header across main & detail pages.
class RoadSafetyAppBar extends StatelessWidget {
  const RoadSafetyAppBar({
    super.key,
    this.showNotificationBell = true,
  });

  final bool showNotificationBell;

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currentRoute = ModalRoute.of(context)?.settings.name;

    return Container(
      height: AppDimensions.appBarHeight,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.white,
        border: Border(
          bottom: BorderSide(
            color: isDark ? AppColors.borderDark : AppColors.borderLight,
            width: 0.6,
          ),
        ),
      ),
      child: Row(
        children: [
          InkWell(
            onTap: () {
              if (currentRoute != AppRoutes.about) {
                Navigator.pushNamed(context, AppRoutes.about);
              }
            },
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
              child: RichText(
                text: TextSpan(
                  style: AppTextStyles.appBarBrand,
                  children: [
                    TextSpan(
                      text: AppStrings.road(ar),
                      style: const TextStyle(color: AppColors.titleGold),
                    ),
                    TextSpan(
                      text: AppStrings.safety(ar),
                      style: TextStyle(
                        color: isDark ? AppColors.white : AppColors.secondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const Spacer(),
          IconButton(
            tooltip: AppStrings.byBool(
              ar,
              'Switch to Arabic',
              'التبديل إلى الإنجليزية',
            ),
            onPressed: () {
              appState.toggleLanguageHint();
              AppFeedback.showInfo(
                context,
                appState.isArabicHint
                    ? 'تم تحويل لغة التطبيق إلى العربية'
                    : 'App language switched to English',
                duration: const Duration(seconds: 2),
              );
            },
            icon: Image.asset(
              AppAssets.iconTranslate,
              width: 20,
              height: 20,
              color: isDark ? AppColors.white : null,
            ),
          ),
          IconButton(
            tooltip: isDark
                ? AppStrings.byBool(ar, 'Switch to Light Mode', 'الوضع الفاتح')
                : AppStrings.byBool(ar, 'Switch to Dark Mode', 'الوضع الداكن'),
            onPressed: appState.toggleThemeMode,
            icon: Image.asset(
              AppAssets.iconTheme,
              width: 20,
              height: 20,
              color: isDark ? AppColors.primary : null,
            ),
          ),
          if (showNotificationBell)
            InkWell(
              onTap: () {
                if (currentRoute != AppRoutes.notifications) {
                  Navigator.pushNamed(context, AppRoutes.notifications);
                }
              },
              borderRadius: BorderRadius.circular(20),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Container(
                      width: 26,
                      height: 26,
                      decoration: BoxDecoration(
                        color: isDark
                            ? AppColors.borderDark
                            : AppColors.borderSubtle,
                        shape: BoxShape.circle,
                      ),
                      padding: const EdgeInsets.all(4),
                      child: Image.asset(
                        AppAssets.iconBell,
                        color: isDark ? AppColors.white : null,
                      ),
                    ),
                    if (appState.unreadNotificationsCount > 0)
                      Positioned(
                        right: -1,
                        top: -1,
                        child: Container(
                          width: 8,
                          height: 8,
                          decoration: const BoxDecoration(
                            color: AppColors.external,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Reusable sub-screen header with a back chevron and centered gold title.
class ScreenBackHeader extends StatelessWidget {
  const ScreenBackHeader({
    super.key,
    required this.title,
    this.onBack,
    this.titleColor = AppColors.titleGold,
    this.backIconColor,
    this.horizontalPadding = 16,
  });

  final String title;
  final VoidCallback? onBack;
  final Color titleColor;
  final Color? backIconColor;
  final double horizontalPadding;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        horizontalPadding,
        10,
        horizontalPadding,
        8,
      ),
      child: SizedBox(
        height: 40,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: IconButton(
                onPressed: onBack ?? () => Navigator.maybePop(context),
                icon: Icon(
                  Icons.chevron_left,
                  size: 28,
                  color: backIconColor ??
                      (isDark ? AppColors.white : AppColors.secondary),
                ),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 36, minHeight: 36),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 44),
              child: Text(
                title,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.screenHeader.copyWith(color: titleColor),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
