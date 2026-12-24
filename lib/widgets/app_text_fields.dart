import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';

/// Yellow-tinted rounded text field used on Login, Sign Up, and Forget Password.
class AuthFormField extends StatefulWidget {
  const AuthFormField({
    super.key,
    required this.label,
    required this.hintText,
    required this.controller,
    this.isPassword = false,
    this.keyboardType = TextInputType.text,
    this.validator,
    this.readOnly = false,
    this.onTap,
    this.suffixIcon,
    this.height = AppDimensions.authFieldHeight,
  });

  final String label;
  final String hintText;
  final TextEditingController controller;
  final bool isPassword;
  final TextInputType keyboardType;
  final String? Function(String?)? validator;
  final bool readOnly;
  final VoidCallback? onTap;
  final Widget? suffixIcon;
  final double height;

  @override
  State<AuthFormField> createState() => _AuthFormFieldState();
}

class _AuthFormFieldState extends State<AuthFormField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final forceLtrInput = widget.isPassword ||
        widget.keyboardType == TextInputType.emailAddress ||
        widget.keyboardType == TextInputType.phone ||
        widget.keyboardType == TextInputType.datetime;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.label,
          style: AppTextStyles.fieldLabel.copyWith(
            color: isDark ? AppColors.white : AppColors.secondary,
          ),
        ),
        const SizedBox(height: 6),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 1),
          child: TextFormField(
            controller: widget.controller,
            obscureText: widget.isPassword ? _obscure : false,
            keyboardType: widget.keyboardType,
            readOnly: widget.readOnly,
            onTap: widget.onTap,
            validator: widget.validator,
            textDirection: forceLtrInput
                ? TextDirection.ltr
                : (isRtl ? TextDirection.rtl : TextDirection.ltr),
            textAlign: isRtl ? TextAlign.right : TextAlign.left,
            style: AppTextStyles.bodyMedium.copyWith(
              color: isDark ? AppColors.white : AppColors.secondary,
            ),
            decoration: InputDecoration(
              hintText: widget.hintText,
              hintStyle: AppTextStyles.buttonText.copyWith(
                color: isDark ? AppColors.mutedLightText : AppColors.inputHint,
              ),
              filled: true,
              fillColor: isDark
                  ? AppColors.primary.withValues(alpha: 0.25)
                  : AppColors.authFieldFill,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 11,
              ),
              suffixIcon: widget.isPassword
                  ? IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 20,
                        color:
                            isDark ? AppColors.white : AppColors.inputHint,
                      ),
                    )
                  : widget.suffixIcon,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
                borderSide: BorderSide(
                  color: isDark ? AppColors.primary : AppColors.secondary,
                  width: 1.2,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
                borderSide: BorderSide(
                  color: isDark ? AppColors.primary : AppColors.secondary,
                  width: 1.2,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
                borderSide: const BorderSide(
                  color: AppColors.secondary,
                  width: 1.5,
                ),
              ),
              errorBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppDimensions.radiusInput),
                borderSide: const BorderSide(
                  color: AppColors.accentRed,
                  width: 1.2,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Outlined white text field used on Edit Profile, Report Hazard, and Create Post.
class OutlinedAppField extends StatefulWidget {
  const OutlinedAppField({
    super.key,
    required this.label,
    required this.hintText,
    required this.controller,
    this.isPassword = false,
    this.maxLines = 1,
    this.keyboardType = TextInputType.text,
    this.validator,
    this.borderRadius = AppDimensions.radiusInput,
  });

  final String label;
  final String hintText;
  final TextEditingController controller;
  final bool isPassword;
  final int maxLines;
  final TextInputType keyboardType;
  final String? Function(String?)? validator;
  final double borderRadius;

  @override
  State<OutlinedAppField> createState() => _OutlinedAppFieldState();
}

class _OutlinedAppFieldState extends State<OutlinedAppField> {
  bool _obscure = true;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final isRtl = Directionality.of(context) == TextDirection.rtl;
    final forceLtrInput = widget.isPassword ||
        widget.keyboardType == TextInputType.emailAddress ||
        widget.keyboardType == TextInputType.phone;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (widget.label.isNotEmpty) ...[
          Text(
            widget.label,
            style: AppTextStyles.bodyMedium.copyWith(
              color: isDark ? AppColors.white : AppColors.darkInk,
            ),
          ),
          const SizedBox(height: 6),
        ],
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 1),
          child: TextFormField(
            controller: widget.controller,
            obscureText: widget.isPassword ? _obscure : false,
            maxLines: widget.isPassword ? 1 : widget.maxLines,
            keyboardType: widget.keyboardType,
            validator: widget.validator,
            textDirection: forceLtrInput
                ? TextDirection.ltr
                : (isRtl ? TextDirection.rtl : TextDirection.ltr),
            textAlign: isRtl ? TextAlign.right : TextAlign.left,
            style: AppTextStyles.bodyMedium.copyWith(
              color: isDark ? AppColors.white : AppColors.darkInk,
            ),
            decoration: InputDecoration(
              hintText: widget.hintText,
              hintStyle: AppTextStyles.bodyRegular.copyWith(
                color: isDark ? AppColors.mutedLightText : AppColors.mutedSlate,
              ),
              filled: true,
              fillColor: isDark ? AppColors.cardDark : AppColors.white,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              suffixIcon: widget.isPassword
                  ? IconButton(
                      onPressed: () => setState(() => _obscure = !_obscure),
                      icon: Icon(
                        _obscure
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                        size: 20,
                        color: AppColors.mutedSlate,
                      ),
                    )
                  : null,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(widget.borderRadius),
                borderSide: BorderSide(
                  color: isDark ? AppColors.borderDark : AppColors.borderMedium,
                  width: 1.2,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(widget.borderRadius),
                borderSide: BorderSide(
                  color: isDark ? AppColors.borderDark : AppColors.borderMedium,
                  width: 1.2,
                ),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(widget.borderRadius),
                borderSide: const BorderSide(
                  color: AppColors.primary,
                  width: 1.4,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

