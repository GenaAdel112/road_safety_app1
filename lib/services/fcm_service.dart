import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:road_safety_app/data/api_road_safety_repository.dart';

/// Firebase Cloud Messaging (FCM) helper for registering device tokens
/// with MongoDB and receiving live hazard/report push notifications.
class FcmService {
  FcmService._();

  static bool _initialized = false;
  static String? _currentToken;

  static Future<void> initAndRegister({
    required ApiRoadSafetyRepository api,
    VoidCallback? onNotificationReceived,
  }) async {
    try {
      if (!_initialized) {
        await Firebase.initializeApp();
        _initialized = true;
      }

      final messaging = FirebaseMessaging.instance;
      await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );

      final token = await messaging.getToken();
      if (token != null && token.isNotEmpty) {
        _currentToken = token;
        await api.registerFcmToken(token);
      }

      messaging.onTokenRefresh.listen((newToken) {
        _currentToken = newToken;
        api.registerFcmToken(newToken).catchError((_) {});
      });

      FirebaseMessaging.onMessage.listen((_) {
        onNotificationReceived?.call();
      });
    } catch (e) {
      // Gracefully skip if google-services.json / FirebaseOptions is not configured yet.
      debugPrint('FCM skipped (Firebase not configured): $e');
    }
  }

  static Future<void> unregister(ApiRoadSafetyRepository? api) async {
    final token = _currentToken;
    if (token == null || api == null) return;
    await api.removeFcmToken(token).catchError((_) {});
    _currentToken = null;
  }
}

