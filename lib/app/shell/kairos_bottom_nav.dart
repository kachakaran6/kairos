import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/design/depth_tokens.dart';
import '../../core/design/motion_tokens.dart';
import '../../core/design/radius_tokens.dart';
import '../../core/design/spacing_tokens.dart';
import '../../core/theme/theme_extension.dart';
import '../../core/widgets/depth/glass_panel.dart';
import '../../core/widgets/kairos_3d_icon.dart';

/// Floating glass pill bottom navigation bar with a raised sliding selection
/// indicator and soft-3D icons that swap and bounce on selection.
class KairosBottomNav extends StatelessWidget {
  const KairosBottomNav({
    super.key,
    required this.currentIndex,
    required this.onChanged,
  });

  final int currentIndex;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final isDark = kairos.colours.isDark;
    final bottomPadding = MediaQuery.of(context).padding.bottom;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return Padding(
      padding: EdgeInsets.only(
        left: Space.phoneMargin,
        right: Space.phoneMargin,
        bottom: bottomPadding > 0 ? bottomPadding : Space.md,
      ),
      child: GlassPanel(
        borderRadius: BorderRadius.circular(RadiusTokens.pill),
        child: SizedBox(
          height: 66,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final tabWidth = constraints.maxWidth / 3;

              return Stack(
                children: <Widget>[
                  AnimatedPositioned(
                    duration: reduceMotion ? Duration.zero : MotionTokens.fast,
                    curve: Curves.easeOutBack,
                    left: currentIndex * tabWidth + 6,
                    top: 6,
                    bottom: 6,
                    width: tabWidth - 12,
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: isDark
                              ? <Color>[
                                  DepthTokens.secondaryTopDark,
                                  DepthTokens.secondaryBottomDark,
                                ]
                              : <Color>[
                                  DepthTokens.secondaryTopLight,
                                  DepthTokens.secondaryBottomLight,
                                ],
                        ),
                        borderRadius: BorderRadius.circular(RadiusTokens.pill),
                        border: Border.all(
                          color: isDark
                              ? DepthTokens.cardTopHighlightDark
                              : DepthTokens.cardTopHighlightLight,
                          width: 1.0,
                        ),
                        boxShadow: <BoxShadow>[
                          BoxShadow(
                            color: isDark
                                ? DepthTokens.keyShadowDark
                                : DepthTokens.keyShadowLight,
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Row(
                    children: <Widget>[
                      _NavItem(
                        index: 0,
                        label: 'Moments',
                        iconName: KairosIconName.moments,
                        currentIndex: currentIndex,
                        onTap: (idx) {
                          HapticFeedback.selectionClick();
                          onChanged(idx);
                        },
                      ),
                      _NavItem(
                        index: 1,
                        label: 'Now',
                        iconName: KairosIconName.now,
                        currentIndex: currentIndex,
                        onTap: (idx) {
                          HapticFeedback.selectionClick();
                          onChanged(idx);
                        },
                      ),
                      _NavItem(
                        index: 2,
                        label: 'Widgets',
                        iconName: KairosIconName.widgets,
                        currentIndex: currentIndex,
                        onTap: (idx) {
                          HapticFeedback.selectionClick();
                          onChanged(idx);
                        },
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.index,
    required this.label,
    required this.iconName,
    required this.currentIndex,
    required this.onTap,
  });

  final int index;
  final String label;
  final KairosIconName iconName;
  final int currentIndex;
  final ValueChanged<int> onTap;

  bool get _selected => index == currentIndex;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return Expanded(
      child: Semantics(
        selected: _selected,
        button: true,
        label: label,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onTap(index),
          child: Center(
            child: AnimatedScale(
              scale: _selected ? 1.06 : 0.96,
              duration: reduceMotion
                  ? Duration.zero
                  : const Duration(milliseconds: 220),
              curve: Curves.easeOutBack,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  Kairos3DIcon(
                    name: iconName,
                    size: _selected ? 24 : 21,
                    active: _selected,
                  ),
                  const SizedBox(width: Space.xs),
                  Text(
                    label,
                    style: kairos.typeScale.caption.copyWith(
                      fontSize: 13,
                      fontWeight: _selected ? FontWeight.w700 : FontWeight.w500,
                      color: _selected
                          ? colours.textPrimary
                          : colours.textSecondary,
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
