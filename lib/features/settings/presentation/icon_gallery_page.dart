import 'package:flutter/material.dart';

import '../../../core/design/spacing_tokens.dart';
import '../../../core/theme/theme_extension.dart';
import '../../../core/widgets/depth/raised_card.dart';
import '../../../core/widgets/kairos_3d_icon.dart';
import '../../../core/widgets/kairos_scaffold.dart';

/// Debug / QA screen showing every [Kairos3DIcon] at 20, 24, 32, 48, and 96 dp
/// in Colour and Grayscale (the "squint test").
class IconGalleryPage extends StatefulWidget {
  const IconGalleryPage({super.key});

  @override
  State<IconGalleryPage> createState() => _IconGalleryPageState();
}

class _IconGalleryPageState extends State<IconGalleryPage> {
  static const List<double> _sizes = <double>[20, 24, 32, 48, 96];
  static const ColorFilter _grayscaleFilter = ColorFilter.matrix(<double>[
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0.2126,
    0.7152,
    0.0722,
    0,
    0,
    0,
    0,
    0,
    1,
    0,
  ]);

  bool _grayscale = false;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;

    return KairosScaffold(
      title: 'Icon Gallery',
      showBackButton: true,
      actions: <Widget>[
        TextButton(
          onPressed: () => setState(() => _grayscale = !_grayscale),
          child: Text(
            _grayscale ? 'Colour' : 'Grayscale',
            style: kairos.typeScale.caption.copyWith(
              color: colours.accent,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
      body: ListView.separated(
        padding: const EdgeInsets.symmetric(vertical: Space.md),
        itemCount: KairosIconName.values.length,
        separatorBuilder: (_, __) => const SizedBox(height: Space.sm),
        itemBuilder: (context, index) {
          final iconName = KairosIconName.values[index];
          final row = SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: _sizes.map((sz) {
                return Padding(
                  padding: const EdgeInsets.only(right: Space.md),
                  child: Column(
                    children: <Widget>[
                      Kairos3DIcon(name: iconName, size: sz, active: true),
                      const SizedBox(height: 4),
                      Text(
                        '${sz.toInt()}',
                        style: kairos.typeScale.caption.copyWith(
                          color: colours.textTertiary,
                          fontSize: 10,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          );

          return RaisedCard(
            padding: const EdgeInsets.all(Space.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  iconName.name,
                  style: kairos.typeScale.body.copyWith(
                    color: colours.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: Space.sm),
                _grayscale
                    ? ColorFiltered(colorFilter: _grayscaleFilter, child: row)
                    : row,
              ],
            ),
          );
        },
      ),
    );
  }
}
