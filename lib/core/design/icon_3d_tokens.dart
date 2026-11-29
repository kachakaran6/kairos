import 'package:flutter/material.dart';

/// Harmonised feature-icon palette (shape-first, colour-second).
/// Each feature has its own distinct hue; app accent (terracotta by default)
/// is reserved for actions and selection states.
abstract final class Icon3DTokens {
  static const Color alarmTerracotta = Color(0xFFD86F3F);
  static const Color timerAmber = Color(0xFFE3A02B);
  static const Color stopwatchIndigo = Color(0xFF4A5BC4);
  static const Color focusSage = Color(0xFF3E8E6A);
  static const Color worldTeal = Color(0xFF1F8F94);
  static const Color momentsRose = Color(0xFFC94F78);
  static const Color widgetsViolet = Color(0xFF7A5BC7);
  static const Color settingsGraphite = Color(0xFF6F6A64);
  static const Color deleteCrimson = Color(0xFFC63F33);

  static const Color topHighlight = Color(0x73FFFFFF);
}
