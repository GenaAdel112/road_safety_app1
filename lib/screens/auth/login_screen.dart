import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/data/api_client.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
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

  @override
  void dispose() {
    _identifierController.dispose();
    _passwordController.dispose();
    super.dispose();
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
      );
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.mainShell,
        (_) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      final msg = e.statusCode == 404
          ? AppStrings.byBool(
              ar,
              'This email or account is not registered. Please sign up first.',
              'هذا البريد الإلكتروني غير مسجل في قاعدة البيانات. يرجى إنشاء حساب أولاً.',
            )
          : e.statusCode == 401
              ? AppStrings.byBool(
                  ar,
                  'Incorrect password. Please try again.',
                  'كلمة المرور غير صحيحة. حاول مرة أخرى.',
                )
              : e.message;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(msg)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(
              AppStrings.byBool(
                ar,
                'Could not connect to the server. Please check your internet connection.',
                'تعذر الاتصال بالسيرفر. تأكد من اتصالك بالإنترنت.',
              ),
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = AppStateScope.of(context).isArabicHint;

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
                      AuthFormField(
                        label: AppStrings.emailOrPhone(ar),
                        hintText: 'Example@gmail.com',
                        controller: _identifierController,
                        validator: (v) => AppValidators.validateEmailOrPhone(
                          v,
                          isArabic: ar,
                        ),
                      ),
                      const SizedBox(height: 16),
                      AuthFormField(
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
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton(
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
                      ),
                      const SizedBox(height: 96),
                      Center(
                        child: AppButton(
                          label: AppStrings.login(ar),
                          width: 210,
                          onPressed: _submit,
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
