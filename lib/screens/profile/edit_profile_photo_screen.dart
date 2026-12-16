import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/screens/community/create_post_gallery_sheet.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/widgets/app_asset_image.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';
import 'package:road_safety_app/widgets/photo_capture_sheet.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';

class EditProfilePhotoScreen extends StatefulWidget {
  const EditProfilePhotoScreen({super.key});

  @override
  State<EditProfilePhotoScreen> createState() => _EditProfilePhotoScreenState();
}

class _EditProfilePhotoScreenState extends State<EditProfilePhotoScreen> {
  String? _draftAvatarPath;
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      _draftAvatarPath = AppStateScope.of(context).user.avatarAssetPath;
    }
  }

  Future<void> _takePhoto() async {
    final captured = await SimulatedCameraSheet.show(context);
    if (captured != null && mounted) {
      setState(() => _draftAvatarPath = captured);
    }
  }

  Future<void> _chooseFromLibrary() async {
    final chosen = await CreatePostGallerySheet.show(context);
    if (chosen != null && mounted) {
      setState(() => _draftAvatarPath = chosen);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const RoadSafetyAppBar(),
            ScreenBackHeader(
              title: AppStrings.profilePhoto(ar),
              titleColor: AppColors.primary,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(26, 8, 26, 24),
                child: Column(
                  children: [
                    ProfileAvatarWidget(
                      avatarAssetPath: _draftAvatarPath,
                      size: 108,
                    ),
                    const SizedBox(height: 56),
                    _PhotoActionCard(
                      iconAssetPath: AppAssets.iconPhotoCamera,
                      title: AppStrings.byBool(ar, 'Take Photo', 'التقاط صورة'),
                      subtitle:
                          AppStrings.byBool(ar, 'Opens Camera', 'يفتح الكاميرا'),
                      onTap: _takePhoto,
                    ),
                    const SizedBox(height: 16),
                    _PhotoActionCard(
                      iconAssetPath: AppAssets.iconPhotoLibrary,
                      title: AppStrings.byBool(
                        ar,
                        'Choose from Library',
                        'اختيار من المعرض',
                      ),
                      subtitle:
                          AppStrings.byBool(ar, 'Opens Gallery', 'يفتح المعرض'),
                      onTap: _chooseFromLibrary,
                    ),
                    const SizedBox(height: 16),
                    _PhotoActionCard(
                      iconAssetPath: AppAssets.iconPhotoTrash,
                      title: AppStrings.byBool(
                        ar,
                        'Remove Current Photo',
                        'إزالة الصورة الحالية',
                      ),
                      subtitle: AppStrings.byBool(
                        ar,
                        'Resets to default',
                        'إعادة للصورة الافتراضية',
                      ),
                      onTap: () {
                        setState(() => _draftAvatarPath = null);
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              content: Text(
                                AppStrings.byBool(
                                  ar,
                                  'Photo reset to default avatar.',
                                  'تمت إعادة الصورة الافتراضية.',
                                ),
                              ),
                            ),
                          );
                      },
                    ),
                    const SizedBox(height: 54),
                    AppButton(
                      label: AppStrings.byBool(
                        ar,
                        'Save Changes',
                        'حفظ التغييرات',
                      ),
                      width: 210,
                      onPressed: () async {
                        final ok = await appState
                            .updateProfilePhotoAsync(_draftAvatarPath);
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context)
                          ..hideCurrentSnackBar()
                          ..showSnackBar(
                            SnackBar(
                              backgroundColor: ok
                                  ? AppColors.verifiedGreen
                                  : AppColors.accentRed,
                              content: Text(
                                ok
                                    ? AppStrings.byBool(
                                        ar,
                                        'Profile photo saved!',
                                        'تم حفظ الصورة الشخصية!',
                                      )
                                    : AppStrings.byBool(
                                        ar,
                                        'Failed to save profile photo.',
                                        'فشل حفظ الصورة الشخصية.',
                                      ),
                              ),
                            ),
                          );
                        if (ok) Navigator.pop(context);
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

class _PhotoActionCard extends StatelessWidget {
  const _PhotoActionCard({
    required this.iconAssetPath,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String iconAssetPath;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDimensions.radiusCard),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.cardDark : AppColors.white,
          borderRadius: BorderRadius.circular(AppDimensions.radiusCard),
          border: Border.all(
            color: isDark ? AppColors.borderDark : AppColors.borderMedium,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: AppColors.softYellowCircle,
                shape: BoxShape.circle,
              ),
              padding: const EdgeInsets.all(10),
              child: Image.asset(iconAssetPath),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTextStyles.bodyMedium.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isDark ? AppColors.white : AppColors.darkInk,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: AppTextStyles.bodySmall),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
