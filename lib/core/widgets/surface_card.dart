import 'package:flutter/material.dart';

import '../design/radius_tokens.dart';
import 'depth/raised_card.dart';

/// Tactile raised surface card backed by [RaisedCard].
class SurfaceCard extends StatelessWidget {
  const SurfaceCard({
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
    this.borderColor,
    this.borderWidth = 1.0,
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
  final Color? borderColor;
  final double borderWidth;
  final bool isSelected;

  @override
  Widget build(BuildContext context) {
    return RaisedCard(
      onTap: onTap,
      onLongPress: onLongPress,
      padding: padding,
      margin: margin,
      width: width,
      height: height,
      borderRadius: borderRadius,
      backgroundColor: backgroundColor,
      isSelected: isSelected,
      child: child,
    );
  }
}
