import 'dart:async';

import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/data/api_client.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/utils/app_feedback.dart';
import 'package:road_safety_app/utils/app_validators.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';
import 'package:road_safety_app/widgets/app_text_fields.dart';
import 'package:road_safety_app/widgets/auth_helpers.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _isSubmitting = false;
  bool _keepLoggedIn = true;
  bool _hydratedDraft = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_hydratedDraft) {
      _hydratedDraft = true;
      final appState = AppStateScope.of(context);
      if (appState.savedLoginIdentifier.isNotEmpty) {
        _identifierController.text = appState.savedLoginIdentifier;
      }
      if (appState.savedLoginPassword.isNotEmpty) {
        _passwordController.text = appState.savedLoginPassword;
      }
      _keepLoggedIn = appState.keepLoggedIn;
      final forcedMsg = appState.consumeForcedLogoutMessage();
      if (forcedMsg != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) AppFeedback.showWarning(context, forcedMsg);
        });
      }
    }
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _persistDraft() {
    final appState = AppStateScope.of(context);
    unawaited(
      appState.saveLoginDraft(
        identifier: _identifierController.text,
        password: _passwordController.text,
        keepLoggedIn: _keepLoggedIn,
      ),
    );
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    setState(() => _isSubmitting = true);

    try {
      await appState.loginAsync(
        identifier: _identifierController.text,
        password: _passwordController.text,
        keepLoggedIn: _keepLoggedIn,
      );
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.mainShell,
        (_) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      final msgLower = e.message.toLowerCase();
      final isSocialRequired = e.code == 'SOCIAL_AUTH_REQUIRED' ||
          msgLower.contains('please sign in with google') ||
          msgLower.contains('please sign in with facebook');
      if (isSocialRequired) {
        final rawProvider = e.fields?['provider']?.toString() ??
            (msgLower.contains('facebook') ? 'facebook' : 'google');
        final providerLabel = rawProvider.toLowerCase() == 'facebook'
            ? 'Facebook'
            : 'Google';
        AppFeedback.showInfo(
          context,
          AppStrings.byBool(
            ar,
            'This account is linked with $providerLabel — opening $providerLabel sign-in.',
            'هذا الحساب مرتبط بـ $providerLabel — جاري المتابعة عبر تسجيل دخول $providerLabel.',
          ),
        );
        await completeSocialAuth(context, providerLabel);
        return;
      }
      AppFeedback.showFromError(context, e, isArabic: ar);
    } catch (e) {
      if (!mounted) return;
      AppFeedback.showFromError(context, e, isArabic: ar);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenBackHeader(
              title: AppStrings.hello(ar),
              titleColor: AppColors.primary,
              backIconColor: AppColors.primary,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(32, 24, 32, 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            AppStrings.welcome(ar),
                            style: AppTextStyles.pageTitle.copyWith(
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Image.asset(
                            AppAssets.smileEmoji,
                            width: 28,
                            height: 28,
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),
                      Focus(
                        onFocusChange: (hasFocus) {
                          if (!hasFocus) _persistDraft();
                        },
                        child: AuthFormField(
                          label: AppStrings.emailOrPhone(ar),
                          hintText: 'Example@gmail.com',
                          controller: _identifierController,
                          validator: (v) => AppValidators.validateEmailOrPhone(
                            v,
                            isArabic: ar,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Focus(
                        onFocusChange: (hasFocus) {
                          if (!hasFocus) _persistDraft();
                        },
                        child: AuthFormField(
                          label: AppStrings.password(ar),
                          hintText: '*************',
                          controller: _passwordController,
                          isPassword: true,
                          validator: (v) => AppValidators.validatePassword(
                            v,
                            isArabic: ar,
                            minLength: 4,
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          SizedBox(
                            width: 24,
                            height: 24,
                            child: Checkbox(
                              value: _keepLoggedIn,
                              onChanged: (v) {
                                final next = v ?? true;
                                setState(() => _keepLoggedIn = next);
                                appState.setKeepLoggedIn(next);
                              },
                            ),
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: GestureDetector(
                              onTap: () {
                                final next = !_keepLoggedIn;
                                setState(() => _keepLoggedIn = next);
                                appState.setKeepLoggedIn(next);
                              },
                              child: Text(
                                AppStrings.byBool(
                                  ar,
                                  'Keep me logged in',
                                  'تذكر تسجيل الدخول',
                                ),
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: isDark
                                      ? AppColors.mutedLightText
                                      : AppColors.secondary,
                                ),
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => Navigator.pushNamed(
                              context,
                              AppRoutes.forgetPassword,
                            ),
                            child: Text(
                              AppStrings.forgetPassword(ar),
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 76),
                      Center(
                        child: AppButton(
                          label: _isSubmitting
                              ? AppStrings.byBool(
                                  ar, 'Logging in...', 'جاري الدخول...')
                              : AppStrings.login(ar),
                          width: 210,
                          onPressed: _isSubmitting ? null : _submit,
                        ),
                      ),
                      const SizedBox(height: 16),
                      Center(
                        child: SocialAuthRow(
                          onProviderTap: (provider) =>
                              completeSocialAuth(context, provider),
                        ),
                      ),
                      const SizedBox(height: 28),
                      Center(
                        child: AuthFooterLink(
                          prefixText: AppStrings.dontHaveAccount(ar),
                          actionText: AppStrings.signUp(ar),
                          onTap: () => Navigator.pushReplacementNamed(
                            context,
                            AppRoutes.signUp,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

