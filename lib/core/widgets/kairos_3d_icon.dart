import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../design/icon_3d_tokens.dart';
import '../theme/theme_extension.dart';

enum KairosIconName {
  worldClock('world_clock'),
  alarm('alarm'),
  timer('timer'),
  stopwatch('stopwatch'),
  focus('focus'),
  moments('moments'),
  widgets('widgets'),
  settings('settings'),
  now('now'),
  add('add'),
  delete('delete'),
  share('share'),
  pin('pin'),
  sound('sound'),
  moon('moon'),
  bell('bell'),
  flame('flame'),
  check('check'),
  shield('shield'),
  info('info'),
  refresh('refresh'),
  chevron('chevron'),
  back('back');

  const KairosIconName(this.assetSlug);
  final String assetSlug;
}

enum KairosIconState { idle, active, muted }

/// Minimal-3D icon system: shape-first silhouettes on a 48x48 grid, cached as
/// [ui.Image] per (name, size, brightness, active, tint).
///
/// - Feature icons use the minimal 3D recipe (2-stop vertical gradient, thin
///   top-left crescent highlight, darker bottom edge, soft coloured shadow).
/// - At `size <= 24`, highlight and shadow are dropped for crisp legibility.
/// - `showTile: true` adds only a quiet flat 10% tinted squircle behind the
///   large glyph (no gloss, no shadow).
class Kairos3DIcon extends StatefulWidget {
  const Kairos3DIcon({
    super.key,
    required this.name,
    this.size = 28.0,
    this.tint,
    this.active = true,
    this.showTile = false,
    this.tileSize,
    this.state = KairosIconState.idle,
    this.tiltOffset = Offset.zero,
  });

  final KairosIconName name;
  final double size;
  final Color? tint;
  final bool active;
  final bool showTile;
  final double? tileSize;
  final KairosIconState state;
  final Offset tiltOffset;

  @override
  State<Kairos3DIcon> createState() => _Kairos3DIconState();
}

class _Kairos3DIconState extends State<Kairos3DIcon> {
  static final Map<String, ui.Image> _imageCache = <String, ui.Image>{};
  ui.Image? _cached;

  static Color featureColorFor(KairosIconName name) => switch (name) {
    KairosIconName.alarm || KairosIconName.bell => Icon3DTokens.alarmTerracotta,
    KairosIconName.timer => Icon3DTokens.timerAmber,
    KairosIconName.stopwatch => Icon3DTokens.stopwatchIndigo,
    KairosIconName.focus => Icon3DTokens.focusSage,
    KairosIconName.worldClock => Icon3DTokens.worldTeal,
    KairosIconName.moments => Icon3DTokens.momentsRose,
    KairosIconName.widgets => Icon3DTokens.widgetsViolet,
    KairosIconName.settings => Icon3DTokens.settingsGraphite,
    KairosIconName.now => Icon3DTokens.alarmTerracotta,
    KairosIconName.delete => Icon3DTokens.deleteCrimson,
    KairosIconName.flame => Icon3DTokens.alarmTerracotta,
    KairosIconName.check || KairosIconName.shield => Icon3DTokens.focusSage,
    KairosIconName.moon => Icon3DTokens.stopwatchIndigo,
    KairosIconName.sound => Icon3DTokens.worldTeal,
    _ => Icon3DTokens.settingsGraphite,
  };

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ensureCachedImage();
  }

  @override
  void didUpdateWidget(covariant Kairos3DIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.name != widget.name ||
        oldWidget.size != widget.size ||
        oldWidget.tint != widget.tint ||
        oldWidget.active != widget.active ||
        oldWidget.state != widget.state) {
      _ensureCachedImage();
    }
  }

  void _ensureCachedImage() {
    final colours = KairosTheme.of(context).colours;
    final isDark = colours.isDark;
    final isActive = widget.active && widget.state != KairosIconState.muted;
    final baseColor =
        widget.tint ??
        (isActive ? featureColorFor(widget.name) : colours.textSecondary);
    final key =
        '${widget.name.name}-${widget.size.toStringAsFixed(1)}-$isDark-$isActive-${baseColor.toARGB32()}';

    final existing = _imageCache[key];
    if (existing != null) {
      _cached = existing;
      return;
    }

    const scale = 2.0;
    final px = (widget.size * scale).ceil().clamp(16, 256);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(scale, scale);

    final painter = _Minimal3DIconPainter(
      name: widget.name,
      baseColor: baseColor,
      isDark: isDark,
      active: isActive,
    );
    painter.paint(canvas, Size(widget.size, widget.size));
    final picture = recorder.endRecording();
    picture.toImage(px, px).then((img) {
      if (_imageCache.length > 200) {
        _imageCache.clear();
      }
      _imageCache[key] = img;
      if (mounted) setState(() => _cached = img);
    });
  }

  @override
  Widget build(BuildContext context) {
    final colours = KairosTheme.of(context).colours;
    final isDark = colours.isDark;
    final isActive = widget.active && widget.state != KairosIconState.muted;
    final baseColor =
        widget.tint ??
        (isActive ? featureColorFor(widget.name) : colours.textSecondary);

    final Widget glyph = _cached != null
        ? RawImage(
            image: _cached,
            width: widget.size,
            height: widget.size,
            filterQuality: FilterQuality.medium,
          )
        : CustomPaint(
            size: Size(widget.size, widget.size),
            painter: _Minimal3DIconPainter(
              name: widget.name,
              baseColor: baseColor,
              isDark: isDark,
              active: isActive,
            ),
          );

    final assetOrPainted = RepaintBoundary(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: Image.asset(
          'assets/icons3d/${widget.name.assetSlug}@2x.webp',
          width: widget.size,
          height: widget.size,
          errorBuilder: (_, __, ___) => glyph,
        ),
      ),
    );

    if (!widget.showTile) {
      return assetOrPainted;
    }

    final boxSize = widget.tileSize ?? math.max(widget.size * 1.55, 44.0);
    return Container(
      width: boxSize,
      height: boxSize,
      decoration: BoxDecoration(
        color: baseColor.withValues(alpha: isDark ? 0.14 : 0.10),
        borderRadius: BorderRadius.circular(boxSize * 0.28),
      ),
      child: Center(child: assetOrPainted),
    );
  }
}

class _Minimal3DIconPainter extends CustomPainter {
  _Minimal3DIconPainter({
    required this.name,
    required this.baseColor,
    required this.isDark,
    required this.active,
  });

  final KairosIconName name;
  final Color baseColor;
  final bool isDark;
  final bool active;

  bool get _isFeatureIcon => switch (name) {
    KairosIconName.alarm ||
    KairosIconName.timer ||
    KairosIconName.stopwatch ||
    KairosIconName.focus ||
    KairosIconName.worldClock ||
    KairosIconName.moments ||
    KairosIconName.widgets ||
    KairosIconName.settings ||
    KairosIconName.now => true,
    _ => false,
  };

  @override
  void paint(Canvas canvas, Size size) {
    // Normalize to a 48x48 design grid
    final scale = size.width / 48.0;
    canvas.save();
    canvas.scale(scale, scale);

    final smallCrisp = size.width <= 24.0;
    final topColor = Color.lerp(baseColor, Colors.white, isDark ? 0.28 : 0.18)!;
    final bottomColor = Color.lerp(
      baseColor,
      Colors.black,
      isDark ? 0.12 : 0.22,
    )!;
    final edgeColor = Color.lerp(baseColor, Colors.black, 0.32)!;

    Paint fillPaint(Rect rect) => Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: <Color>[topColor, bottomColor],
      ).createShader(rect);

    final outlinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = baseColor;

    final innerDetailPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = active ? Colors.white : baseColor;

    // Soft coloured shadow beneath (dropped at <=24dp)
    void drawShadowOval(Offset center, double w, double h) {
      if (smallCrisp || !active || !_isFeatureIcon) return;
      canvas.drawOval(
        Rect.fromCenter(center: center, width: w, height: h),
        Paint()
          ..color = baseColor.withValues(alpha: isDark ? 0.24 : 0.20)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 2.5),
      );
    }

    // Thin top-left crescent highlight (dropped at <=24dp)
    void drawCrescentHighlight(Offset center, double r) {
      if (smallCrisp || !active) return;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: r - 1.5),
        math.pi * 1.08,
        math.pi * 0.42,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.6
          ..strokeCap = StrokeCap.round
          ..color = Icon3DTokens.topHighlight,
      );
    }

    switch (name) {
      case KairosIconName.alarm:
        // Two bells on top + V-feet + round body + 10:10 hands
        drawShadowOval(const Offset(24, 44), 26, 5);
        // V-feet
        canvas.drawLine(
          const Offset(14, 37),
          const Offset(10, 43),
          outlinePaint..strokeWidth = 3.5,
        );
        canvas.drawLine(
          const Offset(34, 37),
          const Offset(38, 43),
          outlinePaint..strokeWidth = 3.5,
        );
        // Two bells (ear-like bumps)
        canvas.drawCircle(
          const Offset(11, 10),
          5.5,
          fillPaint(const Rect.fromLTWH(5, 4, 12, 12)),
        );
        canvas.drawCircle(
          const Offset(37, 10),
          5.5,
          fillPaint(const Rect.fromLTWH(31, 4, 12, 12)),
        );
        // Body
        const bodyCenter = Offset(24, 25);
        const bodyRect = Rect.fromLTWH(8, 9, 32, 32);
        if (!smallCrisp && active) {
          canvas.drawCircle(
            const Offset(24, 27),
            16,
            Paint()..color = edgeColor,
          );
        }
        canvas.drawCircle(bodyCenter, 16, fillPaint(bodyRect));
        drawCrescentHighlight(bodyCenter, 16);
        // 10:10 hands
        canvas.drawLine(bodyCenter, const Offset(17, 20), innerDetailPaint);
        canvas.drawLine(bodyCenter, const Offset(32, 20), innerDetailPaint);
        break;

      case KairosIconName.timer:
        // Thin ring + filled pie wedge + small top crown (no hands)
        drawShadowOval(const Offset(24, 44), 24, 5);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(19, 3, 10, 4.5),
            const Radius.circular(2),
          ),
          fillPaint(const Rect.fromLTWH(19, 3, 10, 5)),
        );
        const c = Offset(24, 26);
        const r = 16.5;
        canvas.drawCircle(
          c,
          r,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.2
            ..color = baseColor,
        );
        // Filled pie wedge (distinctive!)
        canvas.drawArc(
          Rect.fromCircle(center: c, radius: 11.5),
          -math.pi / 2,
          math.pi * 0.85,
          true,
          fillPaint(Rect.fromCircle(center: c, radius: 11.5)),
        );
        break;

      case KairosIconName.stopwatch:
        // Round body + TOP button + SIDE button + single needle + ticks
        drawShadowOval(const Offset(24, 44), 24, 5);
        // Top button
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(20, 3, 8, 5),
            const Radius.circular(2),
          ),
          fillPaint(const Rect.fromLTWH(20, 3, 8, 5)),
        );
        // Side button (top-right)
        canvas.save();
        canvas.translate(38, 12);
        canvas.rotate(math.pi / 4);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-3, -2.5, 6, 5),
            const Radius.circular(1.5),
          ),
          fillPaint(const Rect.fromLTWH(-3, -3, 6, 6)),
        );
        canvas.restore();

        const c = Offset(24, 26);
        const rect = Rect.fromLTWH(8, 10, 32, 32);
        if (!smallCrisp && active) {
          canvas.drawCircle(
            const Offset(24, 28),
            16,
            Paint()..color = edgeColor,
          );
        }
        canvas.drawCircle(c, 16, fillPaint(rect));
        drawCrescentHighlight(c, 16);
        // Tick marks
        for (var i = 0; i < 8; i++) {
          final a = i * math.pi / 4;
          canvas.drawLine(
            Offset(c.dx + 11 * math.cos(a), c.dy + 11 * math.sin(a)),
            Offset(c.dx + 13.5 * math.cos(a), c.dy + 13.5 * math.sin(a)),
            Paint()
              ..strokeWidth = 1.8
              ..strokeCap = StrokeCap.round
              ..color = Colors.white.withValues(alpha: 0.75),
          );
        }
        // Single needle
        canvas.drawLine(c, const Offset(31, 18), innerDetailPaint);
        canvas.drawCircle(c, 2.2, Paint()..color = Colors.white);
        break;

      case KairosIconName.focus:
        // Concentric target rings + solid centre dot + 4 short corner brackets
        const c = Offset(24, 24);
        // 4 corner brackets
        final bracketPaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.2
          ..strokeCap = StrokeCap.round
          ..color = baseColor;
        const b = 7.0;
        const len = 7.0;
        // Top-left
        canvas.drawPath(
          Path()
            ..moveTo(b, b + len)
            ..lineTo(b, b)
            ..lineTo(b + len, b),
          bracketPaint,
        );
        // Top-right
        canvas.drawPath(
          Path()
            ..moveTo(48 - b - len, b)
            ..lineTo(48 - b, b)
            ..lineTo(48 - b, b + len),
          bracketPaint,
        );
        // Bottom-left
        canvas.drawPath(
          Path()
            ..moveTo(b, 48 - b - len)
            ..lineTo(b, 48 - b)
            ..lineTo(b + len, 48 - b),
          bracketPaint,
        );
        // Bottom-right
        canvas.drawPath(
          Path()
            ..moveTo(48 - b - len, 48 - b)
            ..lineTo(48 - b, 48 - b)
            ..lineTo(48 - b, 48 - b - len),
          bracketPaint,
        );
        // Outer & middle rings + solid centre dot
        canvas.drawCircle(
          c,
          12.5,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3.0
            ..color = baseColor,
        );
        canvas.drawCircle(
          c,
          5.2,
          fillPaint(Rect.fromCircle(center: c, radius: 5.2)),
        );
        break;

      case KairosIconName.worldClock:
        // Globe with tilted axis, 2 meridian curves, 1 latitude line, orbiting dot
        drawShadowOval(const Offset(24, 44), 24, 5);
        const c = Offset(24, 24);
        const rect = Rect.fromLTWH(8, 8, 32, 32);
        if (!smallCrisp && active) {
          canvas.drawCircle(
            const Offset(24, 26),
            16,
            Paint()..color = edgeColor,
          );
        }
        canvas.drawCircle(c, 16, fillPaint(rect));
        drawCrescentHighlight(c, 16);
        canvas.save();
        canvas.translate(24, 24);
        canvas.rotate(-0.28);
        final linePaint = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..color = Colors.white.withValues(alpha: 0.85);
        canvas.drawOval(
          Rect.fromCenter(center: Offset.zero, width: 14, height: 30),
          linePaint,
        );
        canvas.drawLine(const Offset(-15, 0), const Offset(15, 0), linePaint);
        canvas.restore();
        // Tiny orbiting dot
        canvas.drawCircle(
          const Offset(41, 13),
          3.2,
          fillPaint(const Rect.fromLTWH(37, 9, 8, 8)),
        );
        break;

      case KairosIconName.moments:
        // Calendar page with binding bar + 2 rings on top + small star
        drawShadowOval(const Offset(24, 44), 26, 5);
        if (!active) {
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(8, 10, 32, 30),
              const Radius.circular(6),
            ),
            outlinePaint,
          );
          canvas.drawLine(
            const Offset(8, 19),
            const Offset(40, 19),
            outlinePaint,
          );
          canvas.drawLine(
            const Offset(16, 6),
            const Offset(16, 13),
            outlinePaint,
          );
          canvas.drawLine(
            const Offset(32, 6),
            const Offset(32, 13),
            outlinePaint,
          );
        } else {
          const calRect = Rect.fromLTWH(8, 10, 32, 30);
          if (!smallCrisp) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                const Rect.fromLTWH(8, 12, 32, 30),
                const Radius.circular(6),
              ),
              Paint()..color = edgeColor,
            );
          }
          canvas.drawRRect(
            RRect.fromRectAndRadius(calRect, const Radius.circular(6)),
            fillPaint(calRect),
          );
          // Binding bar + 2 rings on top
          canvas.drawLine(
            const Offset(16, 6),
            const Offset(16, 13),
            outlinePaint..strokeWidth = 3.5,
          );
          canvas.drawLine(
            const Offset(32, 6),
            const Offset(32, 13),
            outlinePaint..strokeWidth = 3.5,
          );
          canvas.drawLine(
            const Offset(11, 19),
            const Offset(37, 19),
            Paint()
              ..strokeWidth = 2.2
              ..color = Colors.white.withValues(alpha: 0.7),
          );
          // Small 4-point star
          final star = Path()
            ..moveTo(24, 23)
            ..lineTo(26.2, 28)
            ..lineTo(31, 30)
            ..lineTo(26.2, 32)
            ..lineTo(24, 37)
            ..lineTo(21.8, 32)
            ..lineTo(17, 30)
            ..lineTo(21.8, 28)
            ..close();
          canvas.drawPath(star, Paint()..color = Colors.white);
        }
        break;

      case KairosIconName.widgets:
        // 4 tiles in 2x2 grid with top-right tile lifted/rotated
        final tilePaint = active
            ? fillPaint(const Rect.fromLTWH(8, 8, 32, 32))
            : outlinePaint;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(8, 8, 14, 14),
            const Radius.circular(3.5),
          ),
          tilePaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(8, 26, 14, 14),
            const Radius.circular(3.5),
          ),
          tilePaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(26, 26, 14, 14),
            const Radius.circular(3.5),
          ),
          tilePaint,
        );
        // Lifted/rotated top-right tile
        canvas.save();
        canvas.translate(34, 14);
        canvas.rotate(0.18);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(-7, -7, 14, 14),
            const Radius.circular(3.5),
          ),
          tilePaint,
        );
        canvas.restore();
        break;

      case KairosIconName.settings:
        // 8-tooth gear
        final gearPaint = fillPaint(const Rect.fromLTWH(8, 8, 32, 32));
        for (var i = 0; i < 8; i++) {
          canvas.save();
          canvas.translate(24, 24);
          canvas.rotate(i * math.pi / 4);
          canvas.drawRRect(
            RRect.fromRectAndRadius(
              const Rect.fromLTWH(-3.5, -19, 7, 7),
              const Radius.circular(2),
            ),
            gearPaint,
          );
          canvas.restore();
        }
        canvas.drawCircle(const Offset(24, 24), 13.5, gearPaint);
        canvas.drawCircle(
          const Offset(24, 24),
          5.5,
          Paint()..color = isDark ? Colors.black87 : Colors.white,
        );
        break;

      case KairosIconName.now:
        // Clock face for Now tab
        const c = Offset(24, 24);
        if (!active) {
          canvas.drawCircle(c, 16, outlinePaint);
          canvas.drawLine(c, const Offset(24, 14), outlinePaint);
          canvas.drawLine(c, const Offset(31, 24), outlinePaint);
        } else {
          canvas.drawCircle(
            c,
            16,
            fillPaint(const Rect.fromLTWH(8, 8, 32, 32)),
          );
          drawCrescentHighlight(c, 16);
          canvas.drawLine(c, const Offset(24, 14), innerDetailPaint);
          canvas.drawLine(c, const Offset(31, 24), innerDetailPaint);
        }
        break;

      case KairosIconName.add:
        canvas.drawLine(
          const Offset(24, 10),
          const Offset(24, 38),
          outlinePaint..strokeWidth = 4.2,
        );
        canvas.drawLine(
          const Offset(10, 24),
          const Offset(38, 24),
          outlinePaint..strokeWidth = 4.2,
        );
        break;

      case KairosIconName.delete:
        canvas.drawLine(
          const Offset(11, 13),
          const Offset(37, 13),
          outlinePaint,
        );
        canvas.drawLine(const Offset(19, 9), const Offset(29, 9), outlinePaint);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(13, 13, 22, 26),
            const Radius.circular(4),
          ),
          outlinePaint,
        );
        break;

      case KairosIconName.check:
        canvas.drawPath(
          Path()
            ..moveTo(11, 25)
            ..lineTo(20, 34)
            ..lineTo(37, 15),
          outlinePaint..strokeWidth = 4.2,
        );
        break;

      case KairosIconName.shield:
        final p = Path()
          ..moveTo(24, 7)
          ..lineTo(38, 13)
          ..quadraticBezierTo(37, 30, 24, 41)
          ..quadraticBezierTo(11, 30, 10, 13)
          ..close();
        canvas.drawPath(p, outlinePaint);
        break;

      case KairosIconName.bell:
        final p = Path()
          ..moveTo(14, 31)
          ..lineTo(14, 21)
          ..arcToPoint(const Offset(34, 21), radius: const Radius.circular(10))
          ..lineTo(34, 31)
          ..lineTo(38, 35)
          ..lineTo(10, 35)
          ..close();
        canvas.drawPath(p, outlinePaint);
        canvas.drawCircle(
          const Offset(24, 39),
          2.5,
          Paint()..color = baseColor,
        );
        break;

      case KairosIconName.moon:
        final p = Path()
          ..addOval(const Rect.fromLTWH(10, 10, 26, 26))
          ..addOval(const Rect.fromLTWH(19, 7, 22, 22))
          ..fillType = PathFillType.evenOdd;
        canvas.drawPath(p, Paint()..color = baseColor);
        break;

      case KairosIconName.flame:
        final p = Path()
          ..moveTo(24, 7)
          ..quadraticBezierTo(38, 19, 32, 34)
          ..quadraticBezierTo(24, 42, 16, 34)
          ..quadraticBezierTo(10, 19, 24, 7)
          ..close();
        canvas.drawPath(p, fillPaint(const Rect.fromLTWH(10, 7, 28, 34)));
        break;

      case KairosIconName.sound:
        canvas.drawLine(
          const Offset(28, 10),
          const Offset(28, 32),
          outlinePaint,
        );
        canvas.drawLine(
          const Offset(28, 10),
          const Offset(36, 14),
          outlinePaint,
        );
        canvas.drawCircle(const Offset(22, 33), 6, Paint()..color = baseColor);
        break;

      case KairosIconName.share:
        canvas.drawLine(
          const Offset(24, 32),
          const Offset(24, 10),
          outlinePaint,
        );
        canvas.drawPath(
          Path()
            ..moveTo(16, 18)
            ..lineTo(24, 10)
            ..lineTo(32, 18),
          outlinePaint,
        );
        break;

      case KairosIconName.pin:
        canvas.drawCircle(const Offset(24, 16), 7, Paint()..color = baseColor);
        canvas.drawLine(
          const Offset(24, 23),
          const Offset(24, 40),
          outlinePaint,
        );
        break;

      case KairosIconName.info:
        canvas.drawCircle(const Offset(24, 24), 15, outlinePaint);
        canvas.drawCircle(const Offset(24, 16), 2, Paint()..color = baseColor);
        canvas.drawLine(
          const Offset(24, 22),
          const Offset(24, 33),
          outlinePaint,
        );
        break;

      case KairosIconName.refresh:
        canvas.drawArc(
          const Rect.fromLTWH(10, 10, 28, 28),
          0.3,
          math.pi * 1.6,
          false,
          outlinePaint,
        );
        break;

      case KairosIconName.chevron:
        canvas.drawPath(
          Path()
            ..moveTo(19, 12)
            ..lineTo(31, 24)
            ..lineTo(19, 36),
          outlinePaint,
        );
        break;

      case KairosIconName.back:
        canvas.drawPath(
          Path()
            ..moveTo(29, 12)
            ..lineTo(17, 24)
            ..lineTo(29, 36),
          outlinePaint,
        );
        break;
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _Minimal3DIconPainter oldDelegate) =>
      oldDelegate.name != name ||
      oldDelegate.baseColor != baseColor ||
      oldDelegate.isDark != isDark ||
      oldDelegate.active != active;
}
