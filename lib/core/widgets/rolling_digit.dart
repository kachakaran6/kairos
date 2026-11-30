import 'package:flutter/material.dart';

/// Rolling digit transition with tabular fixed slot. Old slides up 40%/fades; new slides from below/fades.
class RollingDigit extends StatefulWidget {
  const RollingDigit({
    super.key,
    required this.digit,
    required this.style,
    this.width = 0.62,
    this.height = 1.1,
    this.reduceMotion = false,
    this.duration = const Duration(milliseconds: 320),
  });

  final String digit;
  final TextStyle style;
  final double width;
  final double height;
  final bool reduceMotion;
  final Duration duration;

  @override
  State<RollingDigit> createState() => _RollingDigitState();
}

class _RollingDigitState extends State<RollingDigit>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late String _oldDigit;

  @override
  void initState() {
    super.initState();
    _oldDigit = widget.digit;
    _controller = AnimationController(vsync: this, duration: widget.duration)
      ..value = 1.0;
  }

  @override
  void didUpdateWidget(RollingDigit oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.digit != widget.digit) {
      _oldDigit = oldWidget.digit;
      _controller.duration = widget.reduceMotion
          ? const Duration(milliseconds: 80)
          : widget.duration;
      _controller.reset();
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final fontSize = widget.style.fontSize ?? 14;
    final charCount = widget.digit.isEmpty ? 1 : widget.digit.length;
    final slotWidth = fontSize * widget.width * charCount;
    final slotHeight = fontSize * widget.height;
    final duration = widget.reduceMotion
        ? const Duration(milliseconds: 80)
        : widget.duration;
    _controller.duration = duration;

    final animation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );

    return RepaintBoundary(
      child: SizedBox(
        width: slotWidth,
        height: slotHeight,
        child: ClipRect(
          child: AnimatedBuilder(
            animation: animation,
            builder: (context, _) {
              final t = animation.value;
              return Stack(
                alignment: Alignment.center,
                children: <Widget>[
                  if (_controller.isAnimating)
                    // old digit slides up 40% and fades out
                    SlideTransition(
                      position: Tween<Offset>(
                        begin: Offset.zero,
                        end: const Offset(0, -0.4),
                      ).animate(animation),
                      child: Opacity(
                        opacity: (1.0 - t).clamp(0.0, 1.0),
                        child: _digitText(_oldDigit, widget.style),
                      ),
                    ),
                  // new digit slides in from below 40% and fades in
                  SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0, 0.4),
                      end: Offset.zero,
                    ).animate(animation),
                    child: Opacity(
                      opacity: _controller.isAnimating
                          ? t.clamp(0.0, 1.0)
                          : 1.0,
                      child: _digitText(widget.digit, widget.style),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _digitText(String digit, TextStyle style) {
    return SizedBox.expand(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          digit,
          maxLines: 1,
          softWrap: false,
          style: style.copyWith(
            fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}

/// Thin accent sweep around/beside seconds; 60fps AnimationController driven.
class SmoothSecondsSweep extends StatefulWidget {
  const SmoothSecondsSweep({super.key, required this.color, this.size = 28});

  final Color color;
  final double size;

  @override
  State<SmoothSecondsSweep> createState() => _SmoothSecondsSweepState();
}

class _SmoothSecondsSweepState extends State<SmoothSecondsSweep>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 1),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.of(context).disableAnimations;
    if (reduceMotion) return SizedBox(width: widget.size, height: widget.size);
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) => CustomPaint(
          painter: _SweepPainter(_controller.value, widget.color),
        ),
      ),
    );
  }
}

class _SweepPainter extends CustomPainter {
  _SweepPainter(this.progress, this.color);

  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (size.shortestSide / 2) - 1;
    final track = Paint()
      ..color = color.withValues(alpha: 0.15)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(center, radius, track);
    final arc = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 1.5;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -3.14159 / 2,
      progress * 6.28318,
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(_SweepPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
