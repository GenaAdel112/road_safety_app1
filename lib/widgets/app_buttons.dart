import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';

enum AppButtonVariant {
  blackPill,
  yellowTintPill,
  yellowSolid,
  outlinedWhite,
  destructiveRed,
}

/// Reusable button constructor matching all Figma button variants.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.blackPill,
    this.width,
    this.height = AppDimensions.primaryButtonHeight,
    this.borderRadius = AppDimensions.radiusPill,
    this.leadingIcon,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final double? width;
  final double height;
  final double borderRadius;
  final IconData? leadingIcon;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    Color bgColor;
    Color fgColor;
    BorderSide? side;

    switch (variant) {
      case AppButtonVariant.blackPill:
        bgColor = isDark ? AppColors.primary : AppColors.darkButton;
        fgColor = isDark ? AppColors.secondary : AppColors.white;
      case AppButtonVariant.yellowTintPill:
        bgColor = AppColors.authFieldFill;
        fgColor = isDark ? AppColors.white : AppColors.secondary;
        side = const BorderSide(color: AppColors.secondary, width: 1);
      case AppButtonVariant.yellowSolid:
        bgColor = AppColors.accentYellow;
        fgColor = AppColors.darkInk;
      case AppButtonVariant.outlinedWhite:
        bgColor = isDark ? AppColors.cardDark : AppColors.white;
        fgColor = isDark ? AppColors.white : AppColors.darkInk;
        side = BorderSide(
          color: isDark ? AppColors.borderDark : AppColors.borderMedium,
          width: 1,
        );
      case AppButtonVariant.destructiveRed:
        bgColor = AppColors.deleteBg;
        fgColor = AppColors.deleteText;
        side = const BorderSide(color: AppColors.deleteBorder, width: 1);
    }

    return SizedBox(
      width: width ?? double.infinity,
      height: height,
      child: Material(
        color: bgColor,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(borderRadius),
          side: side ?? BorderSide.none,
        ),
        child: InkWell(
          onTap: onPressed,
          borderRadius: BorderRadius.circular(borderRadius),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (leadingIcon != null) ...[
                      Icon(leadingIcon, size: 18, color: fgColor),
                      const SizedBox(width: 6),
                    ],
                    Text(
                      label,
                      style: AppTextStyles.buttonText.copyWith(
                        color: fgColor,
                        fontWeight: variant == AppButtonVariant.destructiveRed
                            ? FontWeight.w600
                            : FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable pill filter chip used across Community, Map, Create Post & Report Hazard.
class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.onTap,
    this.selectedColor = AppColors.nearBlack,
    this.selectedTextColor = AppColors.white,
    this.height = AppDimensions.chipHeight,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;
  final Color selectedColor;
  final Color selectedTextColor;
  final double height;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bg = isSelected
        ? selectedColor
        : (isDark ? AppColors.cardDark : AppColors.white);
    final fg = isSelected
        ? selectedTextColor
        : (isDark ? AppColors.white : AppColors.darkInk);
    final borderColor = isSelected
        ? selectedColor
        : (isDark ? AppColors.borderDark : AppColors.borderMedium);

    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderColor, width: 1),
        ),
        child: Text(
          label,
          style: AppTextStyles.bodySmall.copyWith(
            fontWeight: FontWeight.w500,
            color: fg,
          ),
        ),
      ),
    );
  }
}

