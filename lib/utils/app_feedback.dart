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
        msg.isEmpty ? (isArabic ? 'تعذر إتمام الطلب.' : 'Could not complete request.') : msg,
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
          : (isArabic ? 'تعذر إكمال العملية على الجهاز.' : 'Could not complete device action.');
    }

    final raw = error.toString().replaceFirst('Exception: ', '').trim();
    if (raw.isEmpty || raw.startsWith('Instance of')) {
      return isArabic ? 'حدث خطأ غير متوقع. حاول مرة أخرى.' : 'Something went wrong. Please try again.';
    }
    return raw;
  }

  static String _localizeKnownServerMessage(String msg, {required bool isArabic}) {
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
    if (lower.contains('phonenumber already exists') || lower.contains('phone')) {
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

/// Unified floating toast/banner feedback used across all RoadSafety screens.
class AppFeedback {
  const AppFeedback._();

  static void showError(
    BuildContext context,
    String message, {
    String? title,
    Duration duration = const Duration(seconds: 4),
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
    Duration duration = const Duration(seconds: 3),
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
    Duration duration = const Duration(seconds: 4),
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
    Duration duration = const Duration(seconds: 3),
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

  static void _show(
    BuildContext context, {
    required String message,
    String? title,
    required Color backgroundColor,
    required IconData icon,
    required Duration duration,
  }) {
    if (!context.mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          elevation: 6,
          margin: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          backgroundColor: backgroundColor,
          duration: duration,
          content: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.18),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: Colors.white, size: 19),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (title != null && title.isNotEmpty) ...[
                      Text(
                        title,
                        style: AppTextStyles.bodySmall.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                    ],
                    Text(
                      message,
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
      );
  }
}
