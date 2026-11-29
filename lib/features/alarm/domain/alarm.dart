/// How an alarm asks to be dismissed.
enum AlarmDismissal { tap, math, phrase, shake }

/// An available alarm ringtone/sound.
class AlarmSound {
  const AlarmSound({required this.id, required this.name});

  final String id;
  final String name;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AlarmSound &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          name == other.name;

  @override
  int get hashCode => Object.hash(id, name);
}

/// One suggested bedtime calculated backwards from an alarm time.
class SleepCycleSuggestion {
  const SleepCycleSuggestion({
    required this.cycles,
    required this.sleepHours,
    required this.bedtimeLocal,
  });

  final int cycles;
  final double sleepHours;
  final DateTime bedtimeLocal;

  String get bedtimeLabel =>
      '${bedtimeLocal.hour.toString().padLeft(2, '0')}:${bedtimeLocal.minute.toString().padLeft(2, '0')}';

  String get durationLabel =>
      sleepHours.toStringAsFixed(1).replaceAll('.0', '');
}

/// One alarm. Times are stored as local wall-clock values because an alarm is a
/// civil-time promise, not an instant; [nextOccurrence] resolves it against a
/// local clock and daylight saving is handled by [DateTime] at render time.
class Alarm {
  const Alarm({
    required this.id,
    required this.label,
    required this.hour,
    required this.minute,
    this.repeatDays = const <int>{},
    this.enabled = true,
    this.wakeWindowMinutes = 0,
    this.volumeRampMinutes = 0,
    this.dismissal = AlarmDismissal.tap,
    this.skipNext = false,
    this.soundId = 'default',
    this.soundName = 'Default Alarm',
    this.vibrate = true,
    this.snoozeMinutes = 5,
    this.maxSnoozes = 3,
    this.snoozeCount = 0,
    this.snoozedUntilUtc,
    this.mathDifficulty = 1,
    this.shakeSensitivity = 2,
    required this.createdAtUtc,
  });

  final String id;
  final String label;
  final int hour;
  final int minute;

  /// Weekdays from [DateTime.monday] to [DateTime.sunday]. Empty means once.
  final Set<int> repeatDays;
  final bool enabled;

  /// 0, 15 or 30 minutes. The alarm may ring anywhere inside the window.
  final int wakeWindowMinutes;

  /// 0 (immediate), 1, 5, or 10 minutes gradual ramp to full volume.
  final int volumeRampMinutes;
  final AlarmDismissal dismissal;

  /// Skips the next occurrence without deleting the alarm.
  final bool skipNext;
  final String soundId;
  final String soundName;
  final bool vibrate;
  final int snoozeMinutes;
  final int maxSnoozes;
  final int snoozeCount;
  final DateTime? snoozedUntilUtc;
  final int mathDifficulty;
  final int shakeSensitivity;
  final DateTime createdAtUtc;

  bool get repeats => repeatDays.isNotEmpty;

  bool isSnoozedAt(DateTime nowUtc) =>
      snoozedUntilUtc != null && snoozedUntilUtc!.isAfter(nowUtc);

  String get timeLabel =>
      '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';

  String get repeatLabel {
    if (repeatDays.isEmpty) return 'Once';
    if (repeatDays.length == 7) return 'Every day';
    const weekdays = <int>{
      DateTime.monday,
      DateTime.tuesday,
      DateTime.wednesday,
      DateTime.thursday,
      DateTime.friday,
    };
    if (repeatDays.length == 5 && repeatDays.containsAll(weekdays)) {
      return 'Weekdays';
    }
    if (repeatDays.length == 2 &&
        repeatDays.contains(DateTime.saturday) &&
        repeatDays.contains(DateTime.sunday)) {
      return 'Weekends';
    }
    const names = <int, String>{
      DateTime.monday: 'Mon',
      DateTime.tuesday: 'Tue',
      DateTime.wednesday: 'Wed',
      DateTime.thursday: 'Thu',
      DateTime.friday: 'Fri',
      DateTime.saturday: 'Sat',
      DateTime.sunday: 'Sun',
    };
    final sorted = repeatDays.toList()..sort();
    return sorted.map((day) => names[day] ?? '').join(', ');
  }

  /// Clear human-readable repeat summary, including the exact day for one-off
  /// alarms (e.g. `Once · Tomorrow Sun 29 Nov`).
  String repeatSummary(DateTime nowLocal) {
    if (repeatDays.isNotEmpty) return repeatLabel;
    final next = _firstOccurrence(nowLocal);
    if (next == null) return 'Once';
    final today = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    final targetDay = DateTime(next.year, next.month, next.day);
    final diffDays = targetDay.difference(today).inDays;
    const dayNames = <int, String>{
      DateTime.monday: 'Mon',
      DateTime.tuesday: 'Tue',
      DateTime.wednesday: 'Wed',
      DateTime.thursday: 'Thu',
      DateTime.friday: 'Fri',
      DateTime.saturday: 'Sat',
      DateTime.sunday: 'Sun',
    };
    const monthNames = <int, String>{
      1: 'Jan',
      2: 'Feb',
      3: 'Mar',
      4: 'Apr',
      5: 'May',
      6: 'Jun',
      7: 'Jul',
      8: 'Aug',
      9: 'Sep',
      10: 'Oct',
      11: 'Nov',
      12: 'Dec',
    };
    final dateStr =
        '${dayNames[next.weekday]} ${next.day} ${monthNames[next.month]}';
    if (diffDays == 0) return 'Once · Today $dateStr';
    if (diffDays == 1) return 'Once · Tomorrow $dateStr';
    return 'Once · $dateStr';
  }

  /// The next local instant this alarm rings, strictly at or after [fromLocal].
  /// Respects active snooze without creating a duplicate alarm entry.
  DateTime? nextOccurrence(DateTime fromLocal) {
    if (snoozedUntilUtc != null) {
      final snoozeLocal = snoozedUntilUtc!.toLocal();
      if (!snoozeLocal.isBefore(fromLocal)) {
        return snoozeLocal;
      }
    }
    if (!enabled) return null;
    var searchFrom = fromLocal;
    if (skipNext) {
      searchFrom =
          _firstOccurrence(fromLocal)?.add(const Duration(minutes: 1)) ??
          fromLocal.add(const Duration(minutes: 1));
    }
    return _firstOccurrence(searchFrom);
  }

  DateTime? _firstOccurrence(DateTime fromLocal) {
    for (var offset = 0; offset <= 7; offset++) {
      final day = fromLocal.add(Duration(days: offset));
      final candidate = DateTime(day.year, day.month, day.day, hour, minute);
      if (candidate.isBefore(fromLocal)) continue;
      if (repeatDays.isEmpty || repeatDays.contains(candidate.weekday)) {
        return candidate;
      }
    }
    return null;
  }

  /// Calculates optimal bedtimes backwards from an alarm time [alarmTimeLocal]:
  /// `bedtime = alarmTimeLocal - (N * 90 min) - fallAsleepMinutes`.
  static List<SleepCycleSuggestion> suggestedBedtimes(
    DateTime alarmTimeLocal, {
    List<int> cycles = const <int>[6, 5, 4],
    int fallAsleepMinutes = 15,
  }) {
    return cycles
        .map((n) {
          final totalMinutes = (n * 90) + fallAsleepMinutes;
          final bedtime = alarmTimeLocal.subtract(
            Duration(minutes: totalMinutes),
          );
          return SleepCycleSuggestion(
            cycles: n,
            sleepHours: n * 1.5,
            bedtimeLocal: bedtime,
          );
        })
        .toList(growable: false);
  }

  Alarm copyWith({
    String? label,
    int? hour,
    int? minute,
    Set<int>? repeatDays,
    bool? enabled,
    int? wakeWindowMinutes,
    int? volumeRampMinutes,
    AlarmDismissal? dismissal,
    bool? skipNext,
    String? soundId,
    String? soundName,
    bool? vibrate,
    int? snoozeMinutes,
    int? maxSnoozes,
    int? snoozeCount,
    DateTime? snoozedUntilUtc,
    bool clearSnooze = false,
    int? mathDifficulty,
    int? shakeSensitivity,
  }) {
    return Alarm(
      id: id,
      label: label ?? this.label,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      repeatDays: repeatDays ?? this.repeatDays,
      enabled: enabled ?? this.enabled,
      wakeWindowMinutes: wakeWindowMinutes ?? this.wakeWindowMinutes,
      volumeRampMinutes: volumeRampMinutes ?? this.volumeRampMinutes,
      dismissal: dismissal ?? this.dismissal,
      skipNext: skipNext ?? this.skipNext,
      soundId: soundId ?? this.soundId,
      soundName: soundName ?? this.soundName,
      vibrate: vibrate ?? this.vibrate,
      snoozeMinutes: snoozeMinutes ?? this.snoozeMinutes,
      maxSnoozes: maxSnoozes ?? this.maxSnoozes,
      snoozeCount: snoozeCount ?? this.snoozeCount,
      snoozedUntilUtc: clearSnooze
          ? null
          : (snoozedUntilUtc ?? this.snoozedUntilUtc),
      mathDifficulty: mathDifficulty ?? this.mathDifficulty,
      shakeSensitivity: shakeSensitivity ?? this.shakeSensitivity,
      createdAtUtc: createdAtUtc,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'label': label,
    'hour': hour,
    'minute': minute,
    'repeatDays': repeatDays.toList()..sort(),
    'enabled': enabled,
    'wakeWindowMinutes': wakeWindowMinutes,
    'volumeRampMinutes': volumeRampMinutes,
    'dismissal': dismissal.name,
    'skipNext': skipNext,
    'soundId': soundId,
    'soundName': soundName,
    'vibrate': vibrate,
    'snoozeMinutes': snoozeMinutes,
    'maxSnoozes': maxSnoozes,
    'snoozeCount': snoozeCount,
    'snoozedUntilUtc': snoozedUntilUtc?.toUtc().toIso8601String(),
    'mathDifficulty': mathDifficulty,
    'shakeSensitivity': shakeSensitivity,
    'createdAtUtc': createdAtUtc.toUtc().toIso8601String(),
  };

  factory Alarm.fromJson(Map<String, dynamic> json) {
    final snoozedRaw = json['snoozedUntilUtc'] as String?;
    return Alarm(
      id: json['id'] as String,
      label: json['label'] as String? ?? 'Alarm',
      hour: json['hour'] as int,
      minute: json['minute'] as int,
      repeatDays: (json['repeatDays'] as List<dynamic>? ?? const <dynamic>[])
          .whereType<int>()
          .toSet(),
      enabled: json['enabled'] as bool? ?? true,
      wakeWindowMinutes: json['wakeWindowMinutes'] as int? ?? 0,
      volumeRampMinutes: json['volumeRampMinutes'] as int? ?? 0,
      dismissal: AlarmDismissal.values.firstWhere(
        (value) => value.name == json['dismissal'],
        orElse: () => AlarmDismissal.tap,
      ),
      skipNext: json['skipNext'] as bool? ?? false,
      soundId: json['soundId'] as String? ?? 'default',
      soundName: json['soundName'] as String? ?? 'Default Alarm',
      vibrate: json['vibrate'] as bool? ?? true,
      snoozeMinutes: json['snoozeMinutes'] as int? ?? 5,
      maxSnoozes: json['maxSnoozes'] as int? ?? 3,
      snoozeCount: json['snoozeCount'] as int? ?? 0,
      snoozedUntilUtc: snoozedRaw == null
          ? null
          : DateTime.parse(snoozedRaw).toUtc(),
      mathDifficulty: json['mathDifficulty'] as int? ?? 1,
      shakeSensitivity: json['shakeSensitivity'] as int? ?? 2,
      createdAtUtc: DateTime.parse(json['createdAtUtc'] as String).toUtc(),
    );
  }
}
