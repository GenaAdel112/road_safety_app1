import 'package:flutter/material.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/widgets/auth_helpers.dart';

class CheckEmailSuccessScreen extends StatelessWidget {
  const CheckEmailSuccessScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ar = AppStateScope.of(context).isArabicHint;
    final rawArgs = ModalRoute.of(context)?.settings.arguments;
    final args = rawArgs is Map<String, dynamic> ? rawArgs : null;

    return CheckEmailTemplate(
      statusMessage: AppStrings.codeSuccess(ar),
      statusColor: AppColors.verifiedGreen,
      confirmLabelOverride: AppStrings.byBool(
        ar,
        'Set New Password',
        'تعيين كلمة المرور الجديدة',
      ),
      otpSlotBuilder: (_) => RecessedOtpCapsule(
        child: Icon(
          Icons.check_rounded,
          size: 26,
          color: isDark ? AppColors.white : AppColors.verifiedGreen,
        ),
      ),
      onConfirmPressed: () {
        if (args != null && (args['resetToken'] ?? '').toString().isNotEmpty) {
          Navigator.pushReplacementNamed(
            context,
            AppRoutes.forgetPassword,
            arguments: args,
          );
        } else {
          Navigator.pushNamedAndRemoveUntil(
            context,
            AppRoutes.login,
            (route) => route.settings.name == AppRoutes.welcome,
          );
        }
      },
      onResendPressed: () => Navigator.pop(context),
    );
  }
}

