import 'package:flutter/material.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/models/community_post_model.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/screens/community/community_share_sheet.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/utils/media_picker_helper.dart';
import 'package:road_safety_app/widgets/app_asset_image.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';
import 'package:road_safety_app/widgets/community_post_card.dart';


class CommunityScreen extends StatefulWidget {
  const CommunityScreen({super.key});

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  static const List<String> _filterKeys = [
    'near_me',
    'potholes',
    'ai_verified',
    'all',
  ];

  final _searchController = TextEditingController();
  String _selectedFilterKey = 'near_me';
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _filterLabel(String key, bool ar) {
    return switch (key) {
      'near_me' => AppStrings.byBool(ar, 'Near me', 'بالقرب مني'),
      'potholes' => AppStrings.byBool(ar, 'Potholes', 'حفر'),
      'ai_verified' => AppStrings.byBool(ar, 'AI verified', 'موثق بالذكاء'),
      _ => AppStrings.byBool(ar, 'All', 'الكل'),
    };
  }

  List<CommunityPostModel> _filterPosts(List<CommunityPostModel> all) {
    return all.where((post) {
      final matchesFilter = switch (_selectedFilterKey) {
        'potholes' => post.tag.toLowerCase().contains('pothole'),
        'ai_verified' => post.isAiVerified || post.tag == 'AI verified',
        _ => true,
      };
      if (!matchesFilter) return false;
      if (_searchQuery.trim().isEmpty) return true;
      final q = _searchQuery.toLowerCase();
      return post.description.toLowerCase().contains(q) ||
          (post.descriptionAr?.toLowerCase().contains(q) ?? false) ||
          post.location.toLowerCase().contains(q) ||
          (post.locationAr?.toLowerCase().contains(q) ?? false) ||
          post.authorName.toLowerCase().contains(q) ||
          (post.authorNameAr?.toLowerCase().contains(q) ?? false) ||
          post.tag.toLowerCase().contains(q) ||
          (post.tagAr?.toLowerCase().contains(q) ?? false);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final posts = _filterPosts(appState.posts);

    return Container(
      color: isDark ? AppColors.scaffoldDark : AppColors.communitySurface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            AppStrings.nearbyUpdates(ar),
                            style: AppTextStyles.eyebrow,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppStrings.navCommunity(ar),
                            style: AppTextStyles.pageTitle.copyWith(
                              color: isDark
                                  ? AppColors.white
                                  : AppColors.darkInk,
                            ),
                          ),
                        ],
                      ),
                    ),
                    AppButton(
                      label: AppStrings.postButton(ar),
                      width: 84,
                      height: 36,
                      borderRadius: 14,
                      variant: AppButtonVariant.yellowSolid,
                      onPressed: () =>
                          Navigator.pushNamed(context, AppRoutes.createPost),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  decoration: BoxDecoration(
                    color: isDark ? AppColors.cardDark : AppColors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark
                          ? AppColors.borderDark
                          : AppColors.borderInput,
                      width: 1.2,
                    ),
                  ),
                  child: TextField(
                    controller: _searchController,
                    textDirection: ar ? TextDirection.rtl : TextDirection.ltr,
                    textAlign: TextAlign.start,
                    onChanged: (v) => setState(() => _searchQuery = v),
                    style: AppTextStyles.bodyRegular.copyWith(
                      color: isDark ? AppColors.white : AppColors.darkInk,
                    ),
                    decoration: InputDecoration(
                      hintText: AppStrings.searchHazards(ar),
                      hintStyle: AppTextStyles.buttonText.copyWith(
                        color: AppColors.mutedSlate,
                        fontWeight: FontWeight.w400,
                      ),
                      prefixIcon: const Icon(
                        Icons.search_rounded,
                        size: 20,
                        color: AppColors.mutedSlate,
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                              icon: const Icon(Icons.close, size: 18),
                            )
                          : null,
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  height: 34,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: _filterKeys.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (context, index) {
                      final key = _filterKeys[index];
                      return AppFilterChip(
                        label: _filterLabel(key, ar),
                        isSelected: _selectedFilterKey == key,
                        onTap: () => setState(() => _selectedFilterKey = key),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () => appState.refreshCommunityFeed(),
              child: posts.isEmpty
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(
                          height: MediaQuery.of(context).size.height * 0.45,
                          child: Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (appState.isSyncing)
                                    const CircularProgressIndicator()
                                  else
                                    const Icon(
                                      Icons.forum_outlined,
                                      size: 46,
                                      color: AppColors.mutedSlate,
                                    ),
                                  const SizedBox(height: 10),
                                  Text(
                                    appState.isSyncing
                                        ? AppStrings.byBool(
                                            ar,
                                            'Loading posts from MongoDB...',
                                            'جاري تحميل المنشورات من قاعدة البيانات...',
                                          )
                                        : (_searchQuery.trim().isNotEmpty
                                            ? AppStrings.byBool(
                                                ar,
                                                'No matching community updates',
                                                'لا توجد تحديثات مطابقة',
                                              )
                                            : AppStrings.byBool(
                                                ar,
                                                'No community posts yet',
                                                'لا توجد منشورات بعد',
                                              )),
                                    style: AppTextStyles.cardTitle.copyWith(
                                      color: isDark
                                          ? AppColors.white
                                          : AppColors.darkInk,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    appState.lastSyncError != null
                                        ? AppStrings.byBool(
                                            ar,
                                            'Pull down to retry connecting to MongoDB.',
                                            'اسحب للأسفل لإعادة الاتصال بقاعدة البيانات.',
                                          )
                                        : AppStrings.byBool(
                                            ar,
                                            'Be the first to share a road update or pull to refresh.',
                                            'كن أول من يشارك تحديثًا للطريق أو اسحب للتحديث.',
                                          ),
                                    textAlign: TextAlign.center,
                                    style: AppTextStyles.bodySmall,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  : ListView.separated(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                      itemCount: posts.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final post = posts[index];
                        final isMine = !appState.isAuthenticated ||
                            (appState.user.id.isNotEmpty &&
                                post.authorId == appState.user.id);
                        return CommunityPostCard(
                          post: post,
                          onLikeTap: () async {
                            final ok =
                                await appState.toggleLikePostAsync(post.id);
                            if (!ok && context.mounted) {
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    backgroundColor: AppColors.accentRed,
                                    content: Text(
                                      ar
                                          ? 'تعذر حفظ الإعجاب في قاعدة البيانات'
                                          : 'Failed to save like to database',
                                    ),
                                  ),
                                );
                            }
                          },
                          onApproveTap: () async {
                            final ok =
                                await appState.toggleApprovePostAsync(post.id);
                            if (!ok && context.mounted) {
                              ScaffoldMessenger.of(context)
                                ..hideCurrentSnackBar()
                                ..showSnackBar(
                                  SnackBar(
                                    backgroundColor: AppColors.accentRed,
                                    content: Text(
                                      ar
                                          ? 'تعذر حفظ التقييم في قاعدة البيانات'
                                          : 'Failed to save score reaction',
                                    ),
                                  ),
                                );
                            }
                          },
                          onShareTap: () => CommunityShareSheet.show(
                            context,
                            postId: post.id,
                            postDescription: ar
                                ? (post.descriptionAr ?? post.description)
                                : post.description,
                          ),
                          onImageTap: () => Navigator.pushNamed(
                            context,
                            AppRoutes.liveDetection,
                          ),
                          onEditTap: !isMine
                              ? null
                              : () async {
                                  final controller = TextEditingController(
                                      text: post.description);
                                  final locController = TextEditingController(
                                      text: post.location);
                                  String selectedTag = post.tag;
                                  String? pickedImage = post.imageAssetPath;
                                  bool clearImage = false;
                                  final saved = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => StatefulBuilder(
                                      builder: (ctx, setDialogState) =>
                                          AlertDialog(
                                        title: Text(ar
                                            ? 'تعديل المنشور'
                                            : 'Edit Post'),
                                        content: SingleChildScrollView(
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              DropdownButtonFormField<String>(
                                                initialValue: const [
                                                  'Pothole',
                                                  'Speed bump',
                                                  'Others',
                                                ].contains(selectedTag)
                                                    ? selectedTag
                                                    : 'Others',
                                                decoration: InputDecoration(
                                                  labelText: ar
                                                      ? 'نوع الخطر'
                                                      : 'Hazard Type',
                                                ),
                                                items: const [
                                                  DropdownMenuItem(
                                                    value: 'Pothole',
                                                    child: Text('Pothole'),
                                                  ),
                                                  DropdownMenuItem(
                                                    value: 'Speed bump',
                                                    child: Text('Speed bump'),
                                                  ),
                                                  DropdownMenuItem(
                                                    value: 'Others',
                                                    child: Text('Others'),
                                                  ),
                                                ],
                                                onChanged: (v) {
                                                  if (v != null) {
                                                    setDialogState(
                                                        () => selectedTag = v);
                                                  }
                                                },
                                              ),
                                              const SizedBox(height: 10),
                                              TextField(
                                                controller: locController,
                                                decoration: InputDecoration(
                                                  labelText: ar
                                                      ? 'الموقع'
                                                      : 'Location',
                                                ),
                                              ),
                                              const SizedBox(height: 10),
                                              TextField(
                                                controller: controller,
                                                maxLines: 3,
                                                decoration: InputDecoration(
                                                  labelText: ar
                                                      ? 'التفاصيل'
                                                      : 'Description',
                                                  hintText: ar
                                                      ? 'اكتب التحديث الجديد...'
                                                      : 'Enter updated post text...',
                                                ),
                                              ),
                                              const SizedBox(height: 10),
                                              if (!clearImage &&
                                                  pickedImage != null &&
                                                  pickedImage!.isNotEmpty)
                                                Stack(
                                                  children: [
                                                    ClipRRect(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8),
                                                      child: AppAssetImage(
                                                        assetPath: pickedImage!,
                                                        height: 110,
                                                        width: double.infinity,
                                                        fit: BoxFit.cover,
                                                      ),
                                                    ),
                                                    Positioned(
                                                      top: 4,
                                                      right: 4,
                                                      child: CircleAvatar(
                                                        radius: 13,
                                                        backgroundColor:
                                                            Colors.black54,
                                                        child: IconButton(
                                                          padding:
                                                              EdgeInsets.zero,
                                                          iconSize: 15,
                                                          onPressed: () {
                                                            setDialogState(() {
                                                              pickedImage =
                                                                  null;
                                                              clearImage = true;
                                                            });
                                                          },
                                                          icon: const Icon(
                                                            Icons.close,
                                                            color: Colors.white,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                              const SizedBox(height: 8),
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: OutlinedButton.icon(
                                                      onPressed: () async {
                                                        final p =
                                                            await MediaPickerHelper
                                                                .pickFromCamera();
                                                        if (p != null) {
                                                          setDialogState(() {
                                                            pickedImage = p;
                                                            clearImage = false;
                                                          });
                                                        }
                                                      },
                                                      icon: const Icon(
                                                        Icons
                                                            .photo_camera_outlined,
                                                        size: 18,
                                                      ),
                                                      label: Text(ar
                                                          ? 'كاميرا'
                                                          : 'Camera'),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 8),
                                                  Expanded(
                                                    child: OutlinedButton.icon(
                                                      onPressed: () async {
                                                        final p =
                                                            await MediaPickerHelper
                                                                .pickFromGallery();
                                                        if (p != null) {
                                                          setDialogState(() {
                                                            pickedImage = p;
                                                            clearImage = false;
                                                          });
                                                        }
                                                      },
                                                      icon: const Icon(
                                                        Icons
                                                            .photo_library_outlined,
                                                        size: 18,
                                                      ),
                                                      label: Text(ar
                                                          ? 'المعرض'
                                                          : 'Gallery'),
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ],
                                          ),
                                        ),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(ctx, false),
                                            child: Text(ar ? 'إلغاء' : 'Cancel'),
                                          ),
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(ctx, true),
                                            child: Text(ar ? 'حفظ' : 'Save'),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                  if (saved == true &&
                                      controller.text.trim().isNotEmpty) {
                                    final ok =
                                        await appState.editCommunityPostAsync(
                                      postId: post.id,
                                      newDescription: controller.text,
                                      newTag: selectedTag,
                                      newLocation: locController.text,
                                      newImagePath: pickedImage,
                                      clearImage: clearImage,
                                    );
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                        ..hideCurrentSnackBar()
                                        ..showSnackBar(
                                          SnackBar(
                                            backgroundColor: ok
                                                ? AppColors.verifiedGreen
                                                : AppColors.accentRed,
                                            content: Text(
                                              ok
                                                  ? (ar
                                                      ? 'تم تعديل المنشور وحفظه بنجاح!'
                                                      : 'Post updated successfully!')
                                                  : (ar
                                                      ? 'فشل تعديل المنشور. حاول مرة أخرى.'
                                                      : 'Failed to update post. Please try again.'),
                                            ),
                                          ),
                                        );
                                    }
                                  }
                                },
                          onDeleteTap: !isMine
                              ? null
                              : () async {
                                  final confirm = await showDialog<bool>(
                                    context: context,
                                    builder: (ctx) => AlertDialog(
                                      title: Text(ar
                                          ? 'حذف المنشور'
                                          : 'Delete Post'),
                                      content: Text(
                                        ar
                                            ? 'هل أنت متأكد من حذف هذا المنشور؟'
                                            : 'Are you sure you want to delete this post?',
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, false),
                                          child: Text(ar ? 'إلغاء' : 'Cancel'),
                                        ),
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(ctx, true),
                                          child: Text(ar ? 'حذف' : 'Delete'),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (confirm == true) {
                                    final ok = await appState
                                        .deleteCommunityPostAsync(post.id);
                                    if (context.mounted) {
                                      ScaffoldMessenger.of(context)
                                        ..hideCurrentSnackBar()
                                        ..showSnackBar(
                                          SnackBar(
                                            backgroundColor: ok
                                                ? AppColors.verifiedGreen
                                                : AppColors.accentRed,
                                            content: Text(
                                              ok
                                                  ? (ar
                                                      ? 'تم حذف المنشور بنجاح!'
                                                      : 'Post deleted successfully!')
                                                  : (ar
                                                      ? 'فشل حذف المنشور.'
                                                      : 'Failed to delete post.'),
                                            ),
                                          ),
                                        );
                                    }
                                  }
                                },
                        );
                      },
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
