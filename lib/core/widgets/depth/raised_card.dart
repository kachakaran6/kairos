import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/depth_tokens.dart';
import '../../design/radius_tokens.dart';
import '../../theme/theme_extension.dart';

/// Raised tactile card with consistent top-left light source, subtle top rim
/// highlight, darker bottom edge, and warm-tinted key + ambient shadows.
class RaisedCard extends StatefulWidget {
  const RaisedCard({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.padding,
    this.margin,
    this.width,
    this.height,
    this.borderRadius = RadiusTokens.cardRadius,
    this.backgroundColor,
    this.isSelected = false,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final double? width;
  final double? height;
  final BorderRadius borderRadius;
  final Color? backgroundColor;
  final bool isSelected;

  @override
  State<RaisedCard> createState() => _RaisedCardState();
}

class _RaisedCardState extends State<RaisedCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final isDark = colours.isDark;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    final baseColor = widget.backgroundColor ?? colours.surface;
    final topColor = Color.lerp(
      baseColor,
      isDark ? Colors.white : Colors.white,
      isDark ? 0.03 : 0.35,
    )!;
    final bottomColor = Color.lerp(
      baseColor,
      Colors.black,
      isDark ? 0.08 : 0.02,
    )!;

    final shadows = isDark
        ? <BoxShadow>[
            BoxShadow(
              color: widget.isSelected
                  ? colours.accent.withValues(alpha: 0.22)
                  : DepthTokens.keyShadowDark,
              blurRadius: _pressed ? 8 : 16,
              offset: Offset(0, _pressed ? 3 : 7),
            ),
            const BoxShadow(
              color: DepthTokens.ambientShadowDark,
              blurRadius: 4,
              offset: Offset(0, 2),
            ),
          ]
        : <BoxShadow>[
            BoxShadow(
              color: widget.isSelected
                  ? colours.accent.withValues(alpha: 0.20)
                  : DepthTokens.keyShadowLight,
              blurRadius: _pressed ? 8 : 18,
              offset: Offset(0, _pressed ? 3 : 8),
            ),
            const BoxShadow(
              color: DepthTokens.ambientShadowLight,
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ];

    final card = RepaintBoundary(
      child: Container(
        width: widget.width,
        height: widget.height,
        margin: widget.margin,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[topColor, bottomColor],
          ),
          borderRadius: widget.borderRadius,
          border: Border.all(
            color: widget.isSelected
                ? colours.accent
                : (isDark ? DepthTokens.cardTopHighlightDark : colours.border),
            width: widget.isSelected ? 1.5 : 1.0,
          ),
          boxShadow: shadows,
        ),
        child: ClipRRect(
          borderRadius: widget.borderRadius,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: isDark
                      ? DepthTokens.cardTopHighlightDark
                      : DepthTokens.cardTopHighlightLight,
                  width: 1.2,
                ),
                bottom: BorderSide(
                  color: isDark
                      ? DepthTokens.cardBottomEdgeDark
                      : DepthTokens.cardBottomEdgeLight,
                  width: 1.0,
                ),
              ),
            ),
            child: Material(
              type: MaterialType.transparency,
              child: Padding(
                padding: widget.padding ?? const EdgeInsets.all(20),
                child: widget.child,
              ),
            ),
          ),
        ),
      ),
    );

    if (widget.onTap == null && widget.onLongPress == null) {
      return card;
    }

    return AnimatedScale(
      scale: _pressed ? 0.985 : 1.0,
      duration: reduceMotion
          ? Duration.zero
          : const Duration(milliseconds: 110),
      curve: Curves.easeOutCubic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap == null
            ? null
            : () {
                HapticFeedback.lightImpact();
                widget.onTap!();
              },
        onLongPress: widget.onLongPress == null
            ? null
            : () {
                HapticFeedback.mediumImpact();
                widget.onLongPress!();
              },
        child: card,
      ),
    );
  }
}
