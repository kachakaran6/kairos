import 'dart:ui';

import 'package:flutter/material.dart';

import '../../design/depth_tokens.dart';
import '../../design/radius_tokens.dart';
import '../../theme/theme_extension.dart';

/// Blurred translucent surface for floating tab bars and bottom sheets.
/// Respects Reduce Motion / Reduce Transparency and keeps blur scoped to the
/// panel bounds for 60 fps performance.
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.borderRadius = RadiusTokens.pillRadius,
    this.padding,
    this.blurSigma = 20.0,
  });

  final Widget child;
  final BorderRadius borderRadius;
  final EdgeInsetsGeometry? padding;
  final double blurSigma;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final isDark = colours.isDark;
    final reduceTransparency = MediaQuery.of(context).highContrast;

    final panel = Container(
      padding: padding,
      decoration: BoxDecoration(
        color: reduceTransparency
            ? colours.surface
            : colours.surface.withValues(alpha: isDark ? 0.84 : 0.86),
        borderRadius: borderRadius,
        border: Border.all(
          color: isDark
              ? DepthTokens.cardTopHighlightDark
              : DepthTokens.cardTopHighlightLight,
          width: 1.2,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: isDark
                ? DepthTokens.keyShadowDark
                : DepthTokens.keyShadowLight,
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );

    if (reduceTransparency) {
      return ClipRRect(borderRadius: borderRadius, child: panel);
    }

    return ClipRRect(
      borderRadius: borderRadius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blurSigma, sigmaY: blurSigma),
        child: panel,
      ),
    );
  }
}
