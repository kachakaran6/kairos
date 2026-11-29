import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/depth_tokens.dart';
import '../../design/radius_tokens.dart';
import '../../theme/theme_extension.dart';

/// 3D toggle switch with an inset track, glossy raised knob, track shadow,
/// and subtle squash-and-stretch on toggle.
class DepthSwitch extends StatefulWidget {
  const DepthSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.semanticsLabel,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final String? semanticsLabel;

  @override
  State<DepthSwitch> createState() => _DepthSwitchState();
}

class _DepthSwitchState extends State<DepthSwitch> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final isDark = colours.isDark;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final enabled = widget.onChanged != null;

    final trackColor = widget.value
        ? colours.accent
        : (isDark ? DepthTokens.insetBgDark : DepthTokens.insetBgLight);

    final duration = reduceMotion
        ? Duration.zero
        : const Duration(milliseconds: 200);

    return Semantics(
      toggled: widget.value,
      enabled: enabled,
      label: widget.semanticsLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
        onTapUp: enabled ? (_) => setState(() => _pressed = false) : null,
        onTapCancel: enabled ? () => setState(() => _pressed = false) : null,
        onTap: enabled
            ? () {
                HapticFeedback.selectionClick();
                widget.onChanged!(!widget.value);
              }
            : null,
        child: SizedBox(
          width: 56,
          height: 48,
          child: Center(
            child: AnimatedContainer(
              duration: duration,
              curve: Curves.easeOutCubic,
              width: 54,
              height: 32,
              decoration: BoxDecoration(
                color: trackColor,
                borderRadius: BorderRadius.circular(RadiusTokens.pill),
                border: Border.all(
                  color: widget.value
                      ? DepthTokens.primaryExtrusionLight.withValues(
                          alpha: 0.45,
                        )
                      : (isDark
                            ? DepthTokens.insetInnerShadowDark
                            : DepthTokens.insetInnerShadowLight),
                  width: 1.2,
                ),
              ),
              padding: const EdgeInsets.all(3),
              child: AnimatedAlign(
                duration: duration,
                curve: Curves.easeOutBack,
                alignment: widget.value
                    ? Alignment.centerRight
                    : Alignment.centerLeft,
                child: AnimatedContainer(
                  duration: reduceMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 110),
                  width: _pressed ? 30 : 26,
                  height: 26,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(13),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: <Color>[
                        Colors.white,
                        isDark
                            ? DepthTokens.secondaryBottomLight
                            : DepthTokens.secondaryBottomLight,
                      ],
                    ),
                    boxShadow: <BoxShadow>[
                      BoxShadow(
                        color: isDark
                            ? DepthTokens.keyShadowDark
                            : DepthTokens.keyShadowLight,
                        blurRadius: 6,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
