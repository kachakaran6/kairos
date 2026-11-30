import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/spacing_tokens.dart';
import '../../../core/theme/theme_extension.dart';
import '../../../core/time/clock_provider.dart';
import '../../../core/widgets/depth/depth_button.dart';
import '../../../core/widgets/depth/raised_card.dart';
import '../../../core/widgets/kairos_3d_icon.dart';
import '../../../core/widgets/kairos_chips.dart';
import '../../../core/widgets/kairos_scaffold.dart';
import 'timer_controller.dart';

const _timerChannel = MethodChannel('app.kairos/timers');

/// Multi-timer countdown with background UTC persistence, presets, +1 min,
/// tactile DepthButtons, and circular progress ring.
class TimerPage extends ConsumerStatefulWidget {
  const TimerPage({super.key, this.initialMinutes = 5});

  final int initialMinutes;

  @override
  ConsumerState<TimerPage> createState() => _TimerPageState();
}

class _TimerPageState extends ConsumerState<TimerPage> {
  static const List<int> _presets = <int>[1, 5, 10, 25];
  Timer? _uiTick;
  final Set<String> _alertedIds = <String>{};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (widget.initialMinutes != 5) {
        final list = ref.read(timerListProvider);
        if (list.isNotEmpty && !list.first.running) {
          ref
              .read(timerListProvider.notifier)
              .setDuration(list.first.id, widget.initialMinutes);
        }
      }
    });
    _uiTick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final nowUtc = ref.read(clockProvider).nowUtc();
      final timers = ref.read(timerListProvider);
      for (final t in timers) {
        if (t.running && t.currentRemaining(nowUtc) == 0) {
          if (_alertedIds.add(t.id)) {
            ref.read(timerListProvider.notifier).markFinished(t.id);
            HapticFeedback.heavyImpact();
            _showFinished(t.label);
          }
        } else if (t.running) {
          _alertedIds.remove(t.id);
        }
      }
      setState(() {});
    });
  }

  @override
  void dispose() {
    _uiTick?.cancel();
    super.dispose();
  }

  String _formatHms(int totalSeconds) {
    final h = (totalSeconds ~/ 3600).toString().padLeft(2, '0');
    final m = ((totalSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  Future<void> _showFinished(String label) {
    return showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Time's up"),
        content: Text('$label has finished.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final nowUtc = ref.read(clockProvider).nowUtc();
    final timers = ref.watch(timerListProvider);
    final primary = timers.first;
    final remaining = primary.currentRemaining(nowUtc);
    final progress = primary.totalSeconds > 0
        ? remaining / primary.totalSeconds
        : 0.0;

    return KairosScaffold(
      title: 'Timer',
      showBackButton: true,
      actions: <Widget>[
        DepthButton(
          onPressed: () => ref.read(timerListProvider.notifier).addPreset(5),
          variant: DepthButtonVariant.icon,
          semanticsLabel: 'Add another timer',
          icon: const Kairos3DIcon(name: KairosIconName.add, size: 20),
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: Space.md),
        children: <Widget>[
          Center(
            child: SizedBox(
              width: 268,
              height: 268,
              child: CustomPaint(
                painter: _RingPainter(
                  progress: progress,
                  track: colours.border,
                  arc: colours.accent,
                ),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      const Kairos3DIcon(name: KairosIconName.timer, size: 28),
                      const SizedBox(height: Space.xs),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _formatHms(remaining),
                          style: kairos.typeScale.display.copyWith(
                            fontSize: 48,
                            fontWeight: FontWeight.w200,
                            color: colours.textPrimary,
                            fontFeatures: const <FontFeature>[
                              FontFeature.tabularFigures(),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: Space.lg),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: Space.xs,
            runSpacing: Space.xs,
            children: _presets.map((minutes) {
              return KairosChoiceChip(
                label: '$minutes min',
                selected: primary.totalSeconds == minutes * 60,
                onSelected: (_) => ref
                    .read(timerListProvider.notifier)
                    .setDuration(primary.id, minutes),
              );
            }).toList(),
          ),
          const SizedBox(height: Space.lg),
          Row(
            children: <Widget>[
              Expanded(
                child: DepthButton(
                  onPressed: () => ref
                      .read(timerListProvider.notifier)
                      .addMinute(primary.id),
                  label: '+1 min',
                  variant: DepthButtonVariant.secondary,
                ),
              ),
              const SizedBox(width: Space.sm),
              Expanded(
                child: DepthButton(
                  onPressed: () =>
                      ref.read(timerListProvider.notifier).reset(primary.id),
                  label: 'Reset',
                  variant: DepthButtonVariant.secondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.md),
          DepthButton(
            onPressed: () =>
                ref.read(timerListProvider.notifier).toggle(primary.id),
            label: primary.running ? 'Pause' : 'Start',
            variant: DepthButtonVariant.primary,
          ),
          const SizedBox(height: Space.sm),
          // 10-second test button — fires a real OS notification in 10 s
          DepthButton(
            onPressed: () {
              final nowUtc = ref.read(clockProvider).nowUtc();
              final endUtc = nowUtc.add(const Duration(seconds: 10));
              unawaited(
                _timerChannel
                    .invokeMethod<void>('scheduleTimer', <String, dynamic>{
                      'timerId': 'test-10s',
                      'label': 'Test Timer (10 s)',
                      'endTimeEpochMs': endUtc.millisecondsSinceEpoch,
                    }),
              );
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    '⏱ Test: notification fires in 10 seconds — '
                    'background the app now to verify.',
                  ),
                  duration: Duration(seconds: 5),
                ),
              );
            },
            label: 'Test (10 s)',
            variant: DepthButtonVariant.secondary,
          ),
          if (timers.length > 1) ...<Widget>[
            const SizedBox(height: Space.xl),
            Text(
              'CONCURRENT TIMERS',
              style: kairos.typeScale.label.copyWith(
                color: colours.textTertiary,
              ),
            ),
            const SizedBox(height: Space.sm),
            for (final t in timers.skip(1)) ...<Widget>[
              Padding(
                padding: const EdgeInsets.only(bottom: Space.sm),
                child: RaisedCard(
                  padding: const EdgeInsets.all(Space.md),
                  child: Row(
                    children: <Widget>[
                      const Kairos3DIcon(
                        name: KairosIconName.timer,
                        size: 22,
                        showTile: true,
                        tileSize: 42,
                      ),
                      const SizedBox(width: Space.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              t.label,
                              style: kairos.typeScale.body.copyWith(
                                fontWeight: FontWeight.w600,
                                color: colours.textPrimary,
                              ),
                            ),
                            Text(
                              _formatHms(t.currentRemaining(nowUtc)),
                              style: kairos.typeScale.caption.copyWith(
                                color: colours.accent,
                                fontFeatures: const <FontFeature>[
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      DepthButton(
                        onPressed: () =>
                            ref.read(timerListProvider.notifier).toggle(t.id),
                        label: t.running ? 'Pause' : 'Start',
                        height: 40,
                        variant: DepthButtonVariant.secondary,
                      ),
                      IconButton(
                        onPressed: () =>
                            ref.read(timerListProvider.notifier).remove(t.id),
                        icon: const Kairos3DIcon(
                          name: KairosIconName.delete,
                          size: 18,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({
    required this.progress,
    required this.track,
    required this.arc,
  });

  final double progress;
  final Color track;
  final Color arc;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 12;
    const strokeWidth = 6.0;

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = track;
    canvas.drawCircle(center, radius, trackPaint);

    final arcPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = strokeWidth
      ..color = arc;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      arcPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter old) =>
      old.progress != progress || old.arc != arc || old.track != track;
}
