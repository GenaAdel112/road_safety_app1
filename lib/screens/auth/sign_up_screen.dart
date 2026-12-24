import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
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


class SignUpScreen extends StatefulWidget {
  const SignUpScreen({super.key});

  @override
  State<SignUpScreen> createState() => _SignUpScreenState();
}

class _SignUpScreenState extends State<SignUpScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _passwordController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _dobController = TextEditingController();
  final _cityController = TextEditingController();

  bool _agreed = false;
  bool _isSubmitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _passwordController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _dobController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  Future<void> _pickDateOfBirth() async {
    final maxDob = AppValidators.maxAllowedDob();
    final firstDate = DateTime(1920, 1, 1);
    final parsed = AppValidators.parseDateOfBirth(_dobController.text);
    DateTime initialDate = parsed ??
        DateTime(DateTime.now().year - 20, DateTime.now().month, DateTime.now().day);
    if (initialDate.isAfter(maxDob)) initialDate = maxDob;
    if (initialDate.isBefore(firstDate)) initialDate = firstDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: maxDob,
      helpText: AppStateScope.of(context).isArabicHint
          ? 'اختر تاريخ الميلاد (أكبر من 16 سنة)'
          : 'Select Date of Birth (must be older than 16)',
    );
    if (picked != null && mounted) {
      final dd = picked.day.toString().padLeft(2, '0');
      final mm = picked.month.toString().padLeft(2, '0');
      final yyyy = picked.year.toString();
      setState(() {
        _dobController.text = '$dd / $mm / $yyyy';
      });
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (!_agreed) {
      AppFeedback.showWarning(
        context,
        AppStrings.byBool(
          ar,
          'Please agree to the Terms of Use and Privacy Policy to continue.',
          'يرجى الموافقة على شروط الاستخدام وسياسة الخصوصية للمتابعة.',
        ),
      );
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await appState.signUpAsync(
        fullName: _nameController.text,
        password: _passwordController.text,
        email: _emailController.text,
        phoneNumber: _phoneController.text,
        dateOfBirth: _dobController.text,
        city: _cityController.text,
      );
      if (!mounted) return;
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.mainShell,
        (_) => false,
      );
    } catch (e) {
      if (!mounted) return;
      AppFeedback.showFromError(context, e, isArabic: ar);
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final ar = AppStateScope.of(context).isArabicHint;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenBackHeader(
              title: AppStrings.newAccount(ar),
              titleColor: AppColors.primary,
              backIconColor: AppColors.primary,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(32, 8, 32, 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      AuthFormField(
                        label: AppStrings.fullName(ar),
                        hintText: AppStrings.byBool(
                          ar,
                          'Put Your Name Here',
                          'اكتب اسمك هنا',
                        ),
                        controller: _nameController,
                        height: AppDimensions.signUpFieldHeight,
                        validator: (v) => AppValidators.validateRequired(
                          v,
                          emptyMessage: AppStrings.byBool(
                            ar,
                            'Enter your full name',
                            'أدخل الاسم الكامل',
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      AuthFormField(
                        label: AppStrings.password(ar),
                        hintText: '*************',
                        controller: _passwordController,
                        isPassword: true,
                        height: AppDimensions.signUpFieldHeight,
                        validator: (v) =>
                            AppValidators.validatePassword(v, isArabic: ar),
                      ),
                      const SizedBox(height: 10),
                      AuthFormField(
                        label: AppStrings.email(ar),
                        hintText: 'Example@gmail.com',
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        height: AppDimensions.signUpFieldHeight,
                        validator: (v) =>
                            AppValidators.validateEmail(v, isArabic: ar),
                      ),
                      const SizedBox(height: 10),
                      AuthFormField(
                        label: AppStrings.phoneNumber(ar),
                        hintText: '+20 1123456789',
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                        height: AppDimensions.signUpFieldHeight,
                        validator: (v) => (v == null || v.trim().length < 7)
                            ? AppStrings.byBool(
                                ar,
                                'Enter a valid phone number',
                                'أدخل رقم هاتف صحيحًا',
                              )
                            : null,
                      ),
                      const SizedBox(height: 10),
                      AuthFormField(
                        label: AppStrings.dateOfBirth(ar),
                        hintText: AppStrings.byBool(
                          ar,
                          'DD / MM / YYYY',
                          'يوم / شهر / سنة',
                        ),
                        controller: _dobController,
                        keyboardType: TextInputType.datetime,
                        height: AppDimensions.signUpFieldHeight,
                        suffixIcon: IconButton(
                          tooltip: AppStrings.byBool(
                            ar,
                            'Select date of birth',
                            'اختر تاريخ الميلاد',
                          ),
                          onPressed: _pickDateOfBirth,
                          icon: Icon(
                            Icons.calendar_month_outlined,
                            size: 20,
                            color: isDark
                                ? AppColors.white
                                : AppColors.inputHint,
                          ),
                        ),
                        validator: (v) =>
                            AppValidators.validateDateOfBirth(v, isArabic: ar),
                      ),
                      const SizedBox(height: 10),
                      AuthFormField(
                        label: AppStrings.city(ar),
                        hintText: AppStrings.byBool(
                          ar,
                          'City Example',
                          'مثال: أسوان',
                        ),
                        controller: _cityController,
                        height: AppDimensions.signUpFieldHeight,
                        validator: (v) => AppValidators.validateRequired(
                          v,
                          emptyMessage: AppStrings.byBool(
                            ar,
                            'Enter your city',
                            'أدخل اسم المدينة',
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          SizedBox(
                            width: 24,
                            height: 24,
                            child: Checkbox(
                              value: _agreed,
                              onChanged: (v) =>
                                  setState(() => _agreed = v ?? false),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: RichText(
                              text: TextSpan(
                                style: AppTextStyles.bodySmall.copyWith(
                                  color: isDark
                                      ? AppColors.mutedLightText
                                      : AppColors.secondary,
                                ),
                                children: [
                                  TextSpan(
                                    text: AppStrings.byBool(
                                      ar,
                                      'I agree to the ',
                                      'أوافق على ',
                                    ),
                                  ),
                                  TextSpan(
                                    text: AppStrings.byBool(
                                      ar,
                                      'Terms of Use',
                                      'شروط الاستخدام',
                                    ),
                                    style: const TextStyle(
                                      color: AppColors.titleGold,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    recognizer: TapGestureRecognizer()
                                      ..onTap = () => Navigator.pushNamed(
                                            context,
                                            AppRoutes.privacyPolicy,
                                          ),
                                  ),
                                  TextSpan(
                                    text: AppStrings.byBool(ar, ' and ', ' و'),
                                  ),
                                  TextSpan(
                                    text: AppStrings.byBool(
                                      ar,
                                      'Privacy Policy.',
                                      'سياسة الخصوصية.',
                                    ),
                                    style: const TextStyle(
                                      color: AppColors.titleGold,
                                      fontWeight: FontWeight.w500,
                                    ),
                                    recognizer: TapGestureRecognizer()
                                      ..onTap = () => Navigator.pushNamed(
                                            context,
                                            AppRoutes.privacyPolicy,
                                          ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      AppButton(
                        label: AppStrings.signUp(ar),
                        width: 210,
                        onPressed: _submit,
                      ),
                      const SizedBox(height: 14),
                      SocialAuthRow(
                        onProviderTap: (provider) =>
                            completeSocialAuth(context, provider),
                      ),
                      const SizedBox(height: 18),
                      AuthFooterLink(
                        prefixText: AppStrings.alreadyHaveAccount(ar),
                        actionText: AppStrings.byBool(ar, 'Log in', 'تسجيل الدخول'),
                        onTap: () => Navigator.pushReplacementNamed(
                          context,
                          AppRoutes.login,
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

