import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:road_safety_app/data/api_client.dart';
import 'package:road_safety_app/theme/app_colors.dart';
import 'package:road_safety_app/theme/app_text_styles.dart';

/// Translates technical exceptions & API errors into clear, friendly messages.
class AppErrorMapper {
  const AppErrorMapper._();

  static String friendlyMessage(Object error, {bool isArabic = false}) {
    if (error is ApiException) {
      if (error.fields != null && error.fields!.isNotEmpty) {
        final firstFieldMsg = error.fields!.values.first.toString().trim();
        if (firstFieldMsg.isNotEmpty) {
          return _localizeKnownServerMessage(firstFieldMsg, isArabic: isArabic);
        }
      }
      final msg = error.message.trim();
      if (error.code == 'SESSION_REPLACED') {
        return isArabic
            ? 'تم تسجيل الدخول إلى حسابك من جهاز آخر. يرجى تسجيل الدخول مرة أخرى.'
            : 'Your account was signed in on another device. Please log in again.';
      }
      if (error.statusCode == 401) {
        if (msg.toLowerCase().contains('password')) {
          return isArabic
              ? 'كلمة المرور غير صحيحة. تأكد وحاول مرة أخرى.'
              : 'Incorrect password. Please check and try again.';
        }
        return _localizeKnownServerMessage(msg, isArabic: isArabic);
      }
      if (error.statusCode == 404) {
        return _localizeKnownServerMessage(msg, isArabic: isArabic);
      }
      if (error.statusCode == 409) {
        return _localizeKnownServerMessage(msg, isArabic: isArabic);
      }
      if (error.statusCode == 413) {
        return isArabic
            ? 'حجم الصورة كبير جدًا. اختر صورة أصغر أو فعّل وضع توفير البيانات.'
            : 'The image is too large. Please pick a smaller photo or enable Low Data Mode.';
      }
      if (error.statusCode == 429) {
        return _localizeKnownServerMessage(msg, isArabic: isArabic);
      }
      if (error.code == 'EMAIL_NOT_CONFIGURED' ||
          error.code == 'EMAIL_SEND_FAILED') {
        return isArabic
            ? 'تعذر إرسال رمز التحقق عبر البريد الإلكتروني حاليًا. تأكد من إعدادات البريد على السيرفر.'
            : msg;
      }
      if (error.statusCode >= 500) {
        return isArabic
            ? 'حدث خطأ مؤقت في الخادم. يرجى المحاولة بعد قليل.'
            : 'The server encountered a temporary issue. Please try again shortly.';
      }
      return _localizeKnownServerMessage(
        msg.isEmpty
            ? (isArabic ? 'تعذر إتمام الطلب.' : 'Could not complete request.')
            : msg,
        isArabic: isArabic,
      );
    }

    if (error is SocketException || error is HttpException) {
      return isArabic
          ? 'لا يوجد اتصال بالإنترنت. تأكد من الواي فاي أو بيانات الهاتف وحاول مجددًا.'
          : 'No internet connection. Please check your Wi-Fi or mobile data and try again.';
    }

    if (error is TimeoutException) {
      return isArabic
          ? 'استغرق الخادم وقتًا طويلاً للاستجابة. يرجى المحاولة مرة أخرى.'
          : 'The server took too long to respond. Please try again.';
    }

    if (error is FormatException) {
      return isArabic
          ? 'تم استلام استجابة غير متوقعة من الخادم. حاول مرة أخرى.'
          : 'Received an unexpected response from the server. Please try again.';
    }

    if (error is PlatformException) {
      return error.message?.trim().isNotEmpty == true
          ? error.message!.trim()
          : (isArabic
              ? 'تعذر إكمال العملية على الجهاز.'
              : 'Could not complete device action.');
    }

    final raw = error.toString().replaceFirst('Exception: ', '').trim();
    if (raw.isEmpty || raw.startsWith('Instance of')) {
      return isArabic
          ? 'حدث خطأ غير متوقع. حاول مرة أخرى.'
          : 'Something went wrong. Please try again.';
    }
    return raw;
  }

  static String _localizeKnownServerMessage(
    String msg, {
    required bool isArabic,
  }) {
    if (!isArabic) return msg;
    final lower = msg.toLowerCase();
    if (lower.contains('not registered')) {
      return 'هذا الحساب غير مسجل بعد. يرجى إنشاء حساب أولاً.';
    }
    if (lower.contains('incorrect password')) {
      return 'كلمة المرور غير صحيحة. حاول مرة أخرى.';
    }
    if (lower.contains('email already exists')) {
      return 'هذا البريد الإلكتروني مستخدم بالفعل لحساب آخر.';
    }
    if (lower.contains('phonenumber already exists') ||
        lower.contains('phone')) {
      return 'رقم الهاتف مسجل بالفعل لحساب آخر.';
    }
    if (lower.contains('too many failed attempts')) {
      return 'تم تجاوز عدد المحاولات المسموح. اطلب رمز تحقق جديد.';
    }
    if (lower.contains('expired')) {
      return 'انتهت صلاحية الرمز. يرجى طلب رمز جديد.';
    }
    if (lower.contains('invalid verification code')) {
      return 'رمز التحقق غير صحيح. تأكد من الأرقام وحاول مرة أخرى.';
    }
    return msg;
  }
}

/// Unified floating **top** banner notification used across all RoadSafety
/// screens so alerts slide down smoothly from the top (never hidden by keyboard)
/// and auto-dismiss after a short, comfortable duration.
class AppFeedback {
  const AppFeedback._();

  static OverlayEntry? _activeEntry;
  static Timer? _dismissTimer;

  static void showError(
    BuildContext context,
    String message, {
    String? title,
    Duration duration = const Duration(milliseconds: 2800),
  }) {
    _show(
      context,
      message: message,
      title: title,
      backgroundColor: AppColors.accentRed,
      icon: Icons.error_outline_rounded,
      duration: duration,
    );
  }

  static void showFromError(
    BuildContext context,
    Object error, {
    required bool isArabic,
    String? title,
  }) {
    showError(
      context,
      AppErrorMapper.friendlyMessage(error, isArabic: isArabic),
      title: title,
    );
  }

  static void showSuccess(
    BuildContext context,
    String message, {
    String? title,
    Duration duration = const Duration(milliseconds: 2400),
  }) {
    _show(
      context,
      message: message,
      title: title,
      backgroundColor: AppColors.verifiedGreen,
      icon: Icons.check_circle_outline_rounded,
      duration: duration,
    );
  }

  static void showWarning(
    BuildContext context,
    String message, {
    String? title,
    Duration duration = const Duration(milliseconds: 2800),
  }) {
    _show(
      context,
      message: message,
      title: title,
      backgroundColor: const Color(0xFFD97706),
      icon: Icons.warning_amber_rounded,
      duration: duration,
    );
  }

  static void showInfo(
    BuildContext context,
    String message, {
    String? title,
    Duration duration = const Duration(milliseconds: 2400),
  }) {
    _show(
      context,
      message: message,
      title: title,
      backgroundColor: AppColors.secondary,
      icon: Icons.info_outline_rounded,
      duration: duration,
    );
  }

  static void dismiss() {
    _dismissTimer?.cancel();
    _dismissTimer = null;
    try {
      _activeEntry?.remove();
    } catch (_) {}
    _activeEntry = null;
  }

  static void _show(
    BuildContext context, {
    required String message,
    String? title,
    required Color backgroundColor,
    required IconData icon,
    required Duration duration,
  }) {
    if (!context.mounted) return;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (overlay == null) return;

    dismiss();

    late final OverlayEntry entry;
    entry = OverlayEntry(
      builder: (overlayContext) => _FloatingTopBanner(
        message: message,
        title: title,
        backgroundColor: backgroundColor,
        icon: icon,
        duration: duration,
        onDismissed: () {
          if (_activeEntry == entry) {
            dismiss();
          } else {
            try {
              entry.remove();
            } catch (_) {}
          }
        },
      ),
    );

    _activeEntry = entry;
    overlay.insert(entry);
  }
}

class _FloatingTopBanner extends StatefulWidget {
  const _FloatingTopBanner({
    required this.message,
    required this.backgroundColor,
    required this.icon,
    required this.duration,
    required this.onDismissed,
    this.title,
  });

  final String message;
  final String? title;
  final Color backgroundColor;
  final IconData icon;
  final Duration duration;
  final VoidCallback onDismissed;

  @override
  State<_FloatingTopBanner> createState() => _FloatingTopBannerState();
}

class _FloatingTopBannerState extends State<_FloatingTopBanner>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slide;
  late final Animation<double> _fade;
  Timer? _timer;
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      reverseDuration: const Duration(milliseconds: 220),
    );
    _slide = Tween<Offset>(
      begin: const Offset(0, -1.2),
      end: Offset.zero,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic));
    _fade = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _controller.forward();

    _timer = Timer(widget.duration, _close);
  }

  Future<void> _close() async {
    if (_closing || !mounted) return;
    _closing = true;
    _timer?.cancel();
    try {
      await _controller.reverse();
    } catch (_) {}
    if (mounted) widget.onDismissed();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topPad = MediaQuery.paddingOf(context).top;
    return Positioned(
      top: topPad + 10,
      left: 14,
      right: 14,
      child: Material(
        color: Colors.transparent,
        child: SlideTransition(
          position: _slide,
          child: FadeTransition(
            opacity: _fade,
            child: GestureDetector(
              onTap: _close,
              onVerticalDragUpdate: (d) {
                if (d.primaryDelta != null && d.primaryDelta! < -4) {
                  _close();
                }
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: widget.backgroundColor,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x3D000000),
                      blurRadius: 14,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(widget.icon, color: Colors.white, size: 19),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (widget.title != null &&
                              widget.title!.isNotEmpty) ...[
                            Text(
                              widget.title!,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTextStyles.bodySmall.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                          ],
                          Text(
                            widget.message,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.bodySmall.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
