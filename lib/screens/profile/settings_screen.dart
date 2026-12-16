import 'package:flutter/material.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/routes/app_routes.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';
import 'package:road_safety_app/widgets/setting_switch_tile.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _confirmAccountAction(
    BuildContext context, {
    required String title,
    required String message,
    required String actionLabel,
    required bool isPermanent,
    required bool ar,
  }) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(AppStrings.byBool(ar, 'Cancel', 'إلغاء')),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(
              actionLabel,
              style: TextStyle(
                color: isPermanent ? AppColors.deleteText : AppColors.darkInk,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && context.mounted) {
      final ok = await AppStateScope.of(context).deleteAccountAsync();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            backgroundColor: ok ? AppColors.verifiedGreen : AppColors.accentRed,
            content: Text(
              ok
                  ? AppStrings.byBool(
                      ar,
                      'Account deleted permanently.',
                      'تم حذف الحساب نهائيًا.',
                    )
                  : AppStrings.byBool(
                      ar,
                      'Failed to delete account. Please try again.',
                      'فشل حذف الحساب. حاول مرة أخرى.',
                    ),
            ),
          ),
        );
      if (ok) {
        Navigator.pushNamedAndRemoveUntil(
          context,
          AppRoutes.welcome,
          (_) => false,
        );
      }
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
            const RoadSafetyAppBar(),
            ScreenBackHeader(
              title: AppStrings.settings(ar),
              titleColor: AppColors.titleGold,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Column(
                  children: [
                    SettingSwitchTile(
                      title: AppStrings.byBool(
                        ar,
                        'Nearby hazard alerts',
                        'تنبيهات المخاطر القريبة',
                      ),
                      subtitle: AppStrings.byBool(
                        ar,
                        'Notify me about hazards on the current route',
                        'أبلغني عن المخاطر في المسار الحالي',
                      ),
                      value: appState.nearbyHazardAlerts,
                      onChanged: (v) =>
                          appState.toggleSetting('nearbyHazardAlerts', v),
                    ),
                    const SizedBox(height: 8),
                    SettingSwitchTile(
                      title: AppStrings.byBool(
                        ar,
                        'Vision detection',
                        'كشف الرؤية الحاسوبية',
                      ),
                      subtitle: AppStrings.byBool(
                        ar,
                        'Simulated CNN camera detection',
                        'كشف محاكى بكاميرا CNN',
                      ),
                      value: appState.visionDetection,
                      onChanged: (v) =>
                          appState.toggleSetting('visionDetection', v),
                    ),
                    const SizedBox(height: 8),
                    SettingSwitchTile(
                      title: AppStrings.byBool(
                        ar,
                        'Motion verification',
                        'التحقق بالحركة',
                      ),
                      subtitle: AppStrings.byBool(
                        ar,
                        'Accelerometer and gyroscope validation',
                        'التحقق عبر مستشعرات التسارع والدوران',
                      ),
                      value: appState.motionVerification,
                      onChanged: (v) =>
                          appState.toggleSetting('motionVerification', v),
                    ),
                    const SizedBox(height: 8),
                    SettingSwitchTile(
                      title: AppStrings.byBool(
                        ar,
                        'Low data mode',
                        'وضع توفير البيانات',
                      ),
                      subtitle: AppStrings.byBool(
                        ar,
                        'Reduce map and media usage',
                        'تقليل استهلاك الخرائط والوسائط',
                      ),
                      value: appState.lowDataMode,
                      onChanged: (v) =>
                          appState.toggleSetting('lowDataMode', v),
                    ),
                    const SizedBox(height: 8),
                    SettingSwitchTile(
                      title: AppStrings.byBool(
                        ar,
                        'Anonymize hazard reports',
                        'إخفاء الهوية في البلاغات',
                      ),
                      subtitle: AppStrings.byBool(
                        ar,
                        'Hide your name on public map hazard pins',
                        'إخفاء اسمك على دبابيس المخاطر العامة',
                      ),
                      value: appState.anonymizeHazardReports,
                      onChanged: (v) =>
                          appState.toggleSetting('anonymizeHazardReports', v),
                    ),
                    const SizedBox(height: 8),
                    SettingSwitchTile(
                      title: AppStrings.byBool(
                        ar,
                        'Show verified badge',
                        'إظهار شارة التوثيق',
                      ),
                      subtitle: AppStrings.byBool(
                        ar,
                        'Display your Verified Driver badge on posts',
                        'عرض شارة السائق الموثق على منشوراتك',
                      ),
                      value: appState.showVerifiedBadge,
                      onChanged: (v) =>
                          appState.toggleSetting('showVerifiedBadge', v),
                    ),
                    const SizedBox(height: 8),
                    SettingSwitchTile(
                      title: AppStrings.byBool(
                        ar,
                        'Location history',
                        'سجل المواقع',
                      ),
                      subtitle: AppStrings.byBool(
                        ar,
                        'Store recent route history for faster alerts',
                        'حفظ سجل المسارات لتنبيهات أسرع',
                      ),
                      value: appState.locationHistory,
                      onChanged: (v) =>
                          appState.toggleSetting('locationHistory', v),
                    ),
                    const SizedBox(height: 14),
                    Divider(
                      color: isDark
                          ? AppColors.borderDark
                          : AppColors.borderMedium,
                    ),
                    const SizedBox(height: 12),
                    AppButton(
                      label: AppStrings.byBool(
                        ar,
                        'Delete Account Permanently',
                        'حذف الحساب نهائيًا',
                      ),
                      borderRadius: 24,
                      variant: AppButtonVariant.destructiveRed,
                      onPressed: () => _confirmAccountAction(
                        context,
                        title: AppStrings.byBool(
                          ar,
                          'Delete Account Permanently',
                          'حذف الحساب نهائيًا',
                        ),
                        message: AppStrings.byBool(
                          ar,
                          'This will permanently delete your account and all posts from the database.',
                          'سيتم حذف حسابك وجميع منشوراتك نهائيًا من قاعدة البيانات.',
                        ),
                        actionLabel: AppStrings.byBool(ar, 'Delete', 'حذف'),
                        isPermanent: true,
                        ar: ar,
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
