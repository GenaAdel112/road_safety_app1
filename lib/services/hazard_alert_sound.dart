import 'dart:async';

import 'package:flutter/services.dart';

/// Plays a short ~5-second hazard alert sound + haptic feedback
/// only when a real road hazard is detected nearby.
class HazardAlertSound {
  HazardAlertSound._();

  static Timer? _timer;
  static DateTime? _lastPlayedAt;

  static void playFiveSecondAlert({bool force = false}) {
    final now = DateTime.now();
    if (!force &&
        _lastPlayedAt != null &&
        now.difference(_lastPlayedAt!).inSeconds < 15) {
      return;
    }
    _lastPlayedAt = now;
    _timer?.cancel();

    int ticks = 0;
    _triggerOnce();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      ticks++;
      if (ticks >= 5) {
        timer.cancel();
        return;
      }
      _triggerOnce();
    });
  }

  static void stop() {
    _timer?.cancel();
    _timer = null;
  }

  static void _triggerOnce() {
    SystemSound.play(SystemSoundType.alert);
    HapticFeedback.heavyImpact();
  }
}

