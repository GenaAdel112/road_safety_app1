import 'package:flutter/material.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';

/// Custom hazard pin marker matching the Figma yellow/red map warning pins.
class HazardPinWidget extends StatelessWidget {
  const HazardPinWidget({
    super.key,
    required this.isHighSeverity,
    this.size = 36,
    this.onTap,
  });

  final bool isHighSeverity;
  final double size;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final pinColor =
        isHighSeverity ? AppColors.accentRed : AppColors.primary;

    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: size,
        height: size * 1.18,
        child: CustomPaint(
          painter: _HazardPinPainter(color: pinColor),
          child: Align(
            alignment: const Alignment(0, -0.25),
            child: Icon(
              Icons.warning_amber_rounded,
              size: size * 0.56,
              color: AppColors.secondary,
            ),
          ),
        ),
      ),
    );
  }
}

class _HazardPinPainter extends CustomPainter {
  const _HazardPinPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final r = w * 0.46;
    final cx = w / 2;
    final cy = r + 1;

    final path = Path()
      ..addArc(
        Rect.fromCircle(center: Offset(cx, cy), radius: r),
        3.14 * 0.85,
        3.14 * 1.3,
      )
      ..quadraticBezierTo(w * 0.85, h * 0.72, cx, h - 1)
      ..quadraticBezierTo(w * 0.15, h * 0.72, cx - r * 0.88, cy + r * 0.45)
      ..close();

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = AppColors.secondary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;

    canvas.drawPath(path, fillPaint);
    canvas.drawPath(path, strokePaint);
  }

  @override
  bool shouldRepaint(covariant _HazardPinPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Green confidence bar with verification & percentage labels.
class ConfidenceProgressBar extends StatelessWidget {
  const ConfidenceProgressBar({
    super.key,
    required this.percent,
    required this.verificationLabel,
  });

  final int percent;
  final String verificationLabel;

  @override
  Widget build(BuildContext context) {
    final ar = AppStateScope.of(context).isArabicHint;
    final clamped = (percent / 100).clamp(0.0, 1.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: clamped,
            minHeight: 6,
            backgroundColor: AppColors.borderSubtle,
            valueColor: const AlwaysStoppedAnimation<Color>(
              AppColors.confidenceGreen,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                verificationLabel,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.verifiedGreen,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              AppStrings.byBool(
                ar,
                '$percent% confidence',
                'نسبة الثقة $percent%',
              ),
              style: AppTextStyles.bodySmall.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.confidenceGreen,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

