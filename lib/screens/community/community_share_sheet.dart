import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:road_safety_app/config/api_config.dart';
import 'package:road_safety_app/constants/app_assets.dart';
import 'package:road_safety_app/l10n/app_strings.dart';
import 'package:road_safety_app/state/app_state.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';
import 'package:url_launcher/url_launcher.dart';

class CommunityShareSheet extends StatelessWidget {
  const CommunityShareSheet({
    super.key,
    required this.postId,
    required this.postDescription,
  });

  final String postId;
  final String postDescription;

  static Future<void> show(
    BuildContext context, {
    required String postId,
    required String postDescription,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => CommunityShareSheet(
        postId: postId,
        postDescription: postDescription,
      ),
    );
  }

  String get _postLink => '${ApiConfig.baseUrl}/posts/$postId';

  String get _shareMessage => '$postDescription\n\n$_postLink';

  Future<void> _shareWhatsApp(BuildContext context, bool ar) async {
    final appState = AppStateScope.of(context);
    final waUrl = Uri.parse(
      'https://wa.me/?text=${Uri.encodeComponent(_shareMessage)}',
    );
    appState.incrementSharePost(postId);
    Navigator.pop(context);

    final launched = await launchUrl(
      waUrl,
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
                'Could not open WhatsApp on this device.',
                'تعذر فتح واتساب على هذا الجهاز.',
              ),
            ),
          ),
        );
    }
  }

  Future<void> _copyLink(BuildContext context, bool ar) async {
    final appState = AppStateScope.of(context);
    await Clipboard.setData(ClipboardData(text: _postLink));
    appState.incrementSharePost(postId);
    if (!context.mounted) return;
    Navigator.pop(context);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(
            AppStrings.byBool(
              ar,
              'Hazard link copied to clipboard!',
              'تم نسخ رابط البلاغ!',
            ),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final appState = AppStateScope.of(context);
    final ar = appState.isArabicHint;

    final targets = [
      _ShareTarget(
        label: AppStrings.byBool(ar, 'Whatsapp', 'واتساب'),
        assetPath: AppAssets.shareWhatsapp,
        isCopy: false,
      ),
      _ShareTarget(
        label: AppStrings.byBool(ar, 'Copy Link', 'نسخ الرابط'),
        assetPath: AppAssets.shareCopy,
        isCopy: true,
      ),
    ];

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 22),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : AppColors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x26000000),
            blurRadius: 12,
            offset: Offset(0, -3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 72,
            height: 4,
            decoration: BoxDecoration(
              color: AppColors.borderSubtle,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            AppStrings.byBool(ar, 'Share with', 'مشاركة عبر'),
            style: AppTextStyles.cardTitle.copyWith(
              color: isDark ? AppColors.white : AppColors.secondary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            AppStrings.byBool(ar, 'Select an app to share', 'اختر تطبيقًا للمشاركة'),
            style: AppTextStyles.bodySmall,
          ),
          const SizedBox(height: 18),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: targets.map((target) {
              return Expanded(
                child: InkWell(
                  onTap: () => target.isCopy
                      ? _copyLink(context, ar)
                      : _shareWhatsApp(context, ar),
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        Image.asset(
                          target.assetPath,
                          width: 42,
                          height: 42,
                          fit: BoxFit.contain,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          target.label,
                          textAlign: TextAlign.center,
                          style: AppTextStyles.caption.copyWith(
                            fontSize: 10,
                            color: isDark
                                ? AppColors.white
                                : AppColors.darkInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

class _ShareTarget {
  const _ShareTarget({
    required this.label,
    required this.assetPath,
    required this.isCopy,
  });

  final String label;
  final String assetPath;
  final bool isCopy;
}
