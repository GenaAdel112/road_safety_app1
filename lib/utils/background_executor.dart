import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/foundation.dart';

/// Runs CPU-intensive tasks on a background Dart Isolate (multi-threading)
/// so the main UI thread stays smooth at 60/120 fps on Android & iOS.
///
/// Falls back to running on the current isolate on Web, where `dart:isolate`
/// worker spawning is not supported.
class BackgroundExecutor {
  const BackgroundExecutor._();

  /// Minimum payload size (characters) before offloading JSON decoding
  /// to a separate isolate (avoids thread-spawn overhead on tiny responses).
  static const int _jsonIsolateThreshold = 2048;

  /// Executes [task] in a separate background isolate on mobile/desktop.
  static Future<R> run<R>(R Function() task) {
    if (kIsWeb) {
      return Future<R>.value(task());
    }
    return Isolate.run<R>(task);
  }

  /// Decodes JSON off the main UI thread when the payload is large enough
  /// to benefit from parallel execution.
  static Future<Map<String, dynamic>> decodeJsonMap(String raw) async {
    if (raw.isEmpty) return <String, dynamic>{};

    if (kIsWeb || raw.length < _jsonIsolateThreshold) {
      return _decodeToMap(raw);
    }

    return Isolate.run<Map<String, dynamic>>(() => _decodeToMap(raw));
  }

  static Map<String, dynamic> _decodeToMap(String raw) {
    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic>
        ? decoded
        : <String, dynamic>{'data': decoded};
  }
}
