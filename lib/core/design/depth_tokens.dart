import 'package:flutter/material.dart';

/// Physical depth tokens built around a consistent top-left light source.
/// Warm-tinted shadows and rim highlights ensure light and dark modes feel
/// equally tactile without muddy greys.
abstract final class DepthTokens {
  // Primary extruded button faces & 5dp extrusion edges
  static const Color primaryTopLight = Color(0xFFCF6A3C);
  static const Color primaryBottomLight = Color(0xFFB5532D);
  static const Color primaryExtrusionLight = Color(0xFF8A3A1B);

  static const Color primaryTopDark = Color(0xFFEE9262);
  static const Color primaryBottomDark = Color(0xFFD0703F);
  static const Color primaryExtrusionDark = Color(0xFF7A3A1E);

  // Secondary extruded key faces
  static const Color secondaryTopLight = Color(0xFFFFFCF8);
  static const Color secondaryBottomLight = Color(0xFFF3ECE3);
  static const Color secondaryExtrusionLight = Color(0xFFD9CFC2);

  static const Color secondaryTopDark = Color(0xFF28231F);
  static const Color secondaryBottomDark = Color(0xFF1E1A17);
  static const Color secondaryExtrusionDark = Color(0xFF100E0C);

  // Destructive extruded key faces
  static const Color destructiveTopLight = Color(0xFFD94B3D);
  static const Color destructiveBottomLight = Color(0xFFB83529);
  static const Color destructiveExtrusionLight = Color(0xFF7E1F16);

  static const Color destructiveTopDark = Color(0xFFE56457);
  static const Color destructiveBottomDark = Color(0xFFC44235);
  static const Color destructiveExtrusionDark = Color(0xFF752119);

  // Inner highlights & bottom edges
  static const Color innerTopHighlightLight = Color(0x8CFFFFFF); // 55% white
  static const Color innerTopHighlightDark = Color(0x38FFF5EB);
  static const Color cardTopHighlightLight = Color(0xB3FFFFFF);
  static const Color cardTopHighlightDark = Color(0x1EFFF3E6);
  static const Color cardBottomEdgeLight = Color(0x1F3A1E0E);
  static const Color cardBottomEdgeDark = Color(0x52000000);

  // Warm-tinted shadows (never cool/muddy grey)
  static const Color keyShadowLight = Color(0x283A1E0E);
  static const Color ambientShadowLight = Color(0x142C1A0E);
  static const Color primaryDropShadowLight = Color(0x4DB5532D); // 30% warm
  static const Color primaryDropShadowDark = Color(0x4DD0703F);

  static const Color keyShadowDark = Color(0x66000000);
  static const Color ambientShadowDark = Color(0x3D000000);

  // Inset well inner shadows & bottom rim
  static const Color insetBgLight = Color(0xFFEDE6DC);
  static const Color insetBgDark = Color(0xFF110F0D);
  static const Color insetInnerShadowLight = Color(0x263A1E0E);
  static const Color insetInnerShadowDark = Color(0x7A000000);
  static const Color insetBottomHighlightLight = Color(0x99FFFFFF);
  static const Color insetBottomHighlightDark = Color(0x1AFFF5EB);

  // Header time-of-day sky tints
  static const Color skyDawnLight = Color(0x26F4A97A);
  static const Color skyDayLight = Color(0x1CE8C9A0);
  static const Color skyDuskLight = Color(0x24C97A63);
  static const Color skyNightLight = Color(0x1A5A6B8C);

  static const Color skyDawnDark = Color(0x24E9A97B);
  static const Color skyDayDark = Color(0x14C89B6E);
  static const Color skyDuskDark = Color(0x26B5624E);
  static const Color skyNightDark = Color(0x1F3B4D70);
}
