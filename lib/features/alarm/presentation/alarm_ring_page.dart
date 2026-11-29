import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/depth_tokens.dart';
import '../../../core/design/radius_tokens.dart';
import '../../../core/design/spacing_tokens.dart';
import '../../../core/theme/theme_extension.dart';
import '../../../core/widgets/depth/depth_button.dart';
import '../../../core/widgets/depth/inset_well.dart';
import '../../../core/widgets/depth/raised_card.dart';
import '../../../core/widgets/kairos_3d_icon.dart';
import '../data/alarm_platform_service.dart';
import '../domain/alarm.dart';
import 'alarm_controller.dart';

enum AlarmRingResult { dismiss, snooze }

/// Full-screen immersive alarm ring over the lock screen with breathing glow,
/// slide-to-dismiss 3D knob, snooze DepthButton, custom 3D Math keypad, and
/// live hardware shake-strength meter.
class AlarmRingPage extends ConsumerStatefulWidget {
  const AlarmRingPage({
    super.key,
    this.alarmId,
    required this.label,
    required this.timeLabel,
    this.volumeRampMinutes = 0,
    this.dismissal = AlarmDismissal.tap,
    this.soundId = 'default',
    this.snoozeMinutes = 5,
    this.canSnooze = true,
    this.vibrate = true,
    this.mathDifficulty = 1,
    this.shakeSensitivity = 2,
  });

  final String? alarmId;
  final String label;
  final String timeLabel;
  final int volumeRampMinutes;
  final AlarmDismissal dismissal;
  final String soundId;
  final int snoozeMinutes;
  final bool canSnooze;
  final bool vibrate;
  final int mathDifficulty;
  final int shakeSensitivity;

  @override
  ConsumerState<AlarmRingPage> createState() => _AlarmRingPageState();
}

class _AlarmRingPageState extends ConsumerState<AlarmRingPage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulseController;
  late final AlarmPlatformService _platform;
  bool _stopped = false;
  bool _inChallenge = false;

  @override
  void initState() {
    super.initState();
    _platform = ref.read(alarmPlatformServiceProvider);
    HapticFeedback.heavyImpact();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
    _platform.startRinging(
      alarmId: widget.alarmId ?? 'preview',
      label: widget.label,
      timeLabel: widget.timeLabel,
      soundId: widget.soundId,
      volumeRampMinutes: widget.volumeRampMinutes,
      vibrate: widget.vibrate,
    );
  }

  @override
  void dispose() {
    if (!_stopped) {
      _stopped = true;
      _platform.stopRinging();
    }
    _pulseController.dispose();
    super.dispose();
  }

  void _onSlideDismissed() {
    if (widget.dismissal == AlarmDismissal.tap ||
        widget.dismissal == AlarmDismissal.phrase) {
      _finish(AlarmRingResult.dismiss);
      return;
    }
    setState(() => _inChallenge = true);
  }

  void _finish(AlarmRingResult result) {
    if (!_stopped) {
      _stopped = true;
      _platform.stopRinging();
    }
    if (mounted) Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return PopScope(
      canPop: false,
      child: Scaffold(
        backgroundColor: colours.background,
        body: Stack(
          alignment: Alignment.center,
          children: <Widget>[
            if (!reduceMotion)
              AnimatedBuilder(
                animation: _pulseController,
                builder: (context, _) {
                  final scale = 1.0 + (_pulseController.value * 0.18);
                  final opacity = 0.12 + (_pulseController.value * 0.12);
                  return Container(
                    width: 300 * scale,
                    height: 300 * scale,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: colours.accent.withValues(alpha: opacity),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: colours.accent.withValues(
                            alpha: opacity * 0.65,
                          ),
                          blurRadius: 72 * scale,
                          spreadRadius: 20 * scale,
                        ),
                      ],
                    ),
                  );
                },
              ),
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Space.xl,
                  vertical: Space.lg,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: <Widget>[
                              const Kairos3DIcon(
                                name: KairosIconName.alarm,
                                size: 22,
                              ),
                              const SizedBox(width: Space.xs),
                              Text(
                                'ALARM RINGING',
                                style: kairos.typeScale.label.copyWith(
                                  color: colours.accent,
                                  letterSpacing: 1.5,
                                ),
                              ),
                            ],
                          ),
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              vertical: Space.md,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: <Widget>[
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  child: Text(
                                    widget.timeLabel,
                                    style: kairos.typeScale.display.copyWith(
                                      fontSize: _inChallenge ? 52 : 76,
                                      fontWeight: FontWeight.w300,
                                      color: colours.textPrimary,
                                      fontFeatures: const <FontFeature>[
                                        FontFeature.tabularFigures(),
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: Space.xs),
                                Text(
                                  widget.label,
                                  textAlign: TextAlign.center,
                                  style: kairos.typeScale.serifTitle.copyWith(
                                    color: colours.textPrimary,
                                    fontSize: _inChallenge ? 20 : 26,
                                  ),
                                ),
                                if (widget.volumeRampMinutes > 0) ...<Widget>[
                                  const SizedBox(height: Space.sm),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: colours.accent.withValues(
                                        alpha: 0.14,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        RadiusTokens.pill,
                                      ),
                                    ),
                                    child: Text(
                                      'Volume ramping over ${widget.volumeRampMinutes}m',
                                      style: kairos.typeScale.caption.copyWith(
                                        color: colours.accent,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (_inChallenge &&
                              widget.dismissal == AlarmDismissal.math)
                            _MathChallengePanel(
                              difficulty: widget.mathDifficulty,
                              onSolved: () => _finish(AlarmRingResult.dismiss),
                            )
                          else if (_inChallenge &&
                              widget.dismissal == AlarmDismissal.shake)
                            _ShakeChallengePanel(
                              sensitivity: widget.shakeSensitivity,
                              shakeStream: _platform.shakeMagnitudeStream(),
                              onCompleted: () =>
                                  _finish(AlarmRingResult.dismiss),
                            )
                          else
                            Column(
                              children: <Widget>[
                                _SlideToDismiss(
                                  label: widget.dismissal == AlarmDismissal.tap
                                      ? 'Slide to dismiss'
                                      : 'Slide for challenge',
                                  onDismissed: _onSlideDismissed,
                                ),
                                if (widget.canSnooze) ...<Widget>[
                                  const SizedBox(height: Space.md),
                                  DepthButton(
                                    onPressed: () =>
                                        _finish(AlarmRingResult.snooze),
                                    label:
                                        'Snooze ${widget.snoozeMinutes} minutes',
                                    icon: const Kairos3DIcon(
                                      name: KairosIconName.moon,
                                      size: 20,
                                    ),
                                    variant: DepthButtonVariant.secondary,
                                  ),
                                ],
                                const SizedBox(height: Space.md),
                              ],
                            ),
                        ],
                      ),
                    ),
                  ),
          ],
        ),
      ),
    );
  }
}

class _SlideToDismiss extends StatefulWidget {
  const _SlideToDismiss({required this.label, required this.onDismissed});

  final String label;
  final VoidCallback onDismissed;

  @override
  State<_SlideToDismiss> createState() => _SlideToDismissState();
}

class _SlideToDismissState extends State<_SlideToDismiss> {
  double _dragX = 0;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final isDark = colours.isDark;
    const knobSize = 56.0;

    return LayoutBuilder(
      builder: (context, constraints) {
        final maxTravel = max(1.0, constraints.maxWidth - knobSize - 12);
        final progress = (_dragX / maxTravel).clamp(0.0, 1.0);

        return InsetWell(
          height: 68,
          padding: const EdgeInsets.all(6),
          borderRadius: BorderRadius.circular(RadiusTokens.pill),
          child: Stack(
            alignment: Alignment.centerLeft,
            children: <Widget>[
              Center(
                child: Opacity(
                  opacity: (1.0 - progress * 1.4).clamp(0.0, 1.0),
                  child: Text(
                    widget.label,
                    style: kairos.typeScale.section.copyWith(
                      color: colours.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              Positioned(
                left: _dragX,
                child: GestureDetector(
                  onHorizontalDragUpdate: (details) {
                    setState(() {
                      _dragX = (_dragX + details.delta.dx).clamp(
                        0.0,
                        maxTravel,
                      );
                    });
                  },
                  onHorizontalDragEnd: (_) {
                    if (_dragX >= maxTravel * 0.78) {
                      HapticFeedback.heavyImpact();
                      widget.onDismissed();
                    } else {
                      HapticFeedback.selectionClick();
                      setState(() => _dragX = 0);
                    }
                  },
                  child: Container(
                    width: knobSize,
                    height: knobSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: isDark
                            ? const <Color>[
                                DepthTokens.primaryTopDark,
                                DepthTokens.primaryBottomDark,
                              ]
                            : const <Color>[
                                DepthTokens.primaryTopLight,
                                DepthTokens.primaryBottomLight,
                              ],
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: isDark
                              ? DepthTokens.primaryDropShadowDark
                              : DepthTokens.primaryDropShadowLight,
                          blurRadius: 12,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: const Center(
                      child: Kairos3DIcon(
                        name: KairosIconName.check,
                        size: 24,
                        tint: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _MathChallengePanel extends StatefulWidget {
  const _MathChallengePanel({required this.difficulty, required this.onSolved});

  final int difficulty;
  final VoidCallback onSolved;

  @override
  State<_MathChallengePanel> createState() => _MathChallengePanelState();
}

class _MathChallengePanelState extends State<_MathChallengePanel> {
  final Random _rng = Random();
  static const int _targetCount = 2;
  int _solved = 0;
  late String _prompt;
  late int _answer;
  String _input = '';
  bool? _lastCorrect;

  @override
  void initState() {
    super.initState();
    _generateProblem();
  }

  void _generateProblem() {
    final diff = widget.difficulty;
    if (diff <= 1) {
      final a = 12 + _rng.nextInt(25);
      final b = 4 + _rng.nextInt(19);
      _prompt = '$a + $b = ?';
      _answer = a + b;
    } else if (diff == 2) {
      final a = 24 + _rng.nextInt(45);
      final b = 11 + _rng.nextInt(22);
      _prompt = '$a + $b = ?';
      _answer = a + b;
    } else {
      final a = 6 + _rng.nextInt(9);
      final b = 4 + _rng.nextInt(8);
      final c = 5 + _rng.nextInt(12);
      _prompt = '$a × $b + $c = ?';
      _answer = a * b + c;
    }
    _input = '';
  }

  void _tapDigit(String d) {
    HapticFeedback.selectionClick();
    if (_input.length >= 4) return;
    setState(() {
      _lastCorrect = null;
      _input += d;
    });
  }

  void _backspace() {
    HapticFeedback.selectionClick();
    if (_input.isEmpty) return;
    setState(() => _input = _input.substring(0, _input.length - 1));
  }

  void _submit() {
    if (_input.isEmpty) return;
    if (int.tryParse(_input) == _answer) {
      HapticFeedback.mediumImpact();
      if (_solved + 1 >= _targetCount) {
        widget.onSolved();
      } else {
        setState(() {
          _solved += 1;
          _lastCorrect = true;
          _generateProblem();
        });
      }
    } else {
      HapticFeedback.heavyImpact();
      setState(() {
        _lastCorrect = false;
        _generateProblem();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    return RaisedCard(
      padding: const EdgeInsets.all(Space.lg),
      child: Column(
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                'SOLVE TO DISMISS',
                style: kairos.typeScale.caption.copyWith(
                  color: colours.accent,
                  fontWeight: FontWeight.w700,
                ),
              ),
              Text(
                '${_solved + 1} / $_targetCount',
                style: kairos.typeScale.caption.copyWith(
                  color: colours.textSecondary,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: Space.sm),
          Text(
            _prompt,
            style: kairos.typeScale.title.copyWith(
              fontSize: 32,
              fontWeight: FontWeight.w700,
              color: colours.textPrimary,
            ),
          ),
          const SizedBox(height: Space.sm),
          InsetWell(
            height: 52,
            child: Center(
              child: Text(
                _input.isEmpty ? '—' : _input,
                style: kairos.typeScale.title.copyWith(
                  color: _lastCorrect == false
                      ? colours.danger
                      : colours.textPrimary,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            ),
          ),
          if (_lastCorrect == false) ...<Widget>[
            const SizedBox(height: Space.xs),
            Text(
              'Wrong answer — try the new problem',
              style: kairos.typeScale.caption.copyWith(color: colours.danger),
            ),
          ],
          const SizedBox(height: Space.md),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: Space.xs,
            crossAxisSpacing: Space.xs,
            childAspectRatio: 2.0,
            children: <Widget>[
              for (var n = 1; n <= 9; n++)
                DepthButton(
                  onPressed: () => _tapDigit('$n'),
                  label: '$n',
                  height: 44,
                  variant: DepthButtonVariant.secondary,
                ),
              DepthButton(
                onPressed: _backspace,
                label: '⌫',
                height: 44,
                variant: DepthButtonVariant.secondary,
              ),
              DepthButton(
                onPressed: () => _tapDigit('0'),
                label: '0',
                height: 44,
                variant: DepthButtonVariant.secondary,
              ),
              DepthButton(
                onPressed: _submit,
                label: 'OK',
                height: 44,
                variant: DepthButtonVariant.primary,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _ShakeChallengePanel extends StatefulWidget {
  const _ShakeChallengePanel({
    required this.sensitivity,
    required this.shakeStream,
    required this.onCompleted,
  });

  final int sensitivity;
  final Stream<double> shakeStream;
  final VoidCallback onCompleted;

  @override
  State<_ShakeChallengePanel> createState() => _ShakeChallengePanelState();
}

class _ShakeChallengePanelState extends State<_ShakeChallengePanel> {
  StreamSubscription<double>? _sub;
  double _progress = 0.0;
  bool _completed = false;

  double get _threshold => switch (widget.sensitivity) {
    1 => 0.45,
    3 => 1.05,
    _ => 0.72,
  };

  @override
  void initState() {
    super.initState();
    _sub = widget.shakeStream.listen((mag) {
      if (_completed || !mounted) return;
      if (mag >= _threshold) {
        HapticFeedback.selectionClick();
        setState(() => _progress = (_progress + 0.14).clamp(0.0, 1.0));
        if (_progress >= 1.0) {
          _completed = true;
          widget.onCompleted();
        }
      }
    });
  }

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }

  void _tapFallback() {
    if (_completed) return;
    HapticFeedback.mediumImpact();
    setState(() => _progress = (_progress + 0.2).clamp(0.0, 1.0));
    if (_progress >= 1.0) {
      _completed = true;
      widget.onCompleted();
    }
  }

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    return RaisedCard(
      padding: const EdgeInsets.all(Space.lg),
      child: Column(
        children: <Widget>[
          Text(
            'SHAKE PHONE TO DISMISS',
            style: kairos.typeScale.caption.copyWith(
              color: colours.accent,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: Space.sm),
          Text(
            '${(_progress * 100).round()}%',
            style: kairos.typeScale.title.copyWith(
              fontSize: 32,
              fontWeight: FontWeight.w700,
              color: colours.textPrimary,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(height: Space.md),
          InsetWell(
            height: 24,
            padding: const EdgeInsets.all(4),
            borderRadius: BorderRadius.circular(RadiusTokens.pill),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: _progress.clamp(0.02, 1.0),
                child: Container(
                  decoration: BoxDecoration(
                    color: colours.accent,
                    borderRadius: BorderRadius.circular(RadiusTokens.pill),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: Space.md),
          DepthButton(
            onPressed: _tapFallback,
            label: 'Tap if unable to shake',
            variant: DepthButtonVariant.secondary,
            height: 46,
          ),
        ],
      ),
    );
  }
}
