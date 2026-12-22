import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
import 'package:road_safety_app/models/community_post_model.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/widgets/app_asset_image.dart';

/// Community feed post card matching the Figma Home Page (Community) design.
class CommunityPostCard extends StatelessWidget {
  const CommunityPostCard({
    super.key,
    required this.post,
    required this.onLikeTap,
    required this.onApproveTap,
    required this.onShareTap,
    this.onImageTap,
    this.onCardTap,
    this.isHighlighted = false,
    this.onEditTap,
    this.onDeleteTap,
  });

  final CommunityPostModel post;
  final VoidCallback onLikeTap;
  final VoidCallback onApproveTap;
  final VoidCallback onShareTap;
  final VoidCallback? onImageTap;
  final VoidCallback? onCardTap;
  final bool isHighlighted;
  final VoidCallback? onEditTap;
  final VoidCallback? onDeleteTap;

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ar = appState.isArabicHint;
    final authorName = post.localizedAuthorName(ar);
    final timeAgo = post.localizedTimeAgo(ar);
    final location = post.localizedLocation(ar);
    final tag = post.localizedTag(ar);
    final description = post.localizedDescription(ar);
    final statusColor = switch (post.status.toLowerCase()) {
      'approved' => AppColors.verifiedGreen,
      'rejected' => AppColors.accentRed,
      _ => AppColors.goldMuted,
    };
    final statusText = switch (post.status.toLowerCase()) {
      'approved' => (ar ? 'مقبول' : 'Approved'),
      'rejected' => (ar ? 'مرفوض' : 'Rejected'),
      _ => (ar ? 'قيد المراجعة' : 'Pending'),
    };

    return InkWell(
      onTap: onCardTap ?? onImageTap,
      borderRadius: BorderRadius.circular(AppDimensions.radiusCard),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isDark ? AppColors.cardDark : AppColors.white,
          borderRadius: BorderRadius.circular(AppDimensions.radiusCard),
          border: Border.all(
            color: isHighlighted
                ? AppColors.primary
                : (isDark ? AppColors.borderDark : AppColors.borderLight),
            width: isHighlighted ? 2.2 : 1.0,
          ),
        ),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: AppColors.softYellowCircle,
                  shape: BoxShape.circle,
                ),
                alignment: Alignment.center,
                child: (post.authorAvatarUrl != null &&
                        post.authorAvatarUrl!.trim().isNotEmpty)
                    ? ClipOval(
                        child: AppAssetImage(
                          assetPath: post.authorAvatarUrl!,
                          width: 40,
                          height: 40,
                          fit: BoxFit.cover,
                        ),
                      )
                    : Text(
                        post.authorInitials,
                        style: AppTextStyles.bodySmall.copyWith(
                          fontWeight: FontWeight.w700,
                          color: AppColors.darkInk,
                        ),
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            authorName,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodyMedium.copyWith(
                              fontWeight: FontWeight.w600,
                              color: isDark ? AppColors.white : AppColors.darkInk,
                            ),
                          ),
                        ),
                        if (appState.showVerifiedBadge && post.isAiVerified) ...[
                          const SizedBox(width: 4),
                          const Icon(
                            Icons.verified_rounded,
                            size: 14,
                            color: AppColors.verifiedGreen,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            '$timeAgo · $location',
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.caption.copyWith(
                              color: isDark
                                  ? AppColors.mutedLightText
                                  : AppColors.mutedSlate,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            statusText,
                            style: AppTextStyles.caption.copyWith(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                decoration: BoxDecoration(
                  color: isDark ? AppColors.scaffoldDark : AppColors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark
                        ? AppColors.borderDark
                        : AppColors.borderSubtle,
                  ),
                ),
                child: Text(
                  tag,
                  style: AppTextStyles.caption.copyWith(
                    color: isDark ? AppColors.white : AppColors.darkInk,
                  ),
                ),
              ),
              if (onEditTap != null || onDeleteTap != null)
                PopupMenuButton<String>(
                  padding: EdgeInsets.zero,
                  icon: const Icon(
                    Icons.more_vert,
                    size: 18,
                    color: AppColors.mutedSlate,
                  ),
                  onSelected: (value) {
                    if (value == 'edit') onEditTap?.call();
                    if (value == 'delete') onDeleteTap?.call();
                  },
                  itemBuilder: (_) => [
                    if (onEditTap != null)
                      PopupMenuItem(
                        value: 'edit',
                        child: Text(ar ? 'تعديل' : 'Edit'),
                      ),
                    if (onDeleteTap != null)
                      PopupMenuItem(
                        value: 'delete',
                        child: Text(ar ? 'حذف' : 'Delete'),
                      ),
                  ],
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            description,
            style: AppTextStyles.bodySmall.copyWith(
              color: isDark ? AppColors.white : AppColors.darkInk,
            ),
          ),
          if (post.imageAssetPath != null &&
              post.imageAssetPath!.trim().isNotEmpty) ...[
            const SizedBox(height: 10),
            GestureDetector(
              onTap: onImageTap,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: AppAssetImage(
                  assetPath: post.imageAssetPath!,
                  width: double.infinity,
                  fit: BoxFit.fitWidth,
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          Divider(
            height: 1,
            color: isDark ? AppColors.borderDark : AppColors.dividerLight,
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              _PostActionChip(
                iconWidget: Icon(
                  post.isLiked
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  size: 17,
                  color: post.isLiked
                      ? AppColors.external
                      : AppColors.mutedSlate,
                ),
                count: '${post.likesCount}',
                onTap: onLikeTap,
              ),
              const SizedBox(width: 18),
              _PostActionChip(
                iconWidget: _ApproveDiamondIcon(isApproved: post.isApproved),
                count: '${post.approvesCount}',
                onTap: onApproveTap,
              ),
              const SizedBox(width: 18),
              _PostActionChip(
                iconWidget: const Icon(
                  Icons.share_outlined,
                  size: 17,
                  color: AppColors.mutedSlate,
                ),
                count: '${post.sharesCount}',
                onTap: onShareTap,
              ),
            ],
          ),
        ],
      ),
    ),
    );
  }
}

/// Exact Figma rotated-diamond Approve icon (tilted square with subtle grey/gold fill).
class _ApproveDiamondIcon extends StatelessWidget {
  const _ApproveDiamondIcon({required this.isApproved});

  final bool isApproved;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Transform.rotate(
        angle: math.pi / 4,
        child: Container(
          width: 11.5,
          height: 11.5,
          decoration: BoxDecoration(
            color: isApproved
                ? AppColors.primary
                : AppColors.mutedSlate.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(1.5),
            border: Border.all(
              color: isApproved ? AppColors.secondary : AppColors.mutedSlate,
              width: 1.1,
            ),
          ),
        ),
      ),
    );
  }
}

class _PostActionChip extends StatelessWidget {
  const _PostActionChip({
    required this.iconWidget,
    required this.count,
    required this.onTap,
  });

  final Widget iconWidget;
  final String count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          children: [
            iconWidget,
            const SizedBox(width: 6),
            Text(
              count,
              style: AppTextStyles.bodySmall.copyWith(
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
