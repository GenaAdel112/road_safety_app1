import 'package:flutter/material.dart';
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

class ForgetPasswordScreen extends StatefulWidget {
  const ForgetPasswordScreen({super.key});

  @override
  State<ForgetPasswordScreen> createState() => _ForgetPasswordScreenState();
}

class _ForgetPasswordScreenState extends State<ForgetPasswordScreen> {
  final _requestFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();
  final _identifierController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _isBusy = false;
  bool _parsedArgs = false;
  String? _resetToken;
  String _verifiedIdentifier = '';
  String _matchedName = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_parsedArgs) {
      _parsedArgs = true;
      final args = ModalRoute.of(context)?.settings.arguments;
      if (args is Map<String, dynamic>) {
        _resetToken = args['resetToken']?.toString();
        _verifiedIdentifier = (args['identifier'] ?? '').toString();
        _matchedName = (args['fullName'] ?? '').toString();
        if (_verifiedIdentifier.isNotEmpty) {
          _identifierController.text = _verifiedIdentifier;
        }
      }
    }
  }

  @override
  void dispose() {
    _identifierController.dispose();
    _newPasswordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _sendOtp() async {
    if (_isBusy || !(_requestFormKey.currentState?.validate() ?? false)) return;
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final identifier = _identifierController.text.trim();
    setState(() => _isBusy = true);
    try {
      final result = await appState.requestForgotOtpAsync(identifier);
      if (!mounted) return;
      AppFeedback.showSuccess(
        context,
        AppStrings.byBool(
          ar,
          'A 6-digit verification code was sent to ${result.maskedEmail}.',
          'تم إرسال رمز تحقق من 6 أرقام إلى ${result.maskedEmail}.',
        ),
      );
      Navigator.pushNamed(
        context,
        AppRoutes.checkEmail,
        arguments: {
          'identifier': identifier,
          'maskedEmail': result.maskedEmail,
          'expiresInMinutes': result.expiresInMinutes,
        },
      );
    } catch (e) {
      if (!mounted) return;
      AppFeedback.showFromError(context, e, isArabic: ar);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _updatePassword() async {
    if (_isBusy || !(_resetFormKey.currentState?.validate() ?? false)) return;
    final token = _resetToken;
    if (token == null || token.isEmpty) return;
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    setState(() => _isBusy = true);
    try {
      await appState.resetForgotPasswordAsync(
        identifier: _verifiedIdentifier,
        resetToken: token,
        newPassword: _newPasswordController.text,
      );
      if (!mounted) return;
      AppFeedback.showSuccess(
        context,
        AppStrings.byBool(
          ar,
          'Password updated! You can now log in with your new password.',
          'تم تحديث كلمة المرور! يمكنك تسجيل الدخول الآن بكلمة المرور الجديدة.',
        ),
      );
      Navigator.pushNamedAndRemoveUntil(
        context,
        AppRoutes.login,
        (route) => route.settings.name == AppRoutes.welcome,
      );
    } catch (e) {
      if (!mounted) return;
      AppFeedback.showFromError(context, e, isArabic: ar);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = AppStateScope.of(context).isArabicHint;
    final hasVerifiedOtp = _resetToken != null && _resetToken!.isNotEmpty;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            ScreenBackHeader(
              title: AppStrings.forgetPasswordTitle(ar),
              titleColor: AppColors.primary,
              backIconColor: AppColors.primary,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(32, 16, 32, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.resetPassword(ar),
                      style: AppTextStyles.pageTitle.copyWith(
                        color: AppColors.primary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      hasVerifiedOtp
                          ? AppStrings.byBool(
                              ar,
                              'OTP verified for ${_matchedName.isNotEmpty ? _matchedName : 'your account'}. Enter your new password below.',
                              'تم التحقق من الرمز لحساب ${_matchedName.isNotEmpty ? _matchedName : ''}. أدخل كلمة المرور الجديدة أدناه.',
                            )
                          : AppStrings.byBool(
                              ar,
                              'Enter your registered email or phone number and we will send a 6-digit OTP code to your email.',
                              'أدخل بريدك الإلكتروني أو رقم هاتفك المسجل وسنرسل لك رمز تحقق OTP من 6 أرقام إلى بريدك.',
                            ),
                      style: AppTextStyles.bodySmall,
                    ),
                    const SizedBox(height: 22),
                    if (!hasVerifiedOtp)
                      Form(
                        key: _requestFormKey,
                        child: Column(
                          children: [
                            AuthFormField(
                              label: AppStrings.emailOrPhone(ar),
                              hintText: 'Example@gmail.com',
                              controller: _identifierController,
                              validator: (v) => AppValidators.validateEmailOrPhone(
                                v,
                                isArabic: ar,
                              ),
                            ),
                            const SizedBox(height: 28),
                            Center(
                              child: AppButton(
                                label: _isBusy
                                    ? AppStrings.byBool(
                                        ar, 'Sending OTP...', 'جاري إرسال الرمز...')
                                    : AppStrings.byBool(
                                        ar, 'Send OTP Code', 'إرسال رمز التحقق'),
                                width: 225,
                                onPressed: _isBusy ? null : _sendOtp,
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      Form(
                        key: _resetFormKey,
                        child: Column(
                          children: [
                            AuthFormField(
                              label: AppStrings.newPassword(ar),
                              hintText: '*************',
                              controller: _newPasswordController,
                              isPassword: true,
                              validator: (v) => AppValidators.validatePassword(
                                v,
                                isArabic: ar,
                                minLength: 8,
                              ),
                            ),
                            const SizedBox(height: 14),
                            AuthFormField(
                              label: AppStrings.confirmNewPassword(ar),
                              hintText: '*************',
                              controller: _confirmController,
                              isPassword: true,
                              validator: (v) => v != _newPasswordController.text
                                  ? AppStrings.byBool(
                                      ar,
                                      'Passwords do not match',
                                      'كلمتا المرور غير متطابقتين',
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 28),
                            Center(
                              child: AppButton(
                                label: _isBusy
                                    ? AppStrings.byBool(
                                        ar, 'Updating...', 'جاري التحديث...')
                                    : AppStrings.byBool(
                                        ar, 'Update Password', 'تحديث كلمة المرور'),
                                width: 225,
                                onPressed: _isBusy ? null : _updatePassword,
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 40),
                    Center(
                      child: AuthFooterLink(
                        prefixText: AppStrings.rememberedPassword(ar),
                        actionText: AppStrings.login(ar),
                        onTap: () => Navigator.pushReplacementNamed(
                          context,
                          AppRoutes.login,
                        ),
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

