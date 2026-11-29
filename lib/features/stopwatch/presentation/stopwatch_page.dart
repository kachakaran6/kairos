import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/spacing_tokens.dart';
import '../../../core/theme/theme_extension.dart';
import '../../../core/time/clock_provider.dart';
import '../../../core/widgets/depth/depth_button.dart';
import '../../../core/widgets/depth/raised_card.dart';
import '../../../core/widgets/kairos_3d_icon.dart';
import '../../../core/widgets/kairos_scaffold.dart';
import 'stopwatch_controller.dart';

/// Monotonic persistent stopwatch with true split lap durations, best/worst
/// lap badges, sweeping dial, and DepthButtons.
class StopwatchPage extends ConsumerStatefulWidget {
  const StopwatchPage({super.key});

  @override
  ConsumerState<StopwatchPage> createState() => _StopwatchPageState();
}

class _StopwatchPageState extends ConsumerState<StopwatchPage> {
  Timer? _repaint;

  @override
  void initState() {
    super.initState();
    _syncTicker();
  }

  void _syncTicker() {
    final running = ref.read(stopwatchProvider).running;
    if (running && _repaint == null) {
      _repaint = Timer.periodic(const Duration(milliseconds: 30), (_) {
        if (mounted) setState(() {});
      });
    } else if (!running && _repaint != null) {
      _repaint?.cancel();
      _repaint = null;
    }
  }

  @override
  void dispose() {
    _repaint?.cancel();
    super.dispose();
  }

  String _formatMain(Duration value) {
    final minutes = value.inMinutes.toString().padLeft(2, '0');
    final seconds = value.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String _formatCentis(Duration value) {
    final centis = (value.inMilliseconds.remainder(1000) ~/ 10)
        .toString()
        .padLeft(2, '0');
    return '.$centis';
  }

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final sw = ref.watch(stopwatchProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _syncTicker();
    });

    final nowUtc = ref.read(clockProvider).nowUtc();
    final elapsed = sw.elapsedAt(nowUtc);
    final secondsSweep = (elapsed.inMilliseconds % 60000) / 60000.0;
    final splits = sw.lapSplitsMs;

    int? bestMs;
    int? worstMs;
    if (splits.length > 1) {
      bestMs = splits.reduce(math.min);
      worstMs = splits.reduce(math.max);
    }

    return KairosScaffold(
      title: 'Stopwatch',
      showBackButton: true,
      body: Column(
        children: <Widget>[
          const SizedBox(height: Space.md),
          Center(
            child: SizedBox(
              width: 264,
              height: 264,
              child: CustomPaint(
                painter: _StopwatchDialPainter(
                  sweepProgress: secondsSweep,
                  trackColor: colours.border,
                  accentColor: colours.accent,
                  tickColor: colours.textTertiary.withValues(alpha: 0.4),
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Kairos3DIcon(
                        name: KairosIconName.stopwatch,
                        size: 24,
                      ),
                      const SizedBox(height: Space.xs),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: <Widget>[
                            Text(
                              _formatMain(elapsed),
                              style: kairos.typeScale.display.copyWith(
                                fontSize: 44,
                                fontWeight: FontWeight.w200,
                                color: colours.textPrimary,
                                fontFeatures: const <FontFeature>[
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            Text(
                              _formatCentis(elapsed),
                              style: kairos.typeScale.title.copyWith(
                                fontSize: 20,
                                fontWeight: FontWeight.w400,
                                color: colours.accent,
                                fontFeatures: const <FontFeature>[
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: Space.lg),
          Expanded(
            child: splits.isEmpty
                ? Center(
                    child: Text(
                      'Tap Lap while running to record splits.',
                      style: kairos.typeScale.caption.copyWith(
                        color: colours.textTertiary,
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: splits.length,
                    separatorBuilder: (_, __) =>
                        const SizedBox(height: Space.xs),
                    itemBuilder: (context, index) {
                      final splitMs = splits[index];
                      final split = Duration(milliseconds: splitMs);
                      final isBest = bestMs != null && splitMs == bestMs;
                      final isWorst = worstMs != null && splitMs == worstMs;
                      return RaisedCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.md,
                          vertical: Space.sm,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: <Widget>[
                            Row(
                              children: <Widget>[
                                Text(
                                  'Lap ${splits.length - index}',
                                  style: kairos.typeScale.body.copyWith(
                                    color: colours.textSecondary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                if (isBest || isWorst) ...<Widget>[
                                  const SizedBox(width: Space.sm),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 8,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color:
                                          (isBest
                                                  ? colours.accent
                                                  : colours.danger)
                                              .withValues(alpha: 0.14),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      isBest ? 'Best' : 'Slowest',
                                      style: kairos.typeScale.caption.copyWith(
                                        color: isBest
                                            ? colours.accent
                                            : colours.danger,
                                        fontWeight: FontWeight.w700,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              '${_formatMain(split)}${_formatCentis(split)}',
                              style: kairos.typeScale.body.copyWith(
                                color: isBest
                                    ? colours.accent
                                    : (isWorst
                                          ? colours.danger
                                          : colours.textPrimary),
                                fontWeight: FontWeight.w600,
                                fontFeatures: const <FontFeature>[
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
          const SizedBox(height: Space.md),
          Row(
            children: <Widget>[
              Expanded(
                child: DepthButton(
                  onPressed: sw.running
                      ? () => ref.read(stopwatchProvider.notifier).lap()
                      : () => ref.read(stopwatchProvider.notifier).reset(),
                  label: sw.running ? 'Lap' : 'Reset',
                  variant: DepthButtonVariant.secondary,
                ),
              ),
              const SizedBox(width: Space.sm),
              Expanded(
                child: DepthButton(
                  onPressed: () =>
                      ref.read(stopwatchProvider.notifier).toggle(),
                  label: sw.running ? 'Stop' : 'Start',
                  variant: DepthButtonVariant.primary,
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.md),
        ],
      ),
    );
  }
}

class _StopwatchDialPainter extends CustomPainter {
  _StopwatchDialPainter({
    required this.sweepProgress,
    required this.trackColor,
    required this.accentColor,
    required this.tickColor,
  });

  final double sweepProgress;
  final Color trackColor;
  final Color accentColor;
  final Color tickColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 12;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0
        ..color = trackColor,
    );

    final tickPaint = Paint()
      ..strokeWidth = 1.5
      ..strokeCap = StrokeCap.round
      ..color = tickColor;

    for (var i = 0; i < 60; i++) {
      final angle = (i / 60.0) * 2 * math.pi - math.pi / 2;
      final isMajor = i % 5 == 0;
      final inner = radius - (isMajor ? 11.0 : 6.0);
      canvas.drawLine(
        Offset(
          center.dx + inner * math.cos(angle),
          center.dy + inner * math.sin(angle),
        ),
        Offset(
          center.dx + radius * math.cos(angle),
          center.dy + radius * math.sin(angle),
        ),
        tickPaint,
      );
    }

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * sweepProgress,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round
        ..color = accentColor,
    );
  }

  @override
  bool shouldRepaint(covariant _StopwatchDialPainter old) =>
      old.sweepProgress != sweepProgress || old.accentColor != accentColor;
}
