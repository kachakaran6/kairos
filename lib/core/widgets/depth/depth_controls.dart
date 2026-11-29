import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../design/depth_tokens.dart';
import '../../design/radius_tokens.dart';
import '../../theme/theme_extension.dart';
import 'inset_well.dart';

/// Tactile segmented control with an InsetWell track and a raised sliding thumb.
class DepthSegmentedControl<T> extends StatelessWidget {
  const DepthSegmentedControl({
    super.key,
    required this.items,
    required this.selected,
    required this.onChanged,
  });

  final Map<T, String> items;
  final T selected;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final isDark = colours.isDark;
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    final entries = items.entries.toList(growable: false);
    final selectedIdx = entries.indexWhere((e) => e.key == selected);
    final safeIdx = selectedIdx < 0 ? 0 : selectedIdx;

    return InsetWell(
      height: 48,
      padding: const EdgeInsets.all(4),
      borderRadius: BorderRadius.circular(RadiusTokens.pill),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final segmentWidth = constraints.maxWidth / entries.length;
          return Stack(
            children: <Widget>[
              AnimatedPositioned(
                duration: reduceMotion
                    ? Duration.zero
                    : const Duration(milliseconds: 220),
                curve: Curves.easeOutBack,
                left: safeIdx * segmentWidth,
                top: 0,
                bottom: 0,
                width: segmentWidth,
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
                        blurRadius: 8,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: entries.map((entry) {
                  final active = entry.key == selected;
                  return Expanded(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        if (!active) {
                          HapticFeedback.selectionClick();
                          onChanged(entry.key);
                        }
                      },
                      child: Center(
                        child: Text(
                          entry.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: kairos.typeScale.caption.copyWith(
                            fontSize: 13,
                            fontWeight: active
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: active
                                ? colours.textPrimary
                                : colours.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Tactile slider styled with warm depth and raised thumb.
class DepthSlider extends StatelessWidget {
  const DepthSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    this.divisions,
    required this.onChanged,
    this.onChangeEnd,
  });

  final double value;
  final double min;
  final double max;
  final int? divisions;
  final ValueChanged<double> onChanged;
  final ValueChanged<double>? onChangeEnd;

  @override
  Widget build(BuildContext context) {
    final colours = KairosTheme.of(context).colours;
    return SliderTheme(
      data: SliderTheme.of(context).copyWith(
        trackHeight: 8,
        activeTrackColor: colours.accent,
        inactiveTrackColor: colours.isDark
            ? DepthTokens.insetBgDark
            : DepthTokens.insetBgLight,
        thumbColor: Colors.white,
        overlayColor: colours.accent.withValues(alpha: 0.16),
        thumbShape: const RoundSliderThumbShape(
          enabledThumbRadius: 12,
          elevation: 4,
          pressedElevation: 7,
        ),
      ),
      child: Slider(
        value: value.clamp(min, max),
        min: min,
        max: max,
        divisions: divisions,
        onChanged: onChanged,
        onChangeEnd: onChangeEnd,
      ),
    );
  }
}
