import 'package:flutter/material.dart';

import 'depth/depth_controls.dart';

/// Tactile segmented control backed by [DepthSegmentedControl].
class KairosSegmentedControl<T> extends StatelessWidget {
  const KairosSegmentedControl({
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
    return DepthSegmentedControl<T>(
      items: items,
      selected: selected,
      onChanged: onChanged,
    );
  }
}
