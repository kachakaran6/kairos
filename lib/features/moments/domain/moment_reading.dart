import '../../../core/time/countdown.dart';
import 'moment.dart';
import 'moment_phase.dart';

/// A display-ready reading of a moment in one counting mode.
class MomentReading {
  const MomentReading({
    required this.value,
    required this.unit,
    required this.progress,
  });

  final String value;
  final String unit;

  /// Ring progress, clamped to 0..1.
  final double progress;
}

/// Resolves the occurrence and mode, then formats the hero number once so every
/// card and detail screen agrees. Percent and X-of-Y read their own fields;
/// every other mode counts to [MomentPhase.instant].
MomentReading readMoment(
  Moment moment,
  DateTime nowUtc, {
  CountingMode? overrideMode,
  MomentPhase? phase,
}) {
  final currentPhase = phase ?? phaseAt(moment, nowUtc);
  final mode = overrideMode ?? moment.countingMode;
  final target = currentPhase.instant;

  switch (mode) {
    case CountingMode.percent:
      final end = moment.endUtc;
      final percent = end == null
          ? 0
          : Countdown.percentageComplete(target, end, nowUtc);
      return MomentReading(
        value: '$percent',
        unit: '%',
        progress: (percent / 100).clamp(0.0, 1.0),
      );
    case CountingMode.xOfY:
      final total = moment.countTotal ?? 0;
      final done = moment.countDone ?? 0;
      return MomentReading(
        value: '$done',
        unit: 'of $total',
        progress: total <= 0 ? 0 : (done / total).clamp(0.0, 1.0).toDouble(),
      );
    default:
      final countdown = Countdown.format(nowUtc, target, mode: mode);
      final totalDuration = target
          .difference(moment.createdAtUtc)
          .inSeconds
          .abs();
      final elapsed = nowUtc.difference(moment.createdAtUtc).inSeconds.abs();
      final progress = totalDuration > 0
          ? (elapsed / totalDuration).clamp(0.05, 0.95).toDouble()
          : 0.5;
      return MomentReading(
        value: countdown.value,
        unit: countdown.unit,
        progress: progress,
      );
  }
}
