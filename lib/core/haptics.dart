import 'package:flutter/services.dart';

/// Haptics honour the user's Touch feedback setting.
abstract final class Haptics {
  static bool enabled = true;

  static void tap() {
    if (enabled) HapticFeedback.selectionClick();
  }

  static void press() {
    if (enabled) HapticFeedback.lightImpact();
  }

  static void confirm() {
    if (enabled) HapticFeedback.mediumImpact();
  }
}
