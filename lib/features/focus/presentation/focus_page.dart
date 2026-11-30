import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/radius_tokens.dart';
import '../../../core/design/spacing_tokens.dart';
import '../../../core/theme/theme_extension.dart';
import '../../../core/time/clock_provider.dart';
import '../../../core/widgets/depth/depth_button.dart';
import '../../../core/widgets/depth/raised_card.dart';
import '../../../core/widgets/kairos_3d_icon.dart';
import '../../../core/widgets/kairos_chips.dart';
import '../../../core/widgets/kairos_scaffold.dart';
import 'focus_controller.dart';
import 'focus_lock_section.dart';

enum AmbientSound {
  off('None'),
  rain('Gentle Rain'),
  whiteNoise('White Noise'),
  forest('Forest Wind'),
  campfire('Campfire');

  const AmbientSound(this.label);
  final String label;
}

/// Persistent Deep Focus & Pomodoro timer with real session/streak storage,
/// ambient soundscape selector, DepthButtons, and 3D icons.
class FocusPage extends ConsumerStatefulWidget {
  const FocusPage({super.key});

  @override
  ConsumerState<FocusPage> createState() => _FocusPageState();
}

class _FocusPageState extends ConsumerState<FocusPage> {
  Timer? _uiTick;
  bool _completedTriggered = false;

  @override
  void initState() {
    super.initState();
    _uiTick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final nowUtc = ref.read(clockProvider).nowUtc();
      final focus = ref.read(focusProvider);
      if (focus.running && focus.currentRemaining(nowUtc) == 0) {
        if (!_completedTriggered) {
          _completedTriggered = true;
          HapticFeedback.heavyImpact();
          ref.read(focusProvider.notifier).completePhase();
        }
      } else if (focus.running) {
        _completedTriggered = false;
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

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final focus = ref.watch(focusProvider);
    final nowUtc = ref.read(clockProvider).nowUtc();
    final remaining = focus.currentRemaining(nowUtc);
    final progress = focus.totalSeconds > 0
        ? remaining / focus.totalSeconds
        : 0.0;
    final activeDays = focus.weeklyCounts.where((c) => c > 0).length;

    return KairosScaffold(
      title: 'Focus',
      showBackButton: true,
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: Space.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: colours.accent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(RadiusTokens.pill),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    const Kairos3DIcon(name: KairosIconName.focus, size: 18),
                    const SizedBox(width: 8),
                    Text(
                      focus.resting
                          ? 'REST BREAK'
                          : 'DEEP FOCUS · ${focus.completedSessions} DONE',
                      style: kairos.typeScale.caption.copyWith(
                        color: colours.accent,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.0,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: Space.lg),
            Center(
              child: SizedBox(
                width: 248,
                height: 248,
                child: CustomPaint(
                  painter: _FocusRingPainter(
                    progress: progress,
                    trackColor: colours.border,
                    arcColor: colours.accent,
                  ),
                  child: Center(
                    child: FittedBox(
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
                  ),
                ),
              ),
            ),
            const SizedBox(height: Space.lg),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: Space.xs,
              runSpacing: Space.xs,
              children: <int>[15, 25, 45, 50].map((min) {
                return KairosChoiceChip(
                  label: '$min min',
                  selected: focus.workMinutes == min,
                  onSelected: (_) =>
                      ref.read(focusProvider.notifier).selectDuration(min),
                );
              }).toList(),
            ),
            const SizedBox(height: Space.lg),
            Row(
              children: <Widget>[
                Expanded(
                  child: DepthButton(
                    onPressed: () => ref.read(focusProvider.notifier).reset(),
                    label: 'Reset',
                    variant: DepthButtonVariant.secondary,
                  ),
                ),
                const SizedBox(width: Space.sm),
                Expanded(
                  flex: 2,
                  child: DepthButton(
                    onPressed: () => ref.read(focusProvider.notifier).toggle(),
                    label: focus.running
                        ? 'Pause'
                        : (focus.resting ? 'Start Break' : 'Start Focus'),
                    variant: DepthButtonVariant.primary,
                  ),
                ),
              ],
            ),
            const FocusLockSection(),
            const SizedBox(height: Space.xl),
            RaisedCard(
              padding: const EdgeInsets.all(Space.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Kairos3DIcon(
                        name: KairosIconName.sound,
                        size: 20,
                        showTile: true,
                        tileSize: 38,
                      ),
                      const SizedBox(width: Space.sm),
                      Text(
                        'Ambient Soundscape',
                        style: kairos.typeScale.section.copyWith(
                          color: colours.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.sm),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: AmbientSound.values.map((s) {
                        final selected = focus.soundName == s.label;
                        return Padding(
                          padding: const EdgeInsets.only(right: Space.xs),
                          child: KairosChoiceChip(
                            label: s.label,
                            selected: selected,
                            onSelected: (_) => ref
                                .read(focusProvider.notifier)
                                .setSoundName(s.label),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: Space.md),
            RaisedCard(
              padding: const EdgeInsets.all(Space.md),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Text(
                        'Weekly Activity & Streak',
                        style: kairos.typeScale.section.copyWith(
                          color: colours.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Row(
                        children: <Widget>[
                          const Kairos3DIcon(
                            name: KairosIconName.flame,
                            size: 16,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            '$activeDays-Day Streak',
                            style: kairos.typeScale.caption.copyWith(
                              color: colours.accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.md),
                  SizedBox(
                    height: 64,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: List<Widget>.generate(7, (i) {
                        const days = <String>[
                          'M',
                          'T',
                          'W',
                          'T',
                          'F',
                          'S',
                          'S',
                        ];
                        final count = focus.weeklyCounts[i];
                        final barH = (10.0 + count * 12.0).clamp(10.0, 44.0);
                        return Column(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: <Widget>[
                            Container(
                              width: 14,
                              height: barH,
                              decoration: BoxDecoration(
                                color: count > 0
                                    ? colours.accent
                                    : colours.border,
                                borderRadius: BorderRadius.circular(7),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              days[i],
                              style: kairos.typeScale.caption.copyWith(
                                color: colours.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        );
                      }),
                    ),
                  ),
                ],
              ),
            ),
            const FocusLockSection(),
            const SizedBox(height: Space.xl),
          ],
        ),
      ),
    );
  }
}

class _FocusRingPainter extends CustomPainter {
  _FocusRingPainter({
    required this.progress,
    required this.trackColor,
    required this.arcColor,
  });

  final double progress;
  final Color trackColor;
  final Color arcColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 12;

    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9.0
        ..color = trackColor,
    );

    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress.clamp(0.0, 1.0),
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 9.0
        ..strokeCap = StrokeCap.round
        ..color = arcColor,
    );
  }

  @override
  bool shouldRepaint(covariant _FocusRingPainter old) =>
      old.progress != progress || old.arcColor != arcColor;
}
