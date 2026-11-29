import 'package:flutter_test/flutter_test.dart';
import 'package:kairos/core/time/countdown.dart';
import 'package:kairos/features/moments/domain/moment.dart';
import 'package:kairos/features/moments/domain/moment_phase.dart';
import 'package:kairos/features/moments/domain/moment_reading.dart';

Moment _moment({
  DateTime? target,
  DateTime? end,
  MomentRecurrence recurrence = MomentRecurrence.once,
  int? countDone,
  int? countTotal,
}) {
  return Moment(
    id: 'm1',
    title: 'Goa',
    targetUtc: target ?? DateTime.utc(2026, 11, 20),
    endUtc: end,
    recurrence: recurrence,
    countDone: countDone,
    countTotal: countTotal,
    createdAtUtc: DateTime.utc(2026, 1, 1),
  );
}

void main() {
  group('phaseAt', () {
    test('is Next before the moment', () {
      final phase = phaseAt(
        _moment(target: DateTime.utc(2026, 11, 20, 6)),
        DateTime.utc(2026, 11, 16, 12),
      );

      expect(phase, isA<NextPhase>());
      final next = phase as NextPhase;
      expect(next.days, 4);
      expect(next.sleeps, 4);
    });

    test('is Now between start and end', () {
      final phase = phaseAt(
        _moment(
          target: DateTime.utc(2026, 11, 16),
          end: DateTime.utc(2026, 11, 20),
        ),
        DateTime.utc(2026, 11, 18, 12),
      );

      expect(phase, isA<NowPhase>());
      final now = phase as NowPhase;
      expect(now.dayNumber, 3);
      expect(now.totalDays, 5);
      expect(now.fraction, closeTo(0.625, 0.01));
    });

    test('is Then after the moment and counts up', () {
      final phase = phaseAt(
        _moment(target: DateTime.utc(2023, 5, 12)),
        DateTime.utc(2026, 11, 16),
      );

      expect(phase, isA<ThenPhase>());
      expect((phase as ThenPhase).days, 1284);
    });

    test('the exact zero instant is Then with zero days', () {
      final instant = DateTime.utc(2026, 11, 16, 12);
      final phase = phaseAt(_moment(target: instant), instant);

      expect(phase, isA<ThenPhase>());
      expect((phase as ThenPhase).days, 0);
    });

    test('an all-day moment with no end is Then the next day', () {
      final phase = phaseAt(
        _moment(target: DateTime.utc(2026, 11, 16)),
        DateTime.utc(2026, 11, 17, 0, 1),
      );

      expect(phase, isA<ThenPhase>());
    });

    test('a yearly moment counts to its next occurrence', () {
      final phase = phaseAt(
        _moment(
          target: DateTime.utc(2020, 3, 15),
          recurrence: MomentRecurrence.yearly,
        ),
        DateTime.utc(2026, 11, 26, 12),
      );

      expect(phase, isA<NextPhase>());
      expect(phase.instant, DateTime.utc(2027, 3, 15));
      expect((phase as NextPhase).days, 109);
    });

    test('a yearly leap-day moment clamps to 28 February', () {
      final phase = phaseAt(
        _moment(
          target: DateTime.utc(2024, 2, 29),
          recurrence: MomentRecurrence.yearly,
        ),
        DateTime.utc(2025, 1, 1),
      );

      expect(phase, isA<NextPhase>());
      expect(phase.instant, DateTime.utc(2025, 2, 28));
    });

    test('a monthly moment on the 31st clamps to the short month', () {
      final phase = phaseAt(
        _moment(
          target: DateTime.utc(2026, 1, 31),
          recurrence: MomentRecurrence.monthly,
        ),
        DateTime.utc(2026, 2, 1),
      );

      expect(phase, isA<NextPhase>());
      expect(phase.instant, DateTime.utc(2026, 2, 28));
    });

    test('a weekly moment advances seven days at a time', () {
      final phase = phaseAt(
        _moment(
          target: DateTime.utc(2026, 11, 20, 9),
          recurrence: MomentRecurrence.weekly,
        ),
        DateTime.utc(2026, 11, 26, 12),
      );

      expect(phase, isA<NextPhase>());
      expect(phase.instant, DateTime.utc(2026, 11, 27, 9));
    });

    test('the phase carries the occurrence, not the first date', () {
      final phase = phaseAt(
        _moment(target: DateTime.utc(2023, 5, 12)),
        DateTime.utc(2026, 11, 16),
      );

      expect(phase.instant, DateTime.utc(2023, 5, 12));
    });
  });

  group('readMoment', () {
    test('percent reads the end date and drives the ring', () {
      final moment = _moment(
        target: DateTime.utc(2026, 1, 1),
        end: DateTime.utc(2026, 1, 11),
      ).copyWith(countingMode: CountingMode.percent);

      final reading = readMoment(moment, DateTime.utc(2026, 1, 6));

      expect(reading.value, '50');
      expect(reading.unit, '%');
      expect(reading.progress, 0.5);
    });

    test('x of y reads the done and total fields', () {
      final moment = _moment(
        target: DateTime.utc(2027, 1, 1),
        countDone: 12,
        countTotal: 30,
      ).copyWith(countingMode: CountingMode.xOfY);

      final reading = readMoment(moment, DateTime.utc(2026, 11, 26));

      expect(reading.value, '12');
      expect(reading.unit, 'of 30');
      expect(reading.progress, closeTo(0.4, 0.001));
    });

    test('a recurring moment reads days to the next occurrence', () {
      final moment = _moment(
        target: DateTime.utc(2020, 3, 15),
        recurrence: MomentRecurrence.yearly,
      );

      final reading = readMoment(moment, DateTime.utc(2026, 11, 26, 12));

      expect(reading.value, '109');
      expect(reading.unit, 'days');
    });
  });

  test('a moment round-trips through JSON', () {
    final moment =
        _moment(
          target: DateTime.utc(2026, 12, 24, 18, 30),
          end: DateTime.utc(2026, 12, 31),
        ).copyWith(
          subtitle: 'Home for Christmas',
          category: MomentCategory.festival,
          direction: MomentDirection.both,
          recurrence: MomentRecurrence.yearly,
          reminderMinutesBefore: const <int>{0, 1440, 10080},
          countingMode: CountingMode.xOfY,
          countDone: 3,
          countTotal: 7,
          notes: 'Book the train',
          pinned: true,
        );

    final decoded = Moment.fromJson(moment.toJson());

    expect(decoded.id, moment.id);
    expect(decoded.title, moment.title);
    expect(decoded.subtitle, moment.subtitle);
    expect(decoded.targetUtc, moment.targetUtc);
    expect(decoded.endUtc, moment.endUtc);
    expect(decoded.category, MomentCategory.festival);
    expect(decoded.direction, MomentDirection.both);
    expect(decoded.recurrence, MomentRecurrence.yearly);
    expect(decoded.reminderMinutesBefore, <int>{0, 1440, 10080});
    expect(decoded.countingMode, CountingMode.xOfY);
    expect(decoded.countDone, 3);
    expect(decoded.countTotal, 7);
    expect(decoded.notes, moment.notes);
    expect(decoded.pinned, isTrue);
  });
}
