import 'package:flutter/material.dart';
import 'package:road_safety_app/data/api_client.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/utils/app_validators.dart';
import 'package:road_safety_app/widgets/app_asset_image.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';
import 'package:road_safety_app/widgets/app_text_fields.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  late final TextEditingController _cityController;

  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_initialized) {
      _initialized = true;
      final appState = AppStateScope.of(context);
      final user = appState.user;
      final ar = appState.isArabicHint;
      _nameController = TextEditingController(
        text: user.fullName == 'Your Name'
            ? (ar ? 'اسم السائق' : 'John Doe')
            : user.fullName,
      );
      _emailController = TextEditingController(text: user.email);
      _phoneController = TextEditingController(text: user.phoneNumber);
      _cityController = TextEditingController(
        text: user.city == 'Aswan' && ar ? 'أسوان' : user.city,
      );
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _cityController.dispose();
    super.dispose();
  }

  Future<void> _openChangePasswordSheet(bool ar) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).brightness == Brightness.dark
          ? AppColors.cardDark
          : AppColors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (_) => _ChangePasswordSheet(ar: ar),
    );
  }

  Future<void> _save() async {
    final ar = AppStateScope.of(context).isArabicHint;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final ok = await AppStateScope.of(context).updateProfileAsync(
      fullName: _nameController.text,
      password: '',
      email: _emailController.text,
      phoneNumber: _phoneController.text,
      city: _cityController.text,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          backgroundColor: ok ? AppColors.verifiedGreen : AppColors.accentRed,
          content: Text(
            ok
                ? AppStrings.byBool(
                    ar,
                    'Profile updated successfully!',
                    'تم تحديث الملف الشخصي بنجاح!',
                  )
                : AppStrings.byBool(
                    ar,
                    'Failed to update profile in database.',
                    'فشل تحديث الملف الشخصي في قاعدة البيانات.',
                  ),
          ),
        ),
      );
    if (ok) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const RoadSafetyAppBar(),
            ScreenBackHeader(
              title: AppStrings.editProfile(ar),
              titleColor: AppColors.titleGold,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(28, 6, 28, 24),
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      ProfileAvatarWidget(
                        avatarAssetPath: appState.user.avatarAssetPath,
                        size: 106,
                        showEditBadge: true,
                        onTap: () => Navigator.pushNamed(
                          context,
                          AppRoutes.editProfilePhoto,
                        ),
                      ),
                      const SizedBox(height: 18),
                      OutlinedAppField(
                        label: AppStrings.fullName(ar),
                        hintText: AppStrings.byBool(ar, 'John Doe', 'الاسم الكامل'),
                        controller: _nameController,
                        validator: (v) => AppValidators.validateRequired(
                          v,
                          emptyMessage: AppStrings.byBool(
                            ar,
                            'Enter your name',
                            'أدخل اسمك',
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedAppField(
                        label: AppStrings.email(ar),
                        hintText: 'johndoe@gmail.com',
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        validator: (v) =>
                            AppValidators.validateEmail(v, isArabic: ar),
                      ),
                      const SizedBox(height: 12),
                      OutlinedAppField(
                        label: AppStrings.phoneNumber(ar),
                        hintText: '+123 567 89000',
                        controller: _phoneController,
                        keyboardType: TextInputType.phone,
                      ),
                      const SizedBox(height: 12),
                      OutlinedAppField(
                        label: AppStrings.city(ar),
                        hintText: AppStrings.byBool(ar, 'Aswan', 'أسوان'),
                        controller: _cityController,
                      ),
                      const SizedBox(height: 14),
                      Align(
                        alignment: AlignmentDirectional.centerEnd,
                        child: TextButton.icon(
                          onPressed: () => _openChangePasswordSheet(ar),
                          icon: const Icon(Icons.lock_reset_rounded, size: 18),
                          label: Text(AppStrings.resetPassword(ar)),
                        ),
                      ),
                      const SizedBox(height: 14),
                      AppButton(
                        label: AppStrings.byBool(
                          ar,
                          'Update Profile',
                          'تحديث الملف الشخصي',
                        ),
                        width: 210,
                        onPressed: _save,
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

class _ChangePasswordSheet extends StatefulWidget {
  const _ChangePasswordSheet({required this.ar});

  final bool ar;

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  final _oldCtrl = TextEditingController();
  final _newCtrl = TextEditingController();
  final _confirmCtrl = TextEditingController();
  bool _submitting = false;

  @override
  void dispose() {
    _oldCtrl.dispose();
    _newCtrl.dispose();
    _confirmCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting || !(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _submitting = true);
    final ar = widget.ar;
    try {
      await AppStateScope.of(context).changePasswordAsync(
        oldPassword: _oldCtrl.text,
        newPassword: _newCtrl.text,
      );
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: AppColors.verifiedGreen,
            content: Text(
              ar
                  ? 'تم تغيير كلمة المرور بنجاح!'
                  : 'Password updated successfully!',
            ),
          ),
        );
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
              ar ? 'فشل تحديث كلمة المرور.' : 'Failed to update password.',
            ),
          ),
        );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ar = widget.ar;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 18, 24, 24 + bottomInset),
      child: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                AppStrings.resetPassword(ar),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 14),
              OutlinedAppField(
                label: AppStrings.oldPassword(ar),
                hintText: '*************',
                controller: _oldCtrl,
                isPassword: true,
                validator: (v) => AppValidators.validateRequired(
                  v,
                  emptyMessage: ar
                      ? 'أدخل كلمة المرور القديمة'
                      : 'Enter your old password',
                ),
              ),
              const SizedBox(height: 12),
              OutlinedAppField(
                label: AppStrings.newPassword(ar),
                hintText: '*************',
                controller: _newCtrl,
                isPassword: true,
                validator: (v) =>
                    AppValidators.validatePassword(v, isArabic: ar),
              ),
              const SizedBox(height: 12),
              OutlinedAppField(
                label: AppStrings.confirmNewPassword(ar),
                hintText: '*************',
                controller: _confirmCtrl,
                isPassword: true,
                validator: (v) => v != _newCtrl.text
                    ? (ar
                        ? 'كلمتا المرور غير متطابقتين'
                        : 'Passwords do not match')
                    : null,
              ),
              const SizedBox(height: 18),
              AppButton(
                label: _submitting
                    ? (ar ? 'جاري التحديث...' : 'Updating...')
                    : AppStrings.resetPassword(ar),
                onPressed: _submitting ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
