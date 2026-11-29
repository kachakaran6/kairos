import 'dart:math' as math;

import '../../../core/time/countdown.dart';

/// Which way a moment counts.
enum MomentDirection { down, up, both }

/// How a moment repeats. One record keeps its first date; the engine advances
/// the occurrence instead of asking the user to create next year's entry.
enum MomentRecurrence { once, yearly, monthly, weekly }

extension MomentRecurrenceLabel on MomentRecurrence {
  String get label => switch (this) {
    MomentRecurrence.once => 'Once',
    MomentRecurrence.yearly => 'Yearly',
    MomentRecurrence.monthly => 'Monthly',
    MomentRecurrence.weekly => 'Weekly',
  };
}

/// Moment categories from the specification, section 6.
enum MomentCategory {
  birthday,
  exam,
  travel,
  work,
  health,
  festival,
  memorial,
  custom,
}

/// One record that moves through Next, Now and Then on its own.
class Moment {
  const Moment({
    required this.id,
    required this.title,
    required this.targetUtc,
    this.subtitle,
    this.endUtc,
    this.isAllDay = true,
    this.direction = MomentDirection.down,
    this.category = MomentCategory.custom,
    this.countingMode = CountingMode.days,
    this.recurrence = MomentRecurrence.once,
    this.reminderMinutesBefore = const <int>{0, 1440},
    this.countTotal,
    this.countDone,
    this.notes,
    required this.createdAtUtc,
    this.pinned = false,
  });

  final String id;
  final String title;
  final String? subtitle;

  /// The instant the moment happens. For an ongoing event this is its start and
  /// for a recurring moment it is the first occurrence.
  final DateTime targetUtc;

  /// Optional end for ongoing moments such as a trip.
  final DateTime? endUtc;

  final bool isAllDay;
  final MomentDirection direction;
  final MomentCategory category;
  final CountingMode countingMode;
  final MomentRecurrence recurrence;

  /// Minute offsets before the occurrence, for the reminder ladder. `0` is the
  /// zero instant, `1440` is one day before, and so on.
  final Set<int> reminderMinutesBefore;

  /// The two numbers behind the X-of-Y counting mode.
  final int? countTotal;
  final int? countDone;

  final String? notes;
  final DateTime createdAtUtc;
  final bool pinned;

  bool get isOngoing => endUtc != null && endUtc!.isAfter(targetUtc);
  bool get recurs => recurrence != MomentRecurrence.once;

  /// The next occurrence of a recurring moment, or the original instant for a
  /// one-off. All inputs and outputs are UTC. Month and leap-day arithmetic is
  /// clamped so 31 January gives 28 February, and 29 February gives 28
  /// February in a non-leap year.
  DateTime effectiveTargetUtc(DateTime nowUtc) {
    final target = targetUtc.toUtc();
    if (!recurs || nowUtc.isBefore(target)) return target;

    switch (recurrence) {
      case MomentRecurrence.once:
        return target;
      case MomentRecurrence.weekly:
        final weeks = nowUtc.difference(target).inDays ~/ 7;
        var candidate = target.add(Duration(days: 7 * (weeks + 1)));
        while (!candidate.isAfter(nowUtc)) {
          candidate = candidate.add(const Duration(days: 7));
        }
        return candidate;
      case MomentRecurrence.monthly:
        var months =
            (nowUtc.year - target.year) * 12 + nowUtc.month - target.month;
        var candidate = _addMonthsClamped(target, months);
        while (!candidate.isAfter(nowUtc)) {
          candidate = _addMonthsClamped(target, ++months);
        }
        return candidate;
      case MomentRecurrence.yearly:
        var years = nowUtc.year - target.year;
        var candidate = _addMonthsClamped(target, years * 12);
        while (!candidate.isAfter(nowUtc)) {
          candidate = _addMonthsClamped(target, ++years * 12);
        }
        return candidate;
    }
  }

  static DateTime _addMonthsClamped(DateTime base, int months) {
    final total = base.month - 1 + months;
    final year = base.year + total ~/ 12;
    final month = total % 12 + 1;
    final lastDay = DateTime.utc(year, month + 1, 0).day;
    return DateTime.utc(
      year,
      month,
      math.min(base.day, lastDay),
      base.hour,
      base.minute,
      base.second,
      base.millisecond,
      base.microsecond,
    );
  }

  Moment copyWith({
    String? title,
    String? subtitle,
    DateTime? targetUtc,
    DateTime? endUtc,
    bool clearEndUtc = false,
    bool? isAllDay,
    MomentDirection? direction,
    MomentCategory? category,
    CountingMode? countingMode,
    MomentRecurrence? recurrence,
    Set<int>? reminderMinutesBefore,
    int? countTotal,
    int? countDone,
    bool clearCounts = false,
    String? notes,
    bool? pinned,
  }) {
    return Moment(
      id: id,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      targetUtc: targetUtc ?? this.targetUtc,
      endUtc: clearEndUtc ? null : (endUtc ?? this.endUtc),
      isAllDay: isAllDay ?? this.isAllDay,
      direction: direction ?? this.direction,
      category: category ?? this.category,
      countingMode: countingMode ?? this.countingMode,
      recurrence: recurrence ?? this.recurrence,
      reminderMinutesBefore:
          reminderMinutesBefore ?? this.reminderMinutesBefore,
      countTotal: clearCounts ? null : (countTotal ?? this.countTotal),
      countDone: clearCounts ? null : (countDone ?? this.countDone),
      notes: notes ?? this.notes,
      createdAtUtc: createdAtUtc,
      pinned: pinned ?? this.pinned,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'title': title,
    'subtitle': subtitle,
    'targetUtc': targetUtc.toUtc().toIso8601String(),
    'endUtc': endUtc?.toUtc().toIso8601String(),
    'isAllDay': isAllDay,
    'direction': direction.name,
    'category': category.name,
    'countingMode': countingMode.name,
    'recurrence': recurrence.name,
    'reminderMinutesBefore': reminderMinutesBefore.toList()..sort(),
    'countTotal': countTotal,
    'countDone': countDone,
    'notes': notes,
    'createdAtUtc': createdAtUtc.toUtc().toIso8601String(),
    'pinned': pinned,
  };

  factory Moment.fromJson(Map<String, dynamic> json) {
    return Moment(
      id: json['id'] as String,
      title: json['title'] as String,
      subtitle: json['subtitle'] as String?,
      targetUtc: DateTime.parse(json['targetUtc'] as String).toUtc(),
      endUtc: json['endUtc'] == null
          ? null
          : DateTime.parse(json['endUtc'] as String).toUtc(),
      isAllDay: json['isAllDay'] as bool? ?? true,
      direction: MomentDirection.values.firstWhere(
        (value) => value.name == json['direction'],
        orElse: () => MomentDirection.down,
      ),
      category: MomentCategory.values.firstWhere(
        (value) => value.name == json['category'],
        orElse: () => MomentCategory.custom,
      ),
      countingMode: CountingMode.values.firstWhere(
        (value) => value.name == json['countingMode'],
        orElse: () => CountingMode.days,
      ),
      recurrence: MomentRecurrence.values.firstWhere(
        (value) => value.name == json['recurrence'],
        orElse: () => MomentRecurrence.once,
      ),
      reminderMinutesBefore:
          (json['reminderMinutesBefore'] as List<dynamic>?)
              ?.whereType<int>()
              .toSet() ??
          const <int>{0, 1440},
      countTotal: json['countTotal'] as int?,
      countDone: json['countDone'] as int?,
      notes: json['notes'] as String?,
      createdAtUtc: DateTime.parse(json['createdAtUtc'] as String).toUtc(),
      pinned: json['pinned'] as bool? ?? false,
    );
  }
}
