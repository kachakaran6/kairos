import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/depth_tokens.dart';
import '../../design/radius_tokens.dart';
import '../../design/spacing_tokens.dart';
import '../../theme/theme_extension.dart';

enum DepthButtonVariant { primary, secondary, ghost, destructive, icon, fab }

/// Tactile, extruded "key" button with top-left light source, vertical face
/// gradient, 5dp extrusion edge, 1.5px inner top highlight, warm drop shadow,
/// and 4dp press travel with spring release.
class DepthButton extends StatefulWidget {
  const DepthButton({
    super.key,
    required this.onPressed,
    this.label = '',
    this.icon,
    this.variant = DepthButtonVariant.primary,
    this.height = 56.0,
    this.width,
    this.isLoading = false,
    this.semanticsLabel,
  });

  final VoidCallback? onPressed;
  final String label;
  final Widget? icon;
  final DepthButtonVariant variant;
  final double height;
  final double? width;
  final bool isLoading;
  final String? semanticsLabel;

  @override
  State<DepthButton> createState() => _DepthButtonState();
}

class _DepthButtonState extends State<DepthButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final isDark = colours.isDark;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final enabled = widget.onPressed != null && !widget.isLoading;

    final isGhost = widget.variant == DepthButtonVariant.ghost;
    final isIcon = widget.variant == DepthButtonVariant.icon;
    final isFab = widget.variant == DepthButtonVariant.fab;

    final double extrusion = (isGhost || !enabled)
        ? 0.0
        : (_pressed ? 1.5 : 5.0);
    final double travel = (isGhost || !enabled) ? 0.0 : (_pressed ? 3.5 : 0.0);

    final (
      Color topColor,
      Color bottomColor,
      Color edgeColor,
      Color fgColor,
    ) = switch (widget.variant) {
      DepthButtonVariant.primary || DepthButtonVariant.fab => (
        isDark ? DepthTokens.primaryTopDark : DepthTokens.primaryTopLight,
        isDark ? DepthTokens.primaryBottomDark : DepthTokens.primaryBottomLight,
        isDark
            ? DepthTokens.primaryExtrusionDark
            : DepthTokens.primaryExtrusionLight,
        colours.onAccent,
      ),
      DepthButtonVariant.secondary || DepthButtonVariant.icon => (
        isDark ? DepthTokens.secondaryTopDark : DepthTokens.secondaryTopLight,
        isDark
            ? DepthTokens.secondaryBottomDark
            : DepthTokens.secondaryBottomLight,
        isDark
            ? DepthTokens.secondaryExtrusionDark
            : DepthTokens.secondaryExtrusionLight,
        colours.textPrimary,
      ),
      DepthButtonVariant.destructive => (
        isDark
            ? DepthTokens.destructiveTopDark
            : DepthTokens.destructiveTopLight,
        isDark
            ? DepthTokens.destructiveBottomDark
            : DepthTokens.destructiveBottomLight,
        isDark
            ? DepthTokens.destructiveExtrusionDark
            : DepthTokens.destructiveExtrusionLight,
        colours.onAccent,
      ),
      DepthButtonVariant.ghost => (
        Colors.transparent,
        Colors.transparent,
        Colors.transparent,
        colours.accent,
      ),
    };

    final dropShadowColor =
        widget.variant == DepthButtonVariant.primary || isFab
        ? (isDark
              ? DepthTokens.primaryDropShadowDark
              : DepthTokens.primaryDropShadowLight)
        : (isDark ? DepthTokens.keyShadowDark : DepthTokens.keyShadowLight);

    final double effectiveHeight = isIcon ? 48.0 : widget.height;
    final double? effectiveWidth = isIcon ? 48.0 : widget.width;

    final duration = reduceMotion
        ? Duration.zero
        : (_pressed
              ? const Duration(milliseconds: 70)
              : const Duration(milliseconds: 190));
    final curve = _pressed ? Curves.easeOut : Curves.easeOutBack;

    final content = widget.isLoading
        ? SizedBox(
            width: 22,
            height: 22,
            child: CircularProgressIndicator(
              strokeWidth: 2.2,
              valueColor: AlwaysStoppedAnimation<Color>(fgColor),
            ),
          )
        : Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              if (widget.icon != null) ...<Widget>[
                IconTheme(
                  data: IconThemeData(color: fgColor, size: isIcon ? 20 : 19),
                  child: widget.icon!,
                ),
                if (widget.label.isNotEmpty) const SizedBox(width: Space.sm),
              ],
              if (widget.label.isNotEmpty)
                Flexible(
                  child: Text(
                    widget.label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: kairos.typeScale.section.copyWith(
                      fontSize: isFab ? 15 : 16,
                      color: fgColor,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
            ],
          );

    return Semantics(
      button: true,
      enabled: enabled,
      label:
          widget.semanticsLabel ?? (widget.label.isEmpty ? null : widget.label),
      child: Opacity(
        opacity: enabled ? 1.0 : 0.45,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
          onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
          onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
          onTap: enabled
              ? () {
                  HapticFeedback.lightImpact();
                  widget.onPressed!();
                }
              : null,
          child: SizedBox(
            width: effectiveWidth,
            height: effectiveHeight + (isGhost ? 0.0 : 5.0),
            child: IntrinsicWidth(
              child: Stack(
                alignment: Alignment.topCenter,
                children: <Widget>[
                // Extrusion base + warm drop shadow
                if (!isGhost)
                  AnimatedPositioned(
                    duration: duration,
                    curve: curve,
                    left: 0,
                    right: 0,
                    top: travel,
                    bottom: 5.0 - travel - extrusion,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: edgeColor,
                        borderRadius: BorderRadius.circular(
                          isIcon ? 24 : RadiusTokens.pill,
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: dropShadowColor,
                            blurRadius: _pressed ? 8 : 18,
                            offset: Offset(0, _pressed ? 4 : 10),
                          ),
                        ],
                      ),
                    ),
                  ),
                // Top tactile face with inner 1.5px highlight
                AnimatedPositioned(
                  duration: duration,
                  curve: curve,
                  left: 0,
                  right: 0,
                  top: travel,
                  height: effectiveHeight,
                  child: Container(
                    padding: isIcon
                        ? EdgeInsets.zero
                        : EdgeInsets.symmetric(
                            horizontal: isFab ? Space.lg : Space.xl,
                          ),
                    decoration: BoxDecoration(
                      gradient: isGhost
                          ? null
                          : LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: <Color>[topColor, bottomColor],
                            ),
                      borderRadius: BorderRadius.circular(
                        isIcon ? 24 : RadiusTokens.pill,
                      ),
                      border: isGhost
                          ? null
                          : Border.all(
                              color: isDark
                                  ? DepthTokens.innerTopHighlightDark
                                  : DepthTokens.innerTopHighlightLight,
                              width: 1.2,
                            ),
                    ),
                    child: Center(child: content),
                  ),
                ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
