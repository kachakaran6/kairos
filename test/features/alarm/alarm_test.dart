import 'package:flutter_test/flutter_test.dart';
import 'package:kairos/features/alarm/domain/alarm.dart';

Alarm _alarm({
  int hour = 7,
  int minute = 30,
  Set<int> repeatDays = const <int>{},
  bool enabled = true,
  bool skipNext = false,
}) {
  return Alarm(
    id: 'a1',
    label: 'Wake up',
    hour: hour,
    minute: minute,
    repeatDays: repeatDays,
    enabled: enabled,
    skipNext: skipNext,
    createdAtUtc: DateTime.utc(2026, 11, 16),
  );
}

void main() {
  group('nextOccurrence', () {
    test('a one-off alarm later today rings today', () {
      final now = DateTime(2026, 11, 16, 6);
      expect(_alarm().nextOccurrence(now), DateTime(2026, 11, 16, 7, 30));
    });

    test('a one-off alarm earlier today rings tomorrow', () {
      final now = DateTime(2026, 11, 16, 8);
      expect(_alarm().nextOccurrence(now), DateTime(2026, 11, 17, 7, 30));
    });

    test('a weekday alarm skips the weekend', () {
      final monday = DateTime(2026, 11, 16, 8);
      final alarm = _alarm(repeatDays: <int>{DateTime.monday});
      expect(alarm.nextOccurrence(monday), DateTime(2026, 11, 23, 7, 30));
    });

    test('a weekend alarm from Monday rings on Saturday', () {
      final monday = DateTime(2026, 11, 16, 8);
      final alarm = _alarm(
        repeatDays: <int>{DateTime.saturday, DateTime.sunday},
      );
      expect(alarm.nextOccurrence(monday), DateTime(2026, 11, 21, 7, 30));
    });

    test('skipNext moves to the following occurrence', () {
      final monday = DateTime(2026, 11, 16, 8);
      final alarm = _alarm(repeatDays: <int>{DateTime.monday}, skipNext: true);
      expect(alarm.nextOccurrence(monday), DateTime(2026, 11, 30, 7, 30));
    });

    test('a disabled alarm has no next occurrence', () {
      expect(
        _alarm(enabled: false).nextOccurrence(DateTime(2026, 11, 16, 6)),
        isNull,
      );
    });

    test('an alarm due this minute still counts', () {
      final now = DateTime(2026, 11, 16, 7, 30);
      expect(_alarm().nextOccurrence(now), DateTime(2026, 11, 16, 7, 30));
    });

    test('across a date/DST-style day boundary preserves wall-clock hour', () {
      final beforeMidnight = DateTime(2026, 3, 28, 23, 50);
      final next = _alarm(hour: 7, minute: 30).nextOccurrence(beforeMidnight);
      expect(next, DateTime(2026, 3, 29, 7, 30));
      expect(next?.hour, 7);
      expect(next?.minute, 30);
    });

    test('snoozedUntilUtc overrides nextOccurrence without extra alarm', () {
      final now = DateTime(2026, 11, 16, 7, 35);
      final snoozed = _alarm().copyWith(
        enabled: false,
        snoozedUntilUtc: DateTime(2026, 11, 16, 7, 45).toUtc(),
      );
      expect(snoozed.nextOccurrence(now), DateTime(2026, 11, 16, 7, 45));
    });
  });

  group('suggestedBedtimes', () {
    test('calculates T - N*90m - 15m for 6, 5, and 4 cycles', () {
      final alarmAt = DateTime(2026, 11, 29, 7, 0);
      final suggestions = Alarm.suggestedBedtimes(alarmAt);
      expect(suggestions.length, 3);
      // 6 * 90 + 15 = 555m = 9h 15m before 07:00 => 21:45
      expect(suggestions[0].cycles, 6);
      expect(suggestions[0].bedtimeLabel, '21:45');
      // 5 * 90 + 15 = 465m = 7h 45m before 07:00 => 23:15
      expect(suggestions[1].cycles, 5);
      expect(suggestions[1].bedtimeLabel, '23:15');
      // 4 * 90 + 15 = 375m = 6h 15m before 07:00 => 00:45
      expect(suggestions[2].cycles, 4);
      expect(suggestions[2].bedtimeLabel, '00:45');
    });
  });

  group('repeatLabel', () {
    test('names common patterns', () {
      expect(_alarm().repeatLabel, 'Once');
      expect(
        _alarm(repeatDays: <int>{1, 2, 3, 4, 5, 6, 7}).repeatLabel,
        'Every day',
      );
      expect(_alarm(repeatDays: <int>{1, 2, 3, 4, 5}).repeatLabel, 'Weekdays');
      expect(_alarm(repeatDays: <int>{6, 7}).repeatLabel, 'Weekends');
      expect(_alarm(repeatDays: <int>{1, 3, 5}).repeatLabel, 'Mon, Wed, Fri');
    });
  });

  test('an alarm round-trips through JSON', () {
    final alarm =
        _alarm(
          repeatDays: <int>{DateTime.tuesday, DateTime.thursday},
          skipNext: true,
        ).copyWith(
          wakeWindowMinutes: 30,
          volumeRampMinutes: 5,
          dismissal: AlarmDismissal.shake,
          soundId: 'content://settings/system/alarm_alert',
          soundName: 'Morning Bell',
        );

    final decoded = Alarm.fromJson(alarm.toJson());

    expect(decoded.id, alarm.id);
    expect(decoded.label, alarm.label);
    expect(decoded.timeLabel, '07:30');
    expect(decoded.repeatDays, alarm.repeatDays);
    expect(decoded.wakeWindowMinutes, 30);
    expect(decoded.volumeRampMinutes, 5);
    expect(decoded.dismissal, AlarmDismissal.shake);
    expect(decoded.skipNext, isTrue);
    expect(decoded.soundId, 'content://settings/system/alarm_alert');
    expect(decoded.soundName, 'Morning Bell');
  });
}
