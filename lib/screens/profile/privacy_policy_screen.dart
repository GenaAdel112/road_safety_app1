import 'package:flutter/material.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';

class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final ar = AppStateScope.of(context).isArabicHint;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final headingColor = isDark ? AppColors.white : AppColors.darkInk;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const RoadSafetyAppBar(),
            ScreenBackHeader(
              title: AppStrings.privacyPolicy(ar),
              titleColor: AppColors.titleGold,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(26, 8, 26, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppStrings.byBool(
                        ar,
                        'Your road data stays under your control.',
                        'بيانات طريقك تبقى تحت تحكمك الكامل.',
                      ),
                      style: AppTextStyles.screenHeader.copyWith(
                        fontWeight: FontWeight.w700,
                        color: headingColor,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      AppStrings.byBool(
                        ar,
                        'This prototype uses simulated location, speed, camera, accelerometer, and gyroscope readings. It does not access real device sensors or transmit personal information.',
                        'يستخدم هذا النموذج الأولي قراءات محاكاة للموقع والسرعة والكاميرا ومستشعرات الحركة، ولا يصل إلى مستشعرات الجهاز الحقيقية أو يرسل بيانات شخصية.',
                      ),
                      style: AppTextStyles.bodyMedium.copyWith(
                        fontWeight: FontWeight.w400,
                        color: isDark
                            ? AppColors.mutedLightText
                            : AppColors.mutedSlate,
                      ),
                    ),
                    const SizedBox(height: 22),
                    _PolicySection(
                      title: AppStrings.byBool(
                        ar,
                        'Detection data',
                        'بيانات الاكتشاف',
                      ),
                      body: AppStrings.byBool(
                        ar,
                        'In a production version, hazard detections should be minimized, anonymized, and reviewed before being shared publicly.',
                        'في النسخة الإنتاجية يتم تقليل بيانات الاكتشاف وإخفاء الهوية ومراجعتها قبل مشاركتها للعامة.',
                      ),
                      titleColor: headingColor,
                    ),
                    const SizedBox(height: 18),
                    _PolicySection(
                      title: AppStrings.byBool(
                        ar,
                        'Community content',
                        'محتوى المجتمع',
                      ),
                      body: AppStrings.byBool(
                        ar,
                        'Only reports a user intentionally submits should appear in the community feed.',
                        'تظهر في صفحة المجتمع فقط البلاغات التي يرسلها المستخدم بقراره.',
                      ),
                      titleColor: headingColor,
                    ),
                    const SizedBox(height: 18),
                    _PolicySection(
                      title: AppStrings.byBool(ar, 'Terms of use', 'شروط الاستخدام'),
                      body: AppStrings.byBool(
                        ar,
                        'RoadSafety information supports safer driving but never replaces road signs, local rules, or driver attention.',
                        'تدعم معلومات سلامة الطريق القيادة الآمنة ولكنها لا تحل محل إشارات المرور أو القوانين المحلية أو انتباه السائق.',
                      ),
                      titleColor: headingColor,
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

class _PolicySection extends StatelessWidget {
  const _PolicySection({
    required this.title,
    required this.body,
    required this.titleColor,
  });

  final String title;
  final String body;
  final Color titleColor;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppTextStyles.cardTitle.copyWith(color: titleColor),
        ),
        const SizedBox(height: 6),
        Text(
          body,
          style: AppTextStyles.bodyRegular.copyWith(
            color: isDark ? AppColors.mutedLightText : AppColors.mutedSlate,
          ),
        ),
      ],
    );
  }
}

