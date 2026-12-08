import 'package:flutter/services.dart';

/// Vibrațiile aplicației, toate printr-un singur loc, ca setarea
/// „Haptics” să le oprească peste tot.
abstract final class Haptics {
  /// Actualizat de `SettingsStore` la încărcare și la fiecare schimbare.
  static bool enabled = true;

  static void selection() {
    if (enabled) HapticFeedback.selectionClick();
  }

  static void light() {
    if (enabled) HapticFeedback.lightImpact();
  }

  static void medium() {
    if (enabled) HapticFeedback.mediumImpact();
  }

  static void heavy() {
    if (enabled) HapticFeedback.heavyImpact();
  }
}
