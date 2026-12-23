import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/models/community_post_model.dart';
import 'package:road_safety_app/models/hazard_model.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/widgets/app_asset_image.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';
import 'package:road_safety_app/widgets/confidence_or_hazard_badge.dart';
import 'package:road_safety_app/widgets/hazard_pin_widget.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';

/// Argument wrapper allowing both a Community Post and/or a Map Hazard node
/// to open [LiveDetectionResultScreen] with its exact separate details.
class DetectionDetailsArgs {
  const DetectionDetailsArgs({this.post, this.hazard});

  final CommunityPostModel? post;
  final HazardModel? hazard;
}

class LiveDetectionResultScreen extends StatefulWidget {
  const LiveDetectionResultScreen({super.key});

  @override
  State<LiveDetectionResultScreen> createState() =>
      _LiveDetectionResultScreenState();
}

class _LiveDetectionResultScreenState extends State<LiveDetectionResultScreen> {
  final TransformationController _zoomController = TransformationController();
  double _currentScale = 1.0;
  int _rotationQuarterTurns = 0;

  @override
  void dispose() {
    _zoomController.dispose();
    super.dispose();
  }

  void _setZoom(double nextScale) {
    final clamped = nextScale.clamp(1.0, 5.0);
    _zoomController.value = Matrix4.identity()
      ..scaleByDouble(clamped, clamped, 1.0, 1.0);
    setState(() => _currentScale = clamped);
  }

  void _rotateRight() {
    setState(() {
      _rotationQuarterTurns = (_rotationQuarterTurns + 1) % 4;
      _zoomController.value = Matrix4.identity();
      _currentScale = 1.0;
    });
  }

  void _openFullscreenPhoto(String imagePath) {
    int fullTurns = _rotationQuarterTurns;
    showDialog<void>(
      context: context,
      barrierColor: Colors.black87,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog.fullscreen(
          backgroundColor: Colors.black,
          child: Stack(
            children: [
              SizedBox.expand(
                child: InteractiveViewer(
                  minScale: 1.0,
                  maxScale: 6.0,
                  child: SizedBox.expand(
                    child: RotatedBox(
                      quarterTurns: fullTurns,
                      child: AppAssetImage(
                        assetPath: imagePath,
                        width: double.infinity,
                        height: double.infinity,
                        fit: BoxFit.contain,
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 24,
                right: 16,
                child: SafeArea(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircleAvatar(
                        backgroundColor: Colors.black54,
                        child: IconButton(
                          tooltip: 'Rotate',
                          icon: const Icon(
                            Icons.rotate_right_rounded,
                            color: Colors.white,
                          ),
                          onPressed: () => setDialogState(
                            () => fullTurns = (fullTurns + 1) % 4,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      CircleAvatar(
                        backgroundColor: Colors.black54,
                        child: IconButton(
                          icon: const Icon(Icons.close, color: Colors.white),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final arg = ModalRoute.of(context)?.settings.arguments;

    CommunityPostModel? post;
    HazardModel? hazard;

    if (arg is DetectionDetailsArgs) {
      post = arg.post;
      hazard = arg.hazard;
    } else if (arg is HazardModel) {
      hazard = arg;
    } else if (arg is CommunityPostModel) {
      post = arg;
    }

    // Cross-link post <-> hazard from live AppState when only one was passed
    if (post != null && hazard == null) {
      hazard = appState.hazards
          .where((h) =>
              (post!.hazardId != null && h.id == post.hazardId) ||
              h.postId == post.id)
          .firstOrNull;
    } else if (hazard != null && post == null) {
      post = appState.posts
          .where((p) =>
              (hazard!.postId != null && p.id == hazard.postId) ||
              p.hazardId == hazard.id)
          .firstOrNull;
    }

    final String displayType = hazard?.localizedType(ar) ??
        (post?.hazardType != null
            ? AppStrings.hazardType(ar, post!.hazardType!)
            : (post != null
                ? post.localizedTag(ar)
                : AppStrings.hazardType(ar, 'Hazard')));

    final bool isHighSeverity = hazard?.isHighSeverity ??
        ((post?.hazardSeverity?.toLowerCase() == 'high' ||
                post?.hazardSeverity?.toLowerCase() == 'critical') ||
            displayType.toLowerCase().contains('pothole') ||
            displayType.contains('حفرة'));

    final String severityLabel = hazard?.localizedSeverity(ar) ??
        (post?.hazardSeverity != null
            ? AppStrings.severityLabel(
                ar,
                post!.hazardSeverity!.toUpperCase().contains('HIGH')
                    ? 'HIGH SEVERITY'
                    : 'MODERATE',
              )
            : AppStrings.severityLabel(
                ar,
                isHighSeverity ? 'HIGH SEVERITY' : 'MODERATE',
              ));

    final String locationText =
        hazard?.localizedLocation(ar) ?? post?.localizedLocation(ar) ?? 'Aswan';

    final int confidence = hazard?.confidencePercent ??
        post?.hazardConfidence ??
        (post?.isAiVerified == true ? 88 : 100);

    final String verificationText = hazard != null
        ? (hazard.modelName != null && hazard.modelName!.isNotEmpty
            ? '${hazard.modelName} · ${hazard.localizedVerificationSource(ar)}'
            : hazard.localizedVerificationSource(ar))
        : (post?.isAiVerified == true
            ? (post?.hazardModelName?.isNotEmpty == true
                ? 'AI Model (${post!.hazardModelName})'
                : AppStrings.byBool(
                    ar, 'AI Vision Verified', 'موثق بالرؤية الحاسوبية'))
            : AppStrings.byBool(
                ar,
                'Community report by ${post?.localizedAuthorName(ar) ?? 'Driver'}',
                'بلاغ مجتمعي بواسطة ${post?.localizedAuthorName(ar) ?? 'سائق'}',
              ));

    final String statusText = hazard != null
        ? hazard.localizedResolutionStatus(ar)
        : (post != null
            ? switch (post.status.toLowerCase()) {
                'approved' => AppStrings.byBool(ar, 'Approved', 'مقبول'),
                'rejected' => AppStrings.byBool(ar, 'Rejected', 'مرفوض'),
                _ =>
                  AppStrings.byBool(ar, 'Pending approval', 'بانتظار الموافقة'),
              }
            : AppStrings.byBool(ar, 'Pending review', 'قيد المراجعة'));

    final String? imagePath =
        (post?.imageAssetPath?.trim().isNotEmpty == true
                ? post!.imageAssetPath
                : null) ??
            (hazard?.imageAssetPath?.trim().isNotEmpty == true
                ? hazard!.imageAssetPath
                : null);

    final String descriptionText =
        (post?.localizedDescription(ar).trim().isNotEmpty == true
                ? post!.localizedDescription(ar)
                : null) ??
            (hazard?.localizedDescription(ar).trim().isNotEmpty == true
                ? hazard!.localizedDescription(ar)
                : '');

    final String distanceOrTime = hazard != null
        ? hazard.localizedDistance(ar)
        : (post != null ? post.localizedTimeAgo(ar) : '');

    final double? lat = hazard?.latitude ?? post?.latitude;
    final double? lng = hazard?.longitude ?? post?.longitude;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const RoadSafetyAppBar(),
            ScreenBackHeader(
              title: AppStrings.byBool(
                ar,
                'Hazard Details',
                'تفاصيل الخطر',
              ),
              titleColor: AppColors.titleGold,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                child: Column(
                  children: [
                    if (imagePath != null) ...[
                      // Fixed mobile-width frame keeps hazard photo viewport consistent while zooming/rotating
                      Container(
                        width: double.infinity,
                        height: (MediaQuery.sizeOf(context).height * 0.40)
                            .clamp(250.0, 360.0),
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.scaffoldDark
                              : AppColors.nearBlack,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isDark
                                ? AppColors.borderDark
                                : AppColors.secondary,
                            width: 2.2,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              GestureDetector(
                                onDoubleTap: () {
                                  _setZoom(_currentScale > 1.2 ? 1.0 : 2.5);
                                },
                                child: InteractiveViewer(
                                  transformationController: _zoomController,
                                  minScale: 1.0,
                                  maxScale: 5.0,
                                  clipBehavior: Clip.hardEdge,
                                  onInteractionEnd: (_) {
                                    setState(() {
                                      _currentScale = _zoomController.value
                                          .getMaxScaleOnAxis();
                                    });
                                  },
                                  child: SizedBox.expand(
                                    child: RotatedBox(
                                      quarterTurns: _rotationQuarterTurns,
                                      child: AppAssetImage(
                                        assetPath: imagePath,
                                        width: double.infinity,
                                        height: double.infinity,
                                        fit: BoxFit.contain,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              if (isHighSeverity)
                                const Positioned(
                                  left: 10,
                                  top: 10,
                                  child: HighDangerPillBadge(),
                                ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Photo controls bar positioned cleanly below the fitted frame
                      Container(
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.cardDark
                              : AppColors.secondary,
                          borderRadius: BorderRadius.circular(24),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip:
                                  AppStrings.byBool(ar, 'Zoom out', 'تصغير'),
                              constraints: const BoxConstraints(
                                minWidth: 34,
                                minHeight: 34,
                              ),
                              padding: EdgeInsets.zero,
                              iconSize: 19,
                              color: Colors.white,
                              onPressed: () => _setZoom(_currentScale - 0.5),
                              icon: const Icon(Icons.zoom_out_rounded),
                            ),
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 2),
                              child: Text(
                                '${_currentScale.toStringAsFixed(1)}x',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip:
                                  AppStrings.byBool(ar, 'Zoom in', 'تكبير'),
                              constraints: const BoxConstraints(
                                minWidth: 34,
                                minHeight: 34,
                              ),
                              padding: EdgeInsets.zero,
                              iconSize: 19,
                              color: Colors.white,
                              onPressed: () => _setZoom(_currentScale + 0.5),
                              icon: const Icon(Icons.zoom_in_rounded),
                            ),
                            IconButton(
                              tooltip:
                                  AppStrings.byBool(ar, 'Rotate photo', 'تدوير'),
                              constraints: const BoxConstraints(
                                minWidth: 34,
                                minHeight: 34,
                              ),
                              padding: EdgeInsets.zero,
                              iconSize: 19,
                              color: AppColors.primary,
                              onPressed: _rotateRight,
                              icon: const Icon(Icons.rotate_right_rounded),
                            ),
                            if (_currentScale > 1.05 ||
                                _rotationQuarterTurns != 0)
                              IconButton(
                                tooltip: AppStrings.byBool(
                                    ar, 'Reset view', 'إعادة ضبط'),
                                constraints: const BoxConstraints(
                                  minWidth: 34,
                                  minHeight: 34,
                                ),
                                padding: EdgeInsets.zero,
                                iconSize: 19,
                                color: Colors.white,
                                onPressed: () {
                                  setState(() {
                                    _rotationQuarterTurns = 0;
                                    _zoomController.value = Matrix4.identity();
                                    _currentScale = 1.0;
                                  });
                                },
                                icon: const Icon(Icons.refresh_rounded),
                              ),
                            IconButton(
                              tooltip: AppStrings.byBool(
                                  ar, 'Fullscreen', 'ملء الشاشة'),
                              constraints: const BoxConstraints(
                                minWidth: 34,
                                minHeight: 34,
                              ),
                              padding: EdgeInsets.zero,
                              iconSize: 19,
                              color: Colors.white,
                              onPressed: () => _openFullscreenPhoto(imagePath),
                              icon: const Icon(Icons.fullscreen_rounded),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        AppStrings.byBool(
                          ar,
                          'Pinch, double-tap, zoom, or rotate the photo',
                          'قرّب بإصبعيك أو اضغط مرتين أو استخدم الأزرار للتكبير والتدوير',
                        ),
                        style: AppTextStyles.caption,
                      ),
                      const SizedBox(height: 18),
                    ],
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        color: isDark ? AppColors.cardDark : AppColors.white,
                        borderRadius: BorderRadius.circular(
                          AppDimensions.radiusXLCard,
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
                            children: [
                              Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: isHighSeverity
                                      ? AppColors.accentRed
                                      : AppColors.primary,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: AppColors.darkInk,
                                    width: 1.2,
                                  ),
                                ),
                                child: const Icon(
                                  Icons.warning_amber_rounded,
                                  color: AppColors.white,
                                  size: 20,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      severityLabel,
                                      style: AppTextStyles.caption.copyWith(
                                        fontWeight: FontWeight.w600,
                                        color: isHighSeverity
                                            ? AppColors.accentRed
                                            : AppColors.goldMuted,
                                      ),
                                    ),
                                    Text(
                                      displayType,
                                      style: AppTextStyles.cardTitle.copyWith(
                                        color: isDark
                                            ? AppColors.white
                                            : AppColors.darkInk,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (distanceOrTime.isNotEmpty)
                                Text(
                                  distanceOrTime,
                                  style: AppTextStyles.bodyMedium.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: isDark
                                        ? AppColors.white
                                        : AppColors.darkInk,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              const Icon(
                                Icons.location_on_outlined,
                                size: 16,
                                color: AppColors.primary,
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  locationText,
                                  style: AppTextStyles.bodyRegular.copyWith(
                                    color: isDark
                                        ? AppColors.white
                                        : AppColors.darkInk,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (lat != null && lng != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              'GPS: ${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}',
                              style: AppTextStyles.caption,
                            ),
                          ],
                          if (descriptionText.isNotEmpty) ...[
                            const SizedBox(height: 12),
                            Text(
                              descriptionText,
                              style: AppTextStyles.bodySmall.copyWith(
                                color: isDark
                                    ? AppColors.mutedLightText
                                    : AppColors.darkInk,
                              ),
                            ),
                          ],
                          const SizedBox(height: 12),
                          ConfidenceProgressBar(
                            percent: confidence,
                            verificationLabel: verificationText,
                          ),
                          const SizedBox(height: 12),
                          Divider(
                            height: 1,
                            color: isDark
                                ? AppColors.borderDark
                                : AppColors.darkInk,
                          ),
                          const SizedBox(height: 10),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                AppStrings.byBool(
                                  ar,
                                  'Approval / status',
                                  'حالة الموافقة',
                                ),
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: isDark
                                      ? AppColors.mutedLightText
                                      : AppColors.darkInk,
                                ),
                              ),
                              Text(
                                statusText,
                                style: AppTextStyles.bodySmall.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: isDark
                                      ? AppColors.white
                                      : AppColors.darkInk,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (post != null) ...[
                      const SizedBox(height: 18),
                      AppButton(
                        label: AppStrings.viewCommunity(ar),
                        variant: AppButtonVariant.yellowSolid,
                        onPressed: () {
                          appState.focusCommunityPost(post!.id);
                          Navigator.pushNamedAndRemoveUntil(
                            context,
                            AppRoutes.mainShell,
                            (_) => false,
                            arguments: 0,
                          );
                        },
                      ),
                    ],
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
