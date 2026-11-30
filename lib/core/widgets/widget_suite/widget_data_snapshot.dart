import 'dart:convert';

import '../../../features/alarm/domain/alarm.dart';
import '../../../features/moments/domain/moment.dart';

/// Comprehensive snapshot containing all data required to render any Kairos widget.
class KairosWidgetDataSnapshot {
  const KairosWidgetDataSnapshot({
    required this.generatedAtUtc,
    required this.isDark,
    required this.accentColorHex,
    required this.use24HourFormat,
    required this.showSeconds,
    required this.firstDayMonday,
    required this.nextMoments,
    required this.pastMoments,
    required this.worldClockCities,
    this.nextAlarm,
    this.focusTodayCount = 0,
    this.focusStreakDays = 0,
    this.activeLook = 'Terracotta Paper',
  });

  final DateTime generatedAtUtc;
  final bool isDark;
  final String accentColorHex;
  final bool use24HourFormat;
  final bool showSeconds;
  final bool firstDayMonday;
  final List<Map<String, dynamic>> nextMoments;
  final List<Map<String, dynamic>> pastMoments;
  final List<Map<String, dynamic>> worldClockCities;
  final Map<String, dynamic>? nextAlarm;
  final int focusTodayCount;
  final int focusStreakDays;
  final String activeLook;

  /// Explicitly selected demo data. Never used unless the Studio "Demo data" toggle is on.
  factory KairosWidgetDataSnapshot.demo(DateTime nowUtc) {
    return KairosWidgetDataSnapshot(
      generatedAtUtc: nowUtc.toUtc(),
      isDark: true,
      accentColorHex: '#E8895A',
      use24HourFormat: true,
      showSeconds: false,
      firstDayMonday: true,
      nextMoments: <Map<String, dynamic>>[
        <String, dynamic>{
          'id': 'demo',
          'title': 'Demo moment',
          'subtitle': 'Demo data',
          'targetUtc': nowUtc
              .toUtc()
              .add(const Duration(days: 7))
              .toIso8601String(),
          'category': 'travel',
          'direction': 'next',
          'days': 7,
          'hours': 0,
          'isToday': false,
          'isPast': false,
          'pinned': true,
        },
      ],
      pastMoments: const <Map<String, dynamic>>[],
      worldClockCities: const <Map<String, dynamic>>[
        <String, dynamic>{'name': 'London', 'offset': 0, 'tz': 'Europe/London'},
        <String, dynamic>{
          'name': 'New York',
          'offset': -300,
          'tz': 'America/New_York',
        },
        <String, dynamic>{'name': 'Tokyo', 'offset': 540, 'tz': 'Asia/Tokyo'},
        <String, dynamic>{
          'name': 'Mumbai',
          'offset': 330,
          'tz': 'Asia/Kolkata',
        },
      ],
      nextAlarm: null,
      focusTodayCount: 0,
      focusStreakDays: 0,
      activeLook: 'Demo',
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'generatedAtUtc': generatedAtUtc.toIso8601String(),
    'isDark': isDark,
    'accentColorHex': accentColorHex,
    'use24HourFormat': use24HourFormat,
    'showSeconds': showSeconds,
    'firstDayMonday': firstDayMonday,
    'nextMoments': nextMoments,
    'pastMoments': pastMoments,
    'worldClockCities': worldClockCities,
    'nextAlarm': nextAlarm,
    'focusTodayCount': focusTodayCount,
    'focusStreakDays': focusStreakDays,
    'activeLook': activeLook,
  };

  static String encodeMoment(Moment m, DateTime nowUtc) {
    final target = m.effectiveTargetUtc(nowUtc);
    final diff = target.difference(nowUtc);
    final days = diff.inDays.abs();
    final hours = diff.inHours.abs() % 24;
    final isToday =
        target.year == nowUtc.year &&
        target.month == nowUtc.month &&
        target.day == nowUtc.day;

    return jsonEncode(<String, dynamic>{
      'id': m.id,
      'title': m.title,
      'subtitle': m.subtitle ?? '',
      'targetUtc': target.toIso8601String(),
      'category': m.category.name,
      'direction': m.direction.name,
      'days': days,
      'hours': hours,
      'isToday': isToday,
      'isPast': target.isBefore(nowUtc),
      'pinned': m.pinned,
    });
  }

  static String encodeAlarm(Alarm a) {
    return jsonEncode(<String, dynamic>{
      'id': a.id,
      'label': a.label,
      'hour': a.hour,
      'minute': a.minute,
      'repeatDays': a.repeatDays.toList(),
      'enabled': a.enabled,
    });
  }
}
