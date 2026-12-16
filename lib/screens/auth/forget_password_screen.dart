import 'package:flutter/material.dart';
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

class ForgetPasswordScreen extends StatefulWidget {
  const ForgetPasswordScreen({super.key});

  @override
  State<ForgetPasswordScreen> createState() => _ForgetPasswordScreenState();
}

class _ForgetPasswordScreenState extends State<ForgetPasswordScreen> {
  final _phoneFormKey = GlobalKey<FormState>();
  final _resetFormKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _newPasswordController = TextEditingController();
  final _confirmController = TextEditingController();

  bool _phoneVerified = false;
  bool _isBusy = false;
  String _matchedName = '';

  @override
  void dispose() {
    _phoneController.dispose();
    _newPasswordController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  Future<void> _verifyPhone() async {
    if (_isBusy || !(_phoneFormKey.currentState?.validate() ?? false)) return;
    final ar = AppStateScope.of(context).isArabicHint;
    setState(() => _isBusy = true);
    try {
      final name = await AppStateScope.of(context)
          .verifyForgotPhoneAsync(_phoneController.text);
      if (!mounted) return;
      setState(() {
        _phoneVerified = true;
        _matchedName = name;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.accentRed,
            content: Text(
              e.statusCode == 404
                  ? AppStrings.byBool(
                      ar,
                      'Phone number is not registered in our database.',
                      'رقم الهاتف غير مسجل في قاعدة البيانات.',
                    )
                  : e.message,
            ),
          ),
        );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.accentRed,
            content: Text(
              AppStrings.byBool(
                ar,
                'Could not verify phone number.',
                'تعذر التحقق من رقم الهاتف.',
              ),
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  Future<void> _updatePassword() async {
    if (_isBusy || !(_resetFormKey.currentState?.validate() ?? false)) return;
    final ar = AppStateScope.of(context).isArabicHint;
    setState(() => _isBusy = true);
    try {
      await AppStateScope.of(context).resetForgotPasswordAsync(
        phoneNumber: _phoneController.text,
        newPassword: _newPasswordController.text,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.verifiedGreen,
            content: Text(
              AppStrings.byBool(
                ar,
                'Password updated! You can now log in.',
                'تم تحديث كلمة المرور! يمكنك تسجيل الدخول الآن.',
              ),
            ),
          ),
        );
      Navigator.pushReplacementNamed(context, AppRoutes.login);
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.accentRed,
            content: Text(e.message),
          ),
        );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.accentRed,
            content: Text(
              AppStrings.byBool(
                ar,
                'Failed to reset password.',
                'فشل تحديث كلمة المرور.',
              ),
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _isBusy = false);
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
                      _phoneVerified
                          ? AppStrings.byBool(
                              ar,
                              'Verified ${_matchedName.isNotEmpty ? _matchedName : 'account'}. Enter your new password below.',
                              'تم التحقق من الحساب ${_matchedName.isNotEmpty ? _matchedName : ''}. أدخل كلمة المرور الجديدة.',
                            )
                          : AppStrings.byBool(
                              ar,
                              'Enter your registered phone number to verify your account.',
                              'أدخل رقم الهاتف المسجل في حسابك للتحقق من الهوية.',
                            ),
                      style: AppTextStyles.bodySmall,
                    ),
                    const SizedBox(height: 22),
                    if (!_phoneVerified)
                      Form(
                        key: _phoneFormKey,
                        child: Column(
                          children: [
                            AuthFormField(
                              label: AppStrings.phoneNumber(ar),
                              hintText: '+20 1012345678',
                              controller: _phoneController,
                              keyboardType: TextInputType.phone,
                              validator: (v) => (v == null || v.trim().length < 7)
                                  ? AppStrings.byBool(
                                      ar,
                                      'Enter a valid phone number',
                                      'أدخل رقم هاتف صحيحًا',
                                    )
                                  : null,
                            ),
                            const SizedBox(height: 28),
                            Center(
                              child: AppButton(
                                label: _isBusy
                                    ? AppStrings.byBool(
                                        ar, 'Checking...', 'جاري التحقق...')
                                    : AppStrings.byBool(
                                        ar, 'Verify Phone', 'تحقق من الرقم'),
                                width: 225,
                                onPressed: _isBusy ? null : _verifyPhone,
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
