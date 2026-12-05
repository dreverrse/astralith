import 'package:flutter/services.dart';

/// Tactile Haptic Feedback tiers (PRD Section 3.3 & Section 6)
abstract final class AstralithHaptics {
  /// Light tap: numpad keys, calculator operators, subtle toggles
  static Future<void> light() => HapticFeedback.lightImpact();

  /// Medium tap: executing calculator result (= 286), card selection
  static Future<void> medium() => HapticFeedback.mediumImpact();

  /// Success pulse: swipe-right-to-confirm crossing 60% threshold
  static Future<void> success() async {
    await HapticFeedback.heavyImpact();
    await Future<void>.delayed(const Duration(milliseconds: 65));
    await HapticFeedback.mediumImpact();
  }

  /// Error vibration: insufficient balance, invalid PIN
  static Future<void> error() => HapticFeedback.vibrate();
}
