import 'package:flutter/material.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/widgets/app_asset_image.dart';
import 'package:road_safety_app/widgets/setting_switch_tile.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _confirmLogout(BuildContext context, bool ar) async {
    final shouldLogout = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(AppStrings.logout(ar)),
        content: Text(
          AppStrings.byBool(
            ar,
            'Are you sure you want to log out of RoadSafety?',
            'هل أنت متأكد من تسجيل الخروج من سلامة الطريق؟',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppStrings.byBool(ar, 'Cancel', 'إلغاء')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              AppStrings.logout(ar),
              style: const TextStyle(color: AppColors.logoutRed),
            ),
          ),
        ],
      ),
    );

    if (shouldLogout == true && context.mounted) {
      AppStateScope.of(context).resetForLogout();
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.welcome,
        (_) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 16, 22, 24),
      child: Column(
        children: [
          Text(
            AppStrings.myProfile(ar),
            style: AppTextStyles.screenHeader.copyWith(
              color: AppColors.titleGold,
            ),
          ),
          const SizedBox(height: 16),
          ProfileAvatarWidget(
            avatarAssetPath: appState.user.avatarAssetPath,
            size: 106,
            showEditBadge: true,
            onTap: () =>
                Navigator.pushNamed(context, AppRoutes.editProfilePhoto),
          ),
          const SizedBox(height: 14),
          Text(
            appState.user.fullName == 'Your Name' && ar
                ? 'اسمك'
                : appState.user.fullName,
            style: AppTextStyles.screenHeader.copyWith(
              color: isDark ? AppColors.white : AppColors.secondary,
            ),
          ),
          const SizedBox(height: 22),
          ProfileMenuTile(
            icon: Icons.person_outline_rounded,
            label: AppStrings.editProfile(ar),
            onTap: () => Navigator.pushNamed(context, AppRoutes.editProfile),
          ),
          const SizedBox(height: 12),
          ProfileMenuTile(
            icon: Icons.favorite_border_rounded,
            label: AppStrings.favorites(ar),
            onTap: () => Navigator.pushNamed(context, AppRoutes.favorites),
          ),
          const SizedBox(height: 12),
          ProfileMenuTile(
            icon: Icons.lock_outline_rounded,
            label: AppStrings.privacyPolicy(ar),
            onTap: () => Navigator.pushNamed(context, AppRoutes.privacyPolicy),
          ),
          const SizedBox(height: 12),
          ProfileMenuTile(
            icon: Icons.settings_outlined,
            label: AppStrings.settings(ar),
            onTap: () => Navigator.pushNamed(context, AppRoutes.settings),
          ),
          const SizedBox(height: 12),
          ProfileMenuTile(
            icon: Icons.help_outline_rounded,
            label: AppStrings.help(ar),
            onTap: () => Navigator.pushNamed(context, AppRoutes.help),
          ),
          const SizedBox(height: 12),
          ProfileMenuTile(
            icon: Icons.logout_rounded,
            label: AppStrings.logout(ar),
            isDestructive: true,
            onTap: () => _confirmLogout(context, ar),
          ),
        ],
      ),
    );
  }
}

