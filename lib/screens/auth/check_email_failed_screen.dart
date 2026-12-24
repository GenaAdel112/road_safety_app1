import 'package:flutter/material.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/widgets/auth_helpers.dart';

class CheckEmailFailedScreen extends StatelessWidget {
  const CheckEmailFailedScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ar = AppStateScope.of(context).isArabicHint;
    final rawArgs = ModalRoute.of(context)?.settings.arguments;
    final customMsg = rawArgs is Map<String, dynamic>
        ? rawArgs['message']?.toString()
        : null;

    return CheckEmailTemplate(
      statusMessage: customMsg ?? AppStrings.codeFailed(ar),
      statusColor: AppColors.logoutRed,
      confirmLabelOverride: AppStrings.byBool(ar, 'Try Again', 'حاول مرة أخرى'),
      otpSlotBuilder: (index) => RecessedOtpCapsule(
        isHighlighted: index == 2,
        child: index <= 2
            ? Text(
                '#',
                style: AppTextStyles.pageTitle.copyWith(
                  color: isDark ? AppColors.white : AppColors.mutedSlate,
                ),
              )
            : const SizedBox.shrink(),
      ),
      onConfirmPressed: () => Navigator.pop(context),
      onResendPressed: () => Navigator.pop(context),
    );
  }
}

