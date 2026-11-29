import '../../../core/time/countdown.dart';
import 'moment.dart';

/// The tense a moment is in right now. One record, three states.
sealed class MomentPhase {
  const MomentPhase(this.moment, this.instant);

  final Moment moment;

  /// The occurrence this phase describes. For a recurring moment this is the
  /// next (or current) occurrence, not the first date stored on the record.
  final DateTime instant;
}

/// Before the moment: a countdown.
final class NextPhase extends MomentPhase {
  const NextPhase(super.moment, super.instant, this.days, this.sleeps);

  final int days;
  final int sleeps;
}

/// While the moment lasts: a progress bar and days remaining.
final class NowPhase extends MomentPhase {
  const NowPhase(
    super.moment,
    super.instant, {
    required this.fraction,
    required this.dayNumber,
    required this.totalDays,
  });

  final double fraction;
  final int dayNumber;
  final int totalDays;

  int get percentage => (fraction * 100).floor();
}

/// After the moment: a count-up that never stops.
final class ThenPhase extends MomentPhase {
  const ThenPhase(super.moment, super.instant, this.days);

  final int days;
}

/// Computes the tense at a UTC instant. Pure and testable.
///
/// Recurring moments resolve to their next occurrence, so a birthday recorded
/// years ago still reads as a countdown. An end date only applies to a one-off
/// occurrence; a recurring record has no duration of its own.
MomentPhase phaseAt(Moment moment, DateTime nowUtc) {
  final start = moment.effectiveTargetUtc(nowUtc);
  final end = moment.recurrence == MomentRecurrence.once
      ? moment.endUtc?.toUtc()
      : null;

  if (nowUtc.isBefore(start)) {
    return NextPhase(
      moment,
      start,
      Countdown.calendarDaysBetween(nowUtc, start),
      Countdown.sleepsBetween(nowUtc, start),
    );
  }

  if (end != null && nowUtc.isBefore(end)) {
    final dayNumber = Countdown.calendarDaysBetween(start, nowUtc) + 1;
    final totalDays = Countdown.calendarDaysBetween(start, end) + 1;
    return NowPhase(
      moment,
      start,
      fraction: Countdown.fractionComplete(start, end, nowUtc),
      dayNumber: dayNumber,
      totalDays: totalDays,
    );
  }

  return ThenPhase(moment, start, Countdown.calendarDaysBetween(start, nowUtc));
}
