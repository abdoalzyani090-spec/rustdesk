// Local-only settings for the Arabic accessibility UI (Phase 2).
//
// UI-only: values live in the app's local options on the phone. Nothing here
// touches Rust, the FFI signatures, or the wire protocol; the touch handler
// only scales the (dx, dy) delta before handing it to the existing
// CursorModel/InputModel dispatchers.
import 'dart:math';

import 'package:flutter/painting.dart';

import 'platform_model.dart';

class ArabicAccessibilitySettings {
  static const String kMouseSpeedKey = 'custom-mouse-speed';
  static const String kMouseAccelKey = 'custom-mouse-accel';
  static const String kFollowCursorKey = 'custom-follow-cursor';

  static const List<double> speedSteps = [1.0, 1.5, 2.0, 2.5, 3.0, 4.0];

  static double? _speed;
  static bool? _accel;
  static bool? _followCursor;

  static double get mouseSpeed {
    _speed ??=
        double.tryParse(bind.mainGetLocalOption(key: kMouseSpeedKey)) ?? 1.0;
    if (!speedSteps.contains(_speed)) _speed = 1.0;
    return _speed!;
  }

  static Future<void> setMouseSpeed(double value) async {
    _speed = value;
    await bind.mainSetLocalOption(key: kMouseSpeedKey, value: '$value');
  }

  static bool get mouseAccel {
    _accel ??= bind.mainGetLocalOption(key: kMouseAccelKey) == 'Y';
    return _accel!;
  }

  static Future<void> setMouseAccel(bool value) async {
    _accel = value;
    await bind.mainSetLocalOption(
        key: kMouseAccelKey, value: value ? 'Y' : 'N');
  }

  /// Enabled by default; only an explicit 'N' turns it off.
  static bool get followCursor {
    _followCursor ??= bind.mainGetLocalOption(key: kFollowCursorKey) != 'N';
    return _followCursor!;
  }

  static Future<void> setFollowCursor(bool value) async {
    _followCursor = value;
    await bind.mainSetLocalOption(
        key: kFollowCursorKey, value: value ? 'Y' : 'N');
  }

  /// Apply the chosen speed multiplier and, when enabled, a smooth
  /// non-linear acceleration curve (fast swipes travel further, slow precise
  /// moves stay near 1:1) to a touch-move delta.
  static Offset transformDelta(Offset delta) {
    var factor = mouseSpeed;
    if (mouseAccel) {
      final dist = delta.distance;
      factor *= 1.0 + 0.9 * (1.0 - exp(-dist / 25.0));
    }
    return delta * factor;
  }
}
