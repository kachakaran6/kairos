import 'package:flutter/material.dart';

import 'depth/depth_button.dart';

enum PillButtonVariant { primary, secondary, ghost }

/// Tactile pill button backed by [DepthButton] for consistent physical depth.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.onPressed,
    required this.label,
    this.icon,
    this.variant = PillButtonVariant.primary,
    this.height = 56.0,
    this.width,
    this.isLoading = false,
  });

  final VoidCallback? onPressed;
  final String label;
  final Widget? icon;
  final PillButtonVariant variant;
  final double height;
  final double? width;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final mapped = switch (variant) {
      PillButtonVariant.primary => DepthButtonVariant.primary,
      PillButtonVariant.secondary => DepthButtonVariant.secondary,
      PillButtonVariant.ghost => DepthButtonVariant.ghost,
    };
    return DepthButton(
      onPressed: onPressed,
      label: label,
      icon: icon,
      variant: mapped,
      height: height,
      width: width,
      isLoading: isLoading,
    );
  }
}
