import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/screens/map/live_detection_result_screen.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';

class FavoritesScreen extends StatefulWidget {
  const FavoritesScreen({super.key});

  @override
  State<FavoritesScreen> createState() => _FavoritesScreenState();
}

class _FavoritesScreenState extends State<FavoritesScreen> {
  bool _requested = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_requested) {
      _requested = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          AppStateScope.of(context).refreshFavorites();
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final favorites = appState.favoriteHazards;
    final favoritePosts = appState.favoritePosts;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final totalCount = favoritePosts.length + favorites.length;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const RoadSafetyAppBar(),
            ScreenBackHeader(
              title: AppStrings.favorites(ar),
              titleColor: AppColors.titleGold,
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => appState.refreshFavorites(),
                child: totalCount == 0
                    ? ListView(
                        physics: const AlwaysScrollableScrollPhysics(),
                        children: [
                          SizedBox(
                            height: MediaQuery.of(context).size.height * 0.5,
                            child: Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(
                                      Icons.favorite_border_rounded,
                                      size: 46,
                                      color: AppColors.mutedSlate,
                                    ),
                                    const SizedBox(height: 10),
                                    Text(
                                      AppStrings.byBool(
                                        ar,
                                        'No saved reports yet',
                                        'لا توجد بلاغات محفوظة بعد',
                                      ),
                                      style: AppTextStyles.cardTitle.copyWith(
                                        color: isDark
                                            ? AppColors.white
                                            : AppColors.darkInk,
                                      ),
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
                        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                        itemCount: totalCount,
                        separatorBuilder: (_, _) => const SizedBox(height: 18),
                      itemBuilder: (context, index) {
                        if (index < favoritePosts.length) {
                          final post = favoritePosts[index];
                          return InkWell(
                            onTap: () => Navigator.pushNamed(
                              context,
                              AppRoutes.liveDetection,
                              arguments: DetectionDetailsArgs(post: post),
                            ),
                            borderRadius: BorderRadius.circular(
                              AppDimensions.radiusCard,
                            ),
                            child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.cardDark
                                  : AppColors.white,
                              borderRadius: BorderRadius.circular(
                                AppDimensions.radiusCard,
                              ),
                              border: Border.all(
                                color: isDark
                                    ? AppColors.borderDark
                                    : AppColors.borderMedium,
                              ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      post.localizedAuthorName(ar),
                                      style: AppTextStyles.cardTitle.copyWith(
                                        color: isDark
                                            ? AppColors.white
                                            : AppColors.darkInk,
                                      ),
                                    ),
                                    IconButton(
                                      padding: EdgeInsets.zero,
                                      constraints: const BoxConstraints(),
                                      icon: const Icon(
                                        Icons.favorite_rounded,
                                        color: AppColors.external,
                                        size: 20,
                                      ),
                                      onPressed: () =>
                                          appState.toggleLikePost(post.id),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  post.localizedDescription(ar),
                                  style: AppTextStyles.bodySmall.copyWith(
                                    color: isDark
                                        ? AppColors.white
                                        : AppColors.darkInk,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  '${post.localizedTag(ar)} · ${post.localizedLocation(ar)}',
                                  style: AppTextStyles.caption,
                                ),
                              ],
                            ),
                          ),
                          );
                        }
                        final item = favorites[index - favoritePosts.length];
                        return Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color:
                                isDark ? AppColors.cardDark : AppColors.white,
                            borderRadius: BorderRadius.circular(
                              AppDimensions.radiusCard,
                            ),
                            border: Border.all(
                              color: isDark
                                  ? AppColors.borderDark
                                  : AppColors.borderMedium,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 5,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: isDark
                                        ? AppColors.borderDark
                                        : AppColors.borderSubtle,
                                  ),
                                ),
                                child: Text(
                                  AppStrings.byBool(
                                    ar,
                                    'AI verified',
                                    'موثق بالذكاء الاصطناعي',
                                  ),
                                  style: AppTextStyles.caption.copyWith(
                                    color: isDark
                                        ? AppColors.white
                                        : AppColors.darkInk,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              Text(
                                item.localizedDescription(ar),
                                style: AppTextStyles.bodyMedium.copyWith(
                                  fontWeight: FontWeight.w500,
                                  color: isDark
                                      ? AppColors.white
                                      : AppColors.darkInk,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                item.localizedLocation(ar),
                                style: AppTextStyles.bodySmall,
                              ),
                              const SizedBox(height: 16),
                              AppButton(
                                label: AppStrings.byBool(
                                  ar,
                                  'View Post',
                                  'عرض المنشور',
                                ),
                                height: 38,
                                borderRadius: 12,
                                variant: AppButtonVariant.yellowSolid,
                                onPressed: () => Navigator.pushNamed(
                                  context,
                                  AppRoutes.liveDetection,
                                  arguments: DetectionDetailsArgs(hazard: item),
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

