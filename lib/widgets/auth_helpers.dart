import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_facebook_auth/flutter_facebook_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:road_safety_app/config/api_config.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/utils/app_feedback.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';

/// Shared Google + Facebook social login row used on Login & Sign Up screens.
class SocialAuthRow extends StatelessWidget {
  const SocialAuthRow({
    super.key,
    required this.onProviderTap,
  });

  final ValueChanged<String> onProviderTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ar = AppStateScope.of(context).isArabicHint;
    return Column(
      children: [
        Text(
          AppStrings.orContinueWith(ar),
          style: AppTextStyles.bodySmall.copyWith(
            fontWeight: FontWeight.w300,
            color: isDark ? AppColors.mutedLightText : AppColors.darkInk,
          ),
        ),
        const SizedBox(height: 14),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _SocialCircleButton(
              label: 'G',
              onTap: () => onProviderTap('Google'),
            ),
            const SizedBox(width: 18),
            _SocialCircleButton(
              label: 'f',
              isFacebook: true,
              onTap: () => onProviderTap('Facebook'),
            ),
          ],
        ),
      ],
    );
  }
}

class _SocialCircleButton extends StatelessWidget {
  const _SocialCircleButton({
    required this.label,
    required this.onTap,
    this.isFacebook = false,
  });

  final String label;
  final VoidCallback onTap;
  final bool isFacebook;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: AppColors.authFieldFill,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.secondary, width: 1.8),
        ),
        alignment: Alignment.center,
        child: isFacebook
            ? Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.secondary, width: 1.5),
                ),
                alignment: Alignment.center,
                child: const Text(
                  'f',
                  style: TextStyle(
                    fontFamily: AppTextStyles.fontFamily,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AppColors.secondary,
                  ),
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontFamily: AppTextStyles.fontFamily,
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: AppColors.secondary,
                ),
              ),
      ),
    );
  }
}

/// Shared bottom auth prompt link ("already have an account? Log in" etc.).
class AuthFooterLink extends StatelessWidget {
  const AuthFooterLink({
    super.key,
    required this.prefixText,
    required this.actionText,
    required this.onTap,
  });

  final String prefixText;
  final String actionText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: RichText(
        textAlign: TextAlign.center,
        text: TextSpan(
          style: AppTextStyles.bodySmall.copyWith(
            color: isDark ? AppColors.mutedLightText : AppColors.secondary,
          ),
          children: [
            TextSpan(text: prefixText),
            TextSpan(
              text: actionText,
              style: const TextStyle(
                color: AppColors.primary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Recessed pill OTP slot matching the Figma inner-shadow grey oval capsules.
class RecessedOtpCapsule extends StatelessWidget {
  const RecessedOtpCapsule({
    super.key,
    required this.child,
    this.isHighlighted = false,
  });

  final Widget child;
  final bool isHighlighted;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      width: 46,
      height: 78,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(23),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: isDark
              ? const [Color(0xFF1A202A), Color(0xFF232A36), Color(0xFF28303E)]
              : const [Color(0xFFCCCCCC), Color(0xFFEBEBEB), Color(0xFFF0F0F0)],
          stops: const [0.0, 0.16, 1.0],
        ),
        border: Border.all(
          color: isHighlighted
              ? AppColors.primary
              : (isDark ? AppColors.borderDark : const Color(0xFFDADADA)),
          width: isHighlighted ? 1.8 : 0.8,
        ),
      ),
      alignment: Alignment.center,
      child: child,
    );
  }
}

/// Shared layout for Check Email, Check Email (Success), and Check Email (Failed).
class CheckEmailTemplate extends StatelessWidget {
  const CheckEmailTemplate({
    super.key,
    required this.otpSlotBuilder,
    required this.onConfirmPressed,
    required this.onResendPressed,
    this.statusMessage,
    this.statusColor,
    this.subtitleOverride,
    this.confirmLabelOverride,
    this.isBusy = false,
  });

  final Widget Function(int index) otpSlotBuilder;
  final VoidCallback onConfirmPressed;
  final VoidCallback onResendPressed;
  final String? statusMessage;
  final Color? statusColor;
  final String? subtitleOverride;
  final String? confirmLabelOverride;
  final bool isBusy;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ar = AppStateScope.of(context).isArabicHint;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenBackHeader(
              title: AppStrings.forgetPasswordTitle(ar),
              backIconColor: AppColors.primary,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding:
                    const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                child: Column(
                  children: [
                    const SizedBox(height: 16),
                    Container(
                      width: 82,
                      height: 82,
                      decoration: BoxDecoration(
                        color: AppColors.primary,
                        shape: BoxShape.circle,
                        border:
                            Border.all(color: AppColors.secondary, width: 1.2),
                      ),
                      child: const Icon(
                        Icons.mark_email_read_outlined,
                        size: 38,
                        color: AppColors.secondary,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppStrings.checkInbox(ar),
                      style: AppTextStyles.sectionTitle.copyWith(
                        fontWeight: FontWeight.w500,
                        color: isDark ? AppColors.white : AppColors.secondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      subtitleOverride ?? AppStrings.otpSubtitle(ar),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.bodySmall.copyWith(
                        height: 1.6,
                        color: isDark
                            ? AppColors.mutedLightText
                            : AppColors.secondary,
                      ),
                    ),
                    const SizedBox(height: 28),
                    Directionality(
                      textDirection: TextDirection.ltr,
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: List.generate(6, otpSlotBuilder),
                      ),
                    ),
                    if (statusMessage != null) ...[
                      const SizedBox(height: 24),
                      Text(
                        statusMessage!,
                        textAlign: TextAlign.center,
                        style: AppTextStyles.cardTitle.copyWith(
                          color: statusColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ] else
                      const SizedBox(height: 48),
                    const SizedBox(height: 60),
                    AppButton(
                      label: confirmLabelOverride ??
                          AppStrings.confirmNewPassword(ar),
                      width: 225,
                      onPressed: isBusy ? null : onConfirmPressed,
                    ),
                    const SizedBox(height: 14),
                    TextButton(
                      onPressed: onResendPressed,
                      child: Text(
                        AppStrings.resendCode(ar),
                        style: AppTextStyles.bodySmall.copyWith(
                          fontWeight: FontWeight.w500,
                          color:
                              isDark ? AppColors.white : AppColors.secondary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 36),
                    AuthFooterLink(
                      prefixText: AppStrings.rememberedPassword(ar),
                      actionText: AppStrings.login(ar),
                      onTap: () => Navigator.pushNamedAndRemoveUntil(
                        context,
                        AppRoutes.login,
                        (route) => route.settings.name == AppRoutes.welcome,
                      ),
                    ),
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

final GoogleSignIn _googleSignIn = GoogleSignIn(
  scopes: const ['email', 'profile'],
  serverClientId: ApiConfig.googleWebClientId,
);

/// Launches native Google Sign-In or Facebook Login SDK and verifies the
/// OAuth token directly on the backend so only real verified accounts succeed.
Future<void> completeSocialAuth(BuildContext context, String provider) async {
  final appState = AppStateScope.of(context);
  final ar = appState.isArabicHint;

  try {
    String? idToken;
    String? accessToken;

    if (provider.toLowerCase() == 'google') {
      // Force account chooser to appear so user can pick any Google account on device
      await _googleSignIn.signOut();
      final account = await _googleSignIn.signIn();
      if (account == null) return; // User cancelled native picker
      final auth = await account.authentication;
      idToken = auth.idToken;
      accessToken = auth.accessToken;
      if ((idToken == null || idToken.isEmpty) &&
          (accessToken == null || accessToken.isEmpty)) {
        if (!context.mounted) return;
        AppFeedback.showError(
          context,
          ar
              ? 'تعذر التحقق من حساب جوجل. يرجى المحاولة مرة أخرى.'
              : 'Could not verify your Google account token. Please try again.',
        );
        return;
      }
    } else if (provider.toLowerCase() == 'facebook') {
      final result = await FacebookAuth.instance.login(
        permissions: const ['email', 'public_profile'],
      );
      if (result.status == LoginStatus.cancelled) return;
      if (result.status != LoginStatus.success || result.accessToken == null) {
        if (!context.mounted) return;
        AppFeedback.showError(
          context,
          result.message ??
              (ar
                  ? 'فشل تسجيل الدخول عبر فيسبوك.'
                  : 'Facebook login failed.'),
        );
        return;
      }
      accessToken = result.accessToken!.tokenString;
      final userData = await FacebookAuth.instance.getUserData(
        fields: 'name,email,id',
      );
      final email = userData['email']?.toString();
      if (email == null || email.trim().isEmpty) {
        if (!context.mounted) return;
        AppFeedback.showError(
          context,
          ar
              ? 'يجب أن يحتوي حساب فيسبوك على بريد إلكتروني موثق لتسجيل الدخول.'
              : 'Your Facebook account must provide a verified email address.',
        );
        return;
      }
    }

    if (!context.mounted) return;

    await appState.socialLoginAsync(
      provider: provider,
      idToken: idToken,
      accessToken: accessToken,
    );

    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(
      context,
      AppRoutes.mainShell,
      (_) => false,
    );
  } on PlatformException catch (e) {
    if (!context.mounted) return;
    final detail = (e.message ?? e.code).trim();
    final lower = detail.toLowerCase();
    final String msg;
    if (lower.contains('cannot masquerade') || lower.contains('9510193')) {
      msg = ar
          ? 'لا يمكن تشغيل تسجيل دخول جوجل داخل تطبيق مستنسخ أو مجلد آمن (Work Profile / Dual App). افتح النسخة الأساسية من التطبيق وجرّب مرة أخرى.'
          : 'Google Sign-In cannot run inside a cloned app, Dual App, or Work Profile. Please open the main installed app and try again.';
    } else if (e.code == 'sign_in_failed' &&
        (detail.contains('ApiException: 10') || detail.contains(': 10'))) {
      msg = ar
          ? 'إعداد Google Sign-In غير مكتمل لهذا التطبيق (خطأ 10: تأكد من إضافة بصمة SHA-1 واسم الحزمة com.example.road_safety_app في Google Cloud Console).'
          : 'Google Sign-In is not configured for this build (Error 10: add your SHA-1 fingerprint and package com.example.road_safety_app in Google Cloud Console).';
    } else if (e.code == 'sign_in_failed') {
      msg = ar
          ? 'تعذر تسجيل الدخول بجوجل ($detail).'
          : 'Google Sign-In failed ($detail).';
    } else {
      msg = AppErrorMapper.friendlyMessage(e, isArabic: ar);
    }
    AppFeedback.showError(context, msg, duration: const Duration(seconds: 4));
  } catch (e) {
    if (!context.mounted) return;
    AppFeedback.showFromError(context, e, isArabic: ar);
  }
}
