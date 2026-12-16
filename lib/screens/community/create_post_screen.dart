import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/screens/community/create_post_gallery_sheet.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/widgets/app_asset_image.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';
import 'package:road_safety_app/widgets/photo_capture_sheet.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';

class CreatePostScreen extends StatefulWidget {
  const CreatePostScreen({super.key});

  @override
  State<CreatePostScreen> createState() => _CreatePostScreenState();
}

class _CreatePostScreenState extends State<CreatePostScreen> {
  static const List<String> _topicKeys = [
    'Pothole Alert',
    'Speed Bump',
    'Others',
  ];

  static const String _defaultEnText =
      'Watch out near the southern entrance of Corniche El Nil. Heavy water pooling is hiding a deep pothole in the right lane.';
  static const String _defaultArText =
      'انتبه بالقرب من المدخل الجنوبي لكورنيش النيل. تجمع مياه كثيف يخفي حفرة عميقة في الحارة اليمنى.';

  late final TextEditingController _textController;
  bool _initialized = false;

  String _selectedTopic = 'Pothole Alert';
  String? _selectedPhotoAsset;
  bool _isPublishing = false;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: _defaultEnText);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final ar = AppStateScope.of(context).isArabicHint;
    if (!_initialized) {
      _initialized = true;
      _textController.text = ar ? _defaultArText : _defaultEnText;
    } else if (ar && _textController.text == _defaultEnText) {
      _textController.text = _defaultArText;
    } else if (!ar && _textController.text == _defaultArText) {
      _textController.text = _defaultEnText;
    }
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  String _topicLabel(String key, bool ar) {
    if (!ar) return key;
    return switch (key) {
      'Pothole Alert' => 'تنبيه حفرة',
      'Speed Bump' => 'مطب صناعي',
      _ => 'أخرى',
    };
  }

  Future<void> _openGallery() async {
    final chosen = await CreatePostGallerySheet.show(context);
    if (chosen != null && mounted) {
      setState(() => _selectedPhotoAsset = chosen);
    }
  }

  Future<void> _openCamera() async {
    final captured = await SimulatedCameraSheet.show(context);
    if (captured != null && mounted) {
      setState(() => _selectedPhotoAsset = captured);
    }
  }

  Future<void> _publishPost() async {
    if (_isPublishing) return;
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    if (_textController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.byBool(
                ar,
                'Please enter a road update message.',
                'يرجى كتابة تحديث عن الطريق.',
              ),
            ),
          ),
        );
      return;
    }

    setState(() => _isPublishing = true);
    final ok = await appState.addCommunityPostAsync(
      topic: _selectedTopic,
      description: _textController.text,
      imageAssetPath: _selectedPhotoAsset,
    );
    if (!mounted) return;
    setState(() => _isPublishing = false);
    if (ok) {
      Navigator.pushReplacementNamed(context, AppRoutes.postSubmitted);
    } else {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.accentRed,
            content: Text(
              AppStrings.byBool(
                ar,
                'Failed to publish post to database. Please try again.',
                'فشل نشر المنشور في قاعدة البيانات. حاول مرة أخرى.',
              ),
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ar = AppStateScope.of(context).isArabicHint;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const RoadSafetyAppBar(),
            ScreenBackHeader(
              title: AppStrings.createPost(ar),
              titleColor: AppColors.titleGold,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(22, 6, 22, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.topic(ar),
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isDark ? AppColors.white : AppColors.darkInk,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: _topicKeys.map((key) {
                          final isSelected = _selectedTopic == key;
                          return Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: _CreatePostTopicPill(
                              label: _topicLabel(key, ar),
                              isSelected: isSelected,
                              onTap: () => setState(() => _selectedTopic = key),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                    const SizedBox(height: 22),
                    Text(
                      AppStrings.shareRoadUpdate(ar),
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w600,
                        color: isDark ? AppColors.white : AppColors.darkInk,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.cardDark : AppColors.white,
                        borderRadius: BorderRadius.circular(
                          AppDimensions.radiusXLCard,
                        ),
                        border: Border.all(
                          color: isDark
                              ? AppColors.borderDark
                              : AppColors.borderMedium,
                          width: 1.2,
                        ),
                      ),
                      child: TextField(
                        controller: _textController,
                        maxLines: 4,
                        textDirection:
                            ar ? TextDirection.rtl : TextDirection.ltr,
                        textAlign: TextAlign.start,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: isDark ? AppColors.white : AppColors.darkInk,
                        ),
                        decoration: InputDecoration(
                          hintText: AppStrings.shareRoadUpdate(ar),
                          hintStyle: AppTextStyles.bodySmall,
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          contentPadding: const EdgeInsets.all(16),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _CreatePostOptionTile(
                      icon: Icons.add_photo_alternate_outlined,
                      label: AppStrings.addPhotoGallery(ar),
                      onTap: _openGallery,
                    ),
                    const SizedBox(height: 12),
                    _CreatePostOptionTile(
                      icon: Icons.photo_camera_outlined,
                      label: AppStrings.openCamera(ar),
                      onTap: _openCamera,
                    ),
                    if (_selectedPhotoAsset != null) ...[
                      const SizedBox(height: 14),
                      Stack(
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: AppAssetImage(
                              assetPath: _selectedPhotoAsset!,
                              width: double.infinity,
                              fit: BoxFit.fitWidth,
                            ),
                          ),
                          Positioned(
                            top: 6,
                            right: 6,
                            child: CircleAvatar(
                              radius: 14,
                              backgroundColor: AppColors.secondary,
                              child: IconButton(
                                padding: EdgeInsets.zero,
                                iconSize: 16,
                                onPressed: () =>
                                    setState(() => _selectedPhotoAsset = null),
                                icon: const Icon(
                                  Icons.close,
                                  color: AppColors.white,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                    const SizedBox(height: 36),
                    AppButton(
                      label: AppStrings.publishPost(ar),
                      variant: AppButtonVariant.blackPill,
                      onPressed: _publishPost,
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

class _CreatePostTopicPill extends StatelessWidget {
  const _CreatePostTopicPill({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? AppColors.accentYellow
              : (isDark ? AppColors.cardDark : AppColors.white),
          borderRadius: BorderRadius.circular(999),
          border: isSelected
              ? null
              : Border.all(
                  color: isDark ? AppColors.borderDark : AppColors.borderMedium,
                  width: 1,
                ),
        ),
        child: Text(
          label,
          style: AppTextStyles.buttonText.copyWith(
            fontSize: 14,
            color: isSelected
                ? AppColors.darkInk
                : (isDark ? AppColors.white : AppColors.darkInk),
          ),
        ),
      ),
    );
  }
}

class _CreatePostOptionTile extends StatelessWidget {
  const _CreatePostOptionTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppDimensions.radiusXLCard),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: isDark ? AppColors.cardDark : AppColors.white,
          borderRadius: BorderRadius.circular(AppDimensions.radiusXLCard),
          border: Border.all(
            color: isDark ? AppColors.borderDark : AppColors.borderMedium,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: const BoxDecoration(
                color: AppColors.softYellowCircle,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 18, color: AppColors.darkInk),
            ),
            const SizedBox(width: 12),
            Text(
              label,
              style: AppTextStyles.bodySmall.copyWith(
                fontWeight: FontWeight.w600,
                color: isDark ? AppColors.white : AppColors.darkInk,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
