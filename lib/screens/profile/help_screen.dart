import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/constants/app_dimensions.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/models/faq_item_model.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:road_safety_app/widgets/app_buttons.dart';
import 'package:road_safety_app/widgets/road_safety_app_bar.dart';

class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  String _faqQuestion(FaqItemModel faq, int index, bool ar) {
    if (!ar) return faq.question;
    return switch (index) {
      0 => 'كيف يعمل كشف المخاطر بالذكاء الاصطناعي؟',
      1 => 'لماذا تحتاج الاكتشافات إلى تأكيد؟',
      2 => 'الإبلاغ عن معلومات خطر غير صحيحة',
      _ => 'إرشادات السلامة للمجتمع',
    };
  }

  String _faqAnswer(FaqItemModel faq, int index, bool ar) {
    if (!ar) return faq.answer;
    return switch (index) {
      0 =>
        'يجمع تطبيق سلامة الطريق بين نموذج الرؤية الحاسوبية ومستشعرات التسارع والجيروسكوب لاكتشاف الحفر والمطبات غير المعلّمة.',
      1 =>
        'الجمع بين ثقة الكاميرا وتأكيدات السائقين يمنع الإنذارات الكاذبة الناتجة عن الظلال أو علامات الطريق.',
      2 =>
        'اضغط على أي دبوس خطر على الخريطة أو افتح شاشة الإبلاغ لتحديث الموقع أو حالة الخطر.',
      _ =>
        'التقط الصور أو أرسل البلاغات فقط أثناء التوقف الآمن. التنبيهات مساعدة ولا تغني عن إشارات المرور.',
    };
  }

  void _showFaqAnswer(
    BuildContext context,
    String question,
    String answer,
    bool ar,
  ) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(question),
        content: Text(answer),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(AppStrings.byBool(ar, 'Got it', 'حسنًا')),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;
    final faqs = appState.helpFaqs;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            const RoadSafetyAppBar(),
            ScreenBackHeader(
              title: AppStrings.help(ar),
              titleColor: AppColors.titleGold,
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
                child: Column(
                  children: [
                    Container(
                      width: 78,
                      height: 78,
                      decoration: const BoxDecoration(
                        color: AppColors.softYellowCircle,
                        shape: BoxShape.circle,
                      ),
                      padding: const EdgeInsets.all(16),
                      child: Image.asset(AppAssets.iconHeadset),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      AppStrings.byBool(
                        ar,
                        'How can we help?',
                        'كيف يمكننا مساعدتك؟',
                      ),
                      style: AppTextStyles.screenHeader.copyWith(
                        fontWeight: FontWeight.w700,
                        color: isDark ? AppColors.white : AppColors.darkInk,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      AppStrings.byBool(
                        ar,
                        'Explore common RoadSafety questions.',
                        'استكشف الأسئلة الشائعة حول سلامة الطريق.',
                      ),
                      style: AppTextStyles.bodyRegular.copyWith(
                        color: isDark
                            ? AppColors.mutedLightText
                            : AppColors.mutedSlate,
                      ),
                    ),
                    const SizedBox(height: 26),
                    ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: faqs.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, index) {
                        final faq = faqs[index];
                        final q = _faqQuestion(faq, index, ar);
                        final a = _faqAnswer(faq, index, ar);
                        return InkWell(
                          onTap: () => _showFaqAnswer(context, q, a, ar),
                          borderRadius: BorderRadius.circular(
                            AppDimensions.radiusCard,
                          ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? AppColors.cardDark
                                  : AppColors.white,
                              borderRadius: BorderRadius.circular(
                                AppDimensions.radiusCard,
                              ),
                              border: Border.all(
                                color: isDark
                                    ? AppColors.borderDark
                                    : AppColors.borderMedium,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    q,
                                    style: AppTextStyles.bodyMedium.copyWith(
                                      color: isDark
                                          ? AppColors.white
                                          : AppColors.darkInk,
                                    ),
                                  ),
                                ),
                                const Icon(
                                  Icons.chevron_right,
                                  color: AppColors.mutedSlate,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 36),
                    AppButton(
                      label: AppStrings.byBool(
                        ar,
                        'Contact support',
                        'تواصل مع الدعم',
                      ),
                      borderRadius: 14,
                      onPressed: () async {
                        final emailUri = Uri(
                          scheme: 'mailto',
                          path: 'RoadSafety@gmail.com',
                          queryParameters: const {
                            'subject': 'RoadSafety App Support',
                          },
                        );
                        final launched = await launchUrl(
                          emailUri,
                          mode: LaunchMode.externalApplication,
                        );
                        if (!launched && context.mounted) {
                          ScaffoldMessenger.of(context)
                            ..hideCurrentSnackBar()
                            ..showSnackBar(
                              SnackBar(
                                content: Text(
                                  AppStrings.byBool(
                                    ar,
                                    'Could not open email app. Please email RoadSafety@gmail.com',
                                    'تعذر فتح تطبيق البريد. يرجى مراسلة RoadSafety@gmail.com',
                                  ),
                                ),
                              ),
                            );
                        }
                      },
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
