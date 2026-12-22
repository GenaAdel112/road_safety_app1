import 'dart:async';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/models/community_post_model.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/screens/community/community_share_sheet.dart';
import 'package:road_safety_app/screens/map/live_detection_result_screen.dart';
import 'package:road_safety_app/services/google_maps_service.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/utils/app_feedback.dart';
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
    'all',
    'potholes',
    'speed_bumps',
    'approved',
    'pending',
  ];

  final _searchController = TextEditingController();
  final Map<String, GlobalKey> _postKeys = <String, GlobalKey>{};
  String _selectedFilterKey = 'near_me';
  String _searchQuery = '';
  String? _highlightedPostId;
  double? _userLat;
  double? _userLng;

  @override
  void initState() {
    super.initState();
    unawaited(_loadUserCoords());
  }

  Future<void> _loadUserCoords() async {
    try {
      final pos = await GoogleMapsService.getCurrentLocation();
      if (mounted) {
        setState(() {
          _userLat = pos.latitude;
          _userLng = pos.longitude;
        });
      }
    } catch (_) {}
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _filterLabel(String key, bool ar) {
    return switch (key) {
      'near_me' => AppStrings.byBool(ar, 'Near me', 'بالقرب مني'),
      'all' => AppStrings.byBool(ar, 'All', 'الكل'),
      'potholes' => AppStrings.byBool(ar, 'Potholes', 'حفر'),
      'speed_bumps' => AppStrings.byBool(ar, 'Speed bumps', 'مطبات صناعية'),
      'approved' => AppStrings.byBool(ar, 'Approved', 'معتمدة'),
      'pending' => AppStrings.byBool(ar, 'Pending approve', 'بانتظار الموافقة'),
      _ => AppStrings.byBool(ar, 'All', 'الكل'),
    };
  }

  bool _isNearMe(CommunityPostModel post, String userCity) {
    if (_userLat != null &&
        _userLng != null &&
        post.latitude != null &&
        post.longitude != null) {
      final meters = Geolocator.distanceBetween(
        _userLat!,
        _userLng!,
        post.latitude!,
        post.longitude!,
      );
      return meters <= 5000; // within 5 km
    }
    if (userCity.trim().isNotEmpty &&
        post.location.toLowerCase().contains(userCity.trim().toLowerCase())) {
      return true;
    }
    // Include starter/local GPS posts when coordinates are unavailable
    return post.latitude == null ||
        post.location.toLowerCase().contains('aswan') ||
        post.location.toLowerCase().contains('nagaa');
  }

  List<CommunityPostModel> _filterPosts(
    List<CommunityPostModel> all,
    String userCity,
  ) {
    final filtered = all.where((post) {
      final tagLower = post.tag.toLowerCase();
      final typeLower = (post.hazardType ?? '').toLowerCase();
      final statusLower = post.status.toLowerCase();

      final matchesFilter = switch (_selectedFilterKey) {
        'near_me' => _isNearMe(post, userCity),
        'potholes' =>
          tagLower.contains('pothole') || typeLower.contains('pothole'),
        'speed_bumps' =>
          tagLower.contains('speed') || typeLower.contains('speed'),
        'approved' => statusLower == 'approved',
        'pending' => statusLower == 'pending',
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

    if (_selectedFilterKey == 'near_me' &&
        _userLat != null &&
        _userLng != null) {
      filtered.sort((a, b) {
        final dA = (a.latitude != null && a.longitude != null)
            ? Geolocator.distanceBetween(
                _userLat!, _userLng!, a.latitude!, a.longitude!)
            : double.infinity;
        final dB = (b.latitude != null && b.longitude != null)
            ? Geolocator.distanceBetween(
                _userLat!, _userLng!, b.latitude!, b.longitude!)
            : double.infinity;
        return dA.compareTo(dB);
      });
    }
    return filtered;
  }

  void _openPostDetails(AppState appState, CommunityPostModel post) {
    final linkedHazard = appState.hazards
        .where((h) =>
            (post.hazardId != null && h.id == post.hazardId) ||
            h.postId == post.id)
        .firstOrNull;
    Navigator.pushNamed(
      context,
      AppRoutes.liveDetection,
      arguments: DetectionDetailsArgs(post: post, hazard: linkedHazard),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // Handle "View Community" deep link from Map hazard node
    final focusId = appState.focusedCommunityPostId;
    if (focusId != null) {
      _highlightedPostId = focusId;
      _selectedFilterKey = 'all';
      appState.clearFocusedCommunityPost();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final key = _postKeys[focusId];
        final ctx = key?.currentContext;
        if (ctx != null) {
          Scrollable.ensureVisible(
            ctx,
            duration: const Duration(milliseconds: 350),
            alignment: 0.15,
          );
        }
      });
    }

    final posts = _filterPosts(appState.posts, appState.user.city);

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
                        onTap: () => setState(() {
                          _selectedFilterKey = key;
                          _highlightedPostId = null;
                        }),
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
              onRefresh: () => appState.refreshCommunityFeed(force: true),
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
                                            'Loading community updates...',
                                            'جاري تحميل تحديثات المجتمع...',
                                          )
                                        : (_searchQuery.trim().isNotEmpty
                                            ? AppStrings.byBool(
                                                ar,
                                                'No matching community updates',
                                                'لا توجد تحديثات مطابقة',
                                              )
                                            : AppStrings.byBool(
                                                ar,
                                                'No posts match this filter yet',
                                                'لا توجد منشورات تطابق هذا الفلتر بعد',
                                              )),
                                    style: AppTextStyles.cardTitle.copyWith(
                                      color: isDark
                                          ? AppColors.white
                                          : AppColors.darkInk,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    appState.lastSyncError ??
                                        AppStrings.byBool(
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
                        final itemKey =
                            _postKeys.putIfAbsent(post.id, () => GlobalKey());
                        final isMine = !appState.isAuthenticated ||
                            (appState.user.id.isNotEmpty &&
                                post.authorId == appState.user.id);
                        return KeyedSubtree(
                          key: itemKey,
                          child: CommunityPostCard(
                            post: post,
                            isHighlighted: _highlightedPostId == post.id,
                            onCardTap: () => _openPostDetails(appState, post),
                            onImageTap: () => _openPostDetails(appState, post),
                            onLikeTap: () async {
                              final ok =
                                  await appState.toggleLikePostAsync(post.id);
                              if (!ok && context.mounted) {
                                AppFeedback.showError(
                                  context,
                                  ar
                                      ? 'تعذر حفظ الإعجاب. حاول مرة أخرى.'
                                      : 'Could not save like. Please try again.',
                                );
                              }
                            },
                            onApproveTap: () async {
                              if (appState.isAuthenticated &&
                                  appState.user.id.isNotEmpty &&
                                  post.authorId == appState.user.id) {
                                AppFeedback.showWarning(
                                  context,
                                  ar
                                      ? 'لا يمكنك منح نقاط لمنشورك الخاص.'
                                      : 'You cannot give score to your own post.',
                                );
                                return;
                              }
                              final ok = await appState
                                  .toggleApprovePostAsync(post.id);
                              if (!ok && context.mounted) {
                                AppFeedback.showError(
                                  context,
                                  ar
                                      ? 'تعذر حفظ التقييم. حاول مرة أخرى.'
                                      : 'Could not save score reaction.',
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
                            onEditTap: !isMine
                                ? null
                                : () => showModalBottomSheet<void>(
                                      context: context,
                                      isScrollControlled: true,
                                      backgroundColor: isDark
                                          ? AppColors.cardDark
                                          : AppColors.white,
                                      shape: const RoundedRectangleBorder(
                                        borderRadius: BorderRadius.vertical(
                                          top: Radius.circular(22),
                                        ),
                                      ),
                                      builder: (_) => _EditPostSheet(
                                        post: post,
                                        ar: ar,
                                      ),
                                    ),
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
                                        if (ok) {
                                          AppFeedback.showSuccess(
                                            context,
                                            ar
                                                ? 'تم حذف المنشور بنجاح!'
                                                : 'Post deleted successfully!',
                                          );
                                        } else {
                                          AppFeedback.showError(
                                            context,
                                            ar
                                                ? 'تعذر حذف المنشور.'
                                                : 'Failed to delete post.',
                                          );
                                        }
                                      }
                                    }
                                  },
                          ),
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

class _EditPostSheet extends StatefulWidget {
  const _EditPostSheet({required this.post, required this.ar});

  final CommunityPostModel post;
  final bool ar;

  @override
  State<_EditPostSheet> createState() => _EditPostSheetState();
}

class _EditPostSheetState extends State<_EditPostSheet> {
  late final TextEditingController _descController;
  late final TextEditingController _locController;
  late String _selectedTag;
  String? _pickedImage;
  bool _clearImage = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _descController = TextEditingController(text: widget.post.description);
    _locController = TextEditingController(text: widget.post.location);
    _selectedTag = const ['Pothole', 'Speed bump', 'Others']
            .contains(widget.post.tag)
        ? widget.post.tag
        : 'Others';
    _pickedImage = widget.post.imageAssetPath;
  }

  @override
  void dispose() {
    _descController.dispose();
    _locController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || _descController.text.trim().isEmpty) return;
    setState(() => _saving = true);
    final appState = AppStateScope.of(context);
    final ok = await appState.editCommunityPostAsync(
      postId: widget.post.id,
      newDescription: _descController.text,
      newTag: _selectedTag,
      newLocation: _locController.text,
      newImagePath: _pickedImage,
      clearImage: _clearImage,
    );
    if (!mounted) return;
    setState(() => _saving = false);
    Navigator.pop(context);
    if (ok) {
      AppFeedback.showSuccess(
        context,
        widget.ar
            ? 'تم تعديل المنشور وحفظه بنجاح!'
            : 'Post updated successfully!',
      );
    } else {
      AppFeedback.showError(
        context,
        widget.ar
            ? 'فشل تعديل المنشور. حاول مرة أخرى.'
            : 'Failed to update post. Please try again.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.ar;
    final appState = AppStateScope.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 16, 20, 18 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.borderSubtle,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              ar ? 'تعديل المنشور' : 'Edit Post',
              style: AppTextStyles.sectionTitle,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: _selectedTag,
              decoration: InputDecoration(
                labelText: ar ? 'نوع الخطر' : 'Hazard Type',
              ),
              items: const [
                DropdownMenuItem(value: 'Pothole', child: Text('Pothole')),
                DropdownMenuItem(value: 'Speed bump', child: Text('Speed bump')),
                DropdownMenuItem(value: 'Others', child: Text('Others')),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _selectedTag = v);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _locController,
              decoration: InputDecoration(
                labelText: ar ? 'الموقع' : 'Location',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _descController,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: ar ? 'التفاصيل' : 'Description',
                hintText: ar
                    ? 'اكتب التحديث الجديد...'
                    : 'Enter updated post text...',
              ),
            ),
            const SizedBox(height: 12),
            if (!_clearImage &&
                _pickedImage != null &&
                _pickedImage!.isNotEmpty)
              Stack(
                children: [
                  SizedBox(
                    height: 130,
                    width: double.infinity,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: AppAssetImage(
                        assetPath: _pickedImage!,
                        height: 130,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 6,
                    right: 6,
                    child: CircleAvatar(
                      radius: 14,
                      backgroundColor: Colors.black54,
                      child: IconButton(
                        padding: EdgeInsets.zero,
                        iconSize: 16,
                        onPressed: () => setState(() {
                          _pickedImage = null;
                          _clearImage = true;
                        }),
                        icon: const Icon(Icons.close, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final p = await MediaPickerHelper.pickFromCamera(
                        lowDataMode: appState.lowDataMode,
                      );
                      if (p != null && mounted) {
                        setState(() {
                          _pickedImage = p;
                          _clearImage = false;
                        });
                      }
                    },
                    icon: const Icon(Icons.photo_camera_outlined, size: 18),
                    label: Text(ar ? 'كاميرا' : 'Camera'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      final p = await MediaPickerHelper.pickFromGallery(
                        lowDataMode: appState.lowDataMode,
                      );
                      if (p != null && mounted) {
                        setState(() {
                          _pickedImage = p;
                          _clearImage = false;
                        });
                      }
                    },
                    icon: const Icon(Icons.photo_library_outlined, size: 18),
                    label: Text(ar ? 'المعرض' : 'Gallery'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _saving ? null : () => Navigator.pop(context),
                    child: Text(ar ? 'إلغاء' : 'Cancel'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: AppButton(
                    label: _saving
                        ? (ar ? 'جاري الحفظ...' : 'Saving...')
                        : (ar ? 'حفظ' : 'Save'),
                    height: 44,
                    onPressed: _saving ? null : _save,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
