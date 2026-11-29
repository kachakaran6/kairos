import 'package:flutter/material.dart';

import '../../design/depth_tokens.dart';
import '../../design/radius_tokens.dart';
import '../../theme/theme_extension.dart';

/// Recessed container for inputs, segmented control tracks, and settings wells.
/// Casts an inner shadow along the top and left edges with a subtle bottom
/// highlight to match the top-left light source.
class InsetWell extends StatelessWidget {
  const InsetWell({
    super.key,
    required this.child,
    this.padding,
    this.borderRadius = RadiusTokens.cardRadius,
    this.height,
  });

  final Widget child;
  final EdgeInsetsGeometry? padding;
  final BorderRadius borderRadius;
  final double? height;

  @override
  Widget build(BuildContext context) {
    final isDark = KairosTheme.of(context).colours.isDark;
    final bg = isDark ? DepthTokens.insetBgDark : DepthTokens.insetBgLight;
    final innerShadow = isDark
        ? DepthTokens.insetInnerShadowDark
        : DepthTokens.insetInnerShadowLight;
    final bottomHighlight = isDark
        ? DepthTokens.insetBottomHighlightDark
        : DepthTokens.insetBottomHighlightLight;

    return Container(
      height: height,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: borderRadius,
        border: Border.all(
          color: innerShadow.withValues(alpha: 0.55),
          width: 1.0,
        ),
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: innerShadow, width: 1.5),
              left: BorderSide(color: innerShadow, width: 1.2),
              bottom: BorderSide(color: bottomHighlight, width: 1.0),
              right: BorderSide(color: bottomHighlight, width: 0.8),
            ),
          ),
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[
                  innerShadow.withValues(alpha: isDark ? 0.35 : 0.14),
                  Colors.transparent,
                  bottomHighlight.withValues(alpha: isDark ? 0.04 : 0.16),
                ],
                stops: const <double>[0.0, 0.32, 1.0],
              ),
            ),
            padding: padding ?? const EdgeInsets.all(6),
            child: child,
          ),
        ),
      ),
    );
  }
}
