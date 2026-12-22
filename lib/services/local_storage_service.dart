import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

/// Persists session token, login form autofill, theme/language preferences,
/// and the last visited tab/route so reopening the app resumes seamlessly.
class LocalStorageService {
  LocalStorageService._();

  static const String _fileName = 'road_safety_session_v1.json';
  static Map<String, dynamic> _cache = <String, dynamic>{};
  static bool _loaded = false;
  static File? _file;

  static Future<File?> _resolveFile() async {
    if (_file != null) return _file;
    if (kIsWeb) return null;
    try {
      final dir = await getApplicationSupportDirectory();
      _file = File('${dir.path}${Platform.pathSeparator}$_fileName');
      return _file;
    } catch (_) {
      return null;
    }
  }

  static Future<Map<String, dynamic>> load() async {
    if (_loaded) return Map<String, dynamic>.from(_cache);
    _loaded = true;
    try {
      final file = await _resolveFile();
      if (file != null && await file.exists()) {
        final raw = await file.readAsString();
        if (raw.trim().isNotEmpty) {
          final decoded = jsonDecode(raw);
          if (decoded is Map<String, dynamic>) {
            _cache = decoded;
          }
        }
      }
    } catch (e) {
      debugPrint('LocalStorage load skipped: $e');
    }
    return Map<String, dynamic>.from(_cache);
  }

  static Future<void> _flush() async {
    try {
      final file = await _resolveFile();
      if (file == null) return;
      await file.writeAsString(jsonEncode(_cache), flush: false);
    } catch (e) {
      debugPrint('LocalStorage write skipped: $e');
    }
  }

  static T? getValue<T>(String key) {
    final val = _cache[key];
    return val is T ? val : null;
  }

  static Future<void> setValues(Map<String, dynamic> values) async {
    values.forEach((key, value) {
      if (value == null) {
        _cache.remove(key);
      } else {
        _cache[key] = value;
      }
    });
    await _flush();
  }

  static Future<void> clearAuthSession({bool keepSavedCredentials = true}) async {
    _cache.remove('token');
    _cache.remove('cachedUser');
    _cache.remove('lastTabIndex');
    _cache.remove('lastRoute');
    _cache.remove('lastRouteArgId');
    if (!keepSavedCredentials) {
      _cache.remove('lastLoginIdentifier');
      _cache.remove('lastLoginPassword');
    }
    await _flush();
  }

  /// For unit/widget tests to reset in-memory state cleanly.
  static void resetForTest() {
    _cache = <String, dynamic>{};
    _loaded = false;
    _file = null;
  }
}
