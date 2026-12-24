import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/screens/dashboard/vision_scanner_sheet.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/utils/app_feedback.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final user = appState.user;
    final detections = appState.recentDetections;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return RefreshIndicator(
      onRefresh: () => appState.refreshDashboardData(force: true),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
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
                      AppStrings.byBool(ar, 'YOUR ROAD IMPACT', 'تأثيرك على الطريق'),
                      style: AppTextStyles.eyebrow,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppStrings.navDashboard(ar),
                      style: AppTextStyles.pageTitle.copyWith(
                        color: isDark ? AppColors.white : AppColors.darkInk,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(
                  color: AppColors.nearBlack,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Text(
                  AppStrings.byBool(
                    ar,
                    'Score ${user.score}',
                    'النقاط ${user.score}',
                  ),
                  style: AppTextStyles.bodySmall.copyWith(
                    color: AppColors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.darkInk,
              borderRadius: BorderRadius.circular(AppDimensions.radiusLargeCard),
              border: Border.all(color: AppColors.borderSubtle),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        AppStrings.byBool(ar, 'THIS MONTH', 'هذا الشهر'),
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.highlightGold,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${user.monthlyVerified}',
                        style: AppTextStyles.metricLarge,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        AppStrings.byBool(
                          ar,
                          'verified hazards',
                          'مخاطر تم التحقق منها',
                        ),
                        style: AppTextStyles.bodySmall.copyWith(
                          color: AppColors.mutedLightText,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(
                  width: 92,
                  height: 92,
                  child: CustomPaint(
                    painter: _ImpactRingPainter(progress: user.monthlyProgress),
                    child: Center(
                      child: Text(
                        '${(user.monthlyProgress * 100).round()}%',
                        style: AppTextStyles.cardTitle.copyWith(
                          color: AppColors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _StatBox(
                  value: '${user.postsCount}',
                  label: AppStrings.byBool(ar, 'Posts', 'منشورات'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatBox(
                  value: ar
                      ? user.likesLabel.replaceAll('k', ' ألف')
                      : user.likesLabel,
                  label: AppStrings.byBool(ar, 'Likes', 'إعجابات'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _StatBox(
                  value: '${user.approvedCount}',
                  label: AppStrings.byBool(ar, 'Approved', 'معتمدة'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          InkWell(
            onTap: () => VisionScannerSheet.show(context),
            borderRadius: BorderRadius.circular(AppDimensions.radiusCard),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: isDark ? AppColors.cardDark : AppColors.white,
                borderRadius: BorderRadius.circular(AppDimensions.radiusCard),
                border: Border.all(
                  color: isDark
                      ? AppColors.borderDark
                      : AppColors.borderMedium,
                ),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          color: AppColors.softYellowCircle,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.adjust_rounded,
                          size: 20,
                          color: AppColors.darkInk,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              AppStrings.byBool(
                                ar,
                                'Vision detection',
                                'الرؤية الحاسوبية',
                              ),
                              style: AppTextStyles.buttonText.copyWith(
                                fontWeight: FontWeight.w600,
                                color: isDark
                                    ? AppColors.white
                                    : AppColors.darkInk,
                              ),
                            ),
                            Text(
                              AppStrings.byBool(
                                ar,
                                'CNN road-hazard model',
                                'نموذج CNN لرصد مخاطر الطريق',
                              ),
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  _TelemetryRow(
                    label: AppStrings.byBool(
                      ar,
                      'AI Model',
                      'نموذج الذكاء',
                    ),
                    value: detections.isNotEmpty
                        ? (detections.first.modelName ?? 'YOLO11n')
                        : AppStrings.byBool(ar, 'YOLO11n (Map only)', 'YOLO11n (الخريطة فقط)'),
                  ),
                  const SizedBox(height: 4),
                  _TelemetryRow(
                    label: AppStrings.byBool(ar, 'Scan distance', 'مسافة المسح'),
                    value: detections.isNotEmpty
                        ? detections.first.localizedDistance(ar)
                        : '--',
                  ),
                  const SizedBox(height: 4),
                  _TelemetryRow(
                    label: AppStrings.byBool(ar, 'Last detection', 'آخر رصد'),
                    value: detections.isNotEmpty
                        ? detections.first.localizedType(ar)
                        : AppStrings.byBool(ar, 'None yet', 'لا يوجد بعد'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          Text(
            AppStrings.byBool(ar, 'Recent detections', 'أحدث الاكتشافات'),
            style: AppTextStyles.sectionTitle.copyWith(
              color: isDark ? AppColors.white : AppColors.darkInk,
            ),
          ),
          const SizedBox(height: 10),
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: detections.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, index) {
              final item = detections[index];
              final isPending =
                  item.resolutionStatus.toLowerCase().contains('pending');
              return InkWell(
                onTap: () => Navigator.pushNamed(
                  context,
                  AppRoutes.liveDetection,
                  arguments: item,
                ),
                borderRadius: BorderRadius.circular(12),
                child: Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: AppColors.softYellowCircle,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.warning_amber_rounded,
                        size: 20,
                        color: AppColors.secondary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.localizedType(ar),
                            style: AppTextStyles.bodyMedium.copyWith(
                              fontWeight: FontWeight.w600,
                              color: isDark
                                  ? AppColors.white
                                  : AppColors.darkInk,
                            ),
                          ),
                          Text(
                            item.localizedLocation(ar),
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                    ),
                    Text(
                      item.localizedResolutionStatus(ar),
                      style: AppTextStyles.bodySmall.copyWith(
                        fontWeight: FontWeight.w500,
                        color: isPending
                            ? AppColors.goldMuted
                            : AppColors.confidenceGreen,
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: AppStrings.byBool(ar, 'Delete', 'حذف'),
                      constraints: const BoxConstraints(
                        minWidth: 32,
                        minHeight: 32,
                      ),
                      padding: EdgeInsets.zero,
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(
                        Icons.delete_outline_rounded,
                        size: 20,
                        color: AppColors.logoutRed,
                      ),
                      onPressed: () async {
                        final confirm = await showDialog<bool>(
                          context: context,
                          builder: (ctx) => AlertDialog(
                            title: Text(
                              AppStrings.byBool(
                                ar,
                                'Delete Detection',
                                'حذف الاكتشاف',
                              ),
                            ),
                            content: Text(
                              AppStrings.byBool(
                                ar,
                                'Are you sure you want to delete this recent detection?',
                                'هل أنت متأكد من حذف هذا الاكتشاف؟',
                              ),
                            ),
                            actions: [
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, false),
                                child: Text(
                                  AppStrings.byBool(ar, 'Cancel', 'إلغاء'),
                                ),
                              ),
                              TextButton(
                                onPressed: () => Navigator.pop(ctx, true),
                                child: Text(
                                  AppStrings.byBool(ar, 'Delete', 'حذف'),
                                  style: const TextStyle(
                                    color: AppColors.logoutRed,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        );
                        if (confirm != true || !context.mounted) return;
                        final ok =
                            await appState.deleteRecentDetectionAsync(item.id);
                        if (!context.mounted) return;
                        if (ok) {
                          AppFeedback.showSuccess(
                            context,
                            AppStrings.byBool(
                              ar,
                              'Detection deleted!',
                              'تم حذف الاكتشاف!',
                            ),
                          );
                        } else {
                          AppFeedback.showError(
                            context,
                            AppStrings.byBool(
                              ar,
                              'Failed to delete detection.',
                              'تعذر حذف الاكتشاف.',
                            ),
                          );
                        }
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      ),
    );
  }
}

class _ImpactRingPainter extends CustomPainter {
  const _ImpactRingPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.width / 2) - 8;

    final trackPaint = Paint()
      ..color = AppColors.white.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 11;
    final progressPaint = Paint()
      ..color = AppColors.primary
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 11;

    canvas.drawCircle(center, radius, trackPaint);
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      progressPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ImpactRingPainter oldDelegate) =>
      oldDelegate.progress != progress;
}

class _StatBox extends StatelessWidget {
  const _StatBox({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.white,
        borderRadius: BorderRadius.circular(AppDimensions.radiusCard),
        border: Border.all(
          color: isDark ? AppColors.borderDark : AppColors.borderLight,
        ),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: AppTextStyles.screenHeader.copyWith(
              fontWeight: FontWeight.w700,
              color: isDark ? AppColors.white : AppColors.darkInk,
            ),
          ),
          const SizedBox(height: 2),
          Text(label, style: AppTextStyles.caption),
        ],
      ),
    );
  }
}

class _TelemetryRow extends StatelessWidget {
  const _TelemetryRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTextStyles.caption),
        Text(
          value,
          style: AppTextStyles.bodySmall.copyWith(
            fontWeight: FontWeight.w600,
            color: isDark ? AppColors.white : AppColors.darkInk,
          ),
        ),
      ],
    );
  }
}


