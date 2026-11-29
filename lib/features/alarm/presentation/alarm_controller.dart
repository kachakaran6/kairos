import 'dart:async';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/time/clock_provider.dart';
import '../../../core/widgets/widget_suite/widget_sync_service.dart';
import '../data/alarm_platform_service.dart';
import '../data/alarm_repository.dart';
import '../domain/alarm.dart';

final alarmRepositoryProvider = Provider<AlarmRepository>(
  (ref) => PreferencesAlarmRepository(),
);

final alarmPlatformServiceProvider = Provider<AlarmPlatformService>(
  (ref) => MethodChannelAlarmPlatformService(),
);

final alarmSoundsProvider = FutureProvider<List<AlarmSound>>(
  (ref) => ref.read(alarmPlatformServiceProvider).getAvailableSounds(),
);

final alarmReliabilityProvider = FutureProvider<AlarmReliabilityStatus>(
  (ref) => ref.read(alarmPlatformServiceProvider).getReliabilityStatus(),
);

final alarmListProvider = AsyncNotifierProvider<AlarmListNotifier, List<Alarm>>(
  AlarmListNotifier.new,
);

class AlarmListNotifier extends AsyncNotifier<List<Alarm>> {
  AlarmRepository get _repository => ref.read(alarmRepositoryProvider);
  AlarmPlatformService get _platform => ref.read(alarmPlatformServiceProvider);

  @override
  Future<List<Alarm>> build() async {
    final alarms = await _repository.load();
    final sorted = _sorted(alarms);
    unawaited(_syncNative(sorted));
    return sorted;
  }

  Future<void> add({
    required String label,
    required int hour,
    required int minute,
    Set<int> repeatDays = const <int>{},
    int wakeWindowMinutes = 0,
    int volumeRampMinutes = 0,
    AlarmDismissal dismissal = AlarmDismissal.tap,
    String soundId = 'default',
    String soundName = 'Default Alarm',
    bool vibrate = true,
    int snoozeMinutes = 5,
    int maxSnoozes = 3,
    int mathDifficulty = 1,
    int shakeSensitivity = 2,
  }) async {
    final now = ref.read(clockProvider).nowUtc();
    final alarm = Alarm(
      id: _newId(now),
      label: label.trim().isEmpty ? 'Alarm' : label.trim(),
      hour: hour,
      minute: minute,
      repeatDays: repeatDays,
      wakeWindowMinutes: wakeWindowMinutes,
      volumeRampMinutes: volumeRampMinutes,
      dismissal: dismissal,
      soundId: soundId,
      soundName: soundName,
      vibrate: vibrate,
      snoozeMinutes: snoozeMinutes,
      maxSnoozes: maxSnoozes,
      mathDifficulty: mathDifficulty,
      shakeSensitivity: shakeSensitivity,
      createdAtUtc: now,
    );
    await _commit(<Alarm>[...?state.value, alarm]);
  }

  Future<void> replace(Alarm alarm) async {
    final current = state.value;
    if (current == null) return;
    await _commit(
      current.map((item) => item.id == alarm.id ? alarm : item).toList(),
    );
  }

  Future<void> restore(Alarm alarm) async {
    final current = state.value ?? const <Alarm>[];
    if (current.any((item) => item.id == alarm.id)) return;
    await _commit(<Alarm>[...current, alarm]);
  }

  Future<void> remove(String id) async {
    final current = state.value;
    if (current == null) return;
    await _commit(current.where((alarm) => alarm.id != id).toList());
  }

  Future<void> toggle(String id) async {
    final current = state.value;
    if (current == null) return;
    await _commit(
      current
          .map(
            (alarm) => alarm.id == id
                ? alarm.copyWith(
                    enabled: !alarm.enabled,
                    clearSnooze: alarm.enabled,
                    snoozeCount: 0,
                  )
                : alarm,
          )
          .toList(),
    );
  }

  Future<void> skipNext(String id) async {
    final current = state.value;
    if (current == null) return;
    await _commit(
      current
          .map(
            (alarm) => alarm.id == id ? alarm.copyWith(skipNext: true) : alarm,
          )
          .toList(),
    );
  }

  /// Snoozes the original alarm without creating a duplicate list entry.
  Future<void> snoozeAlarm(String id) async {
    final current = state.value;
    if (current == null) return;
    final nowUtc = ref.read(clockProvider).nowUtc();
    await _commit(
      current.map((alarm) {
        if (alarm.id != id) return alarm;
        final nextCount = alarm.snoozeCount + 1;
        final snoozeUntil = nowUtc.add(Duration(minutes: alarm.snoozeMinutes));
        return alarm.copyWith(
          snoozeCount: nextCount,
          snoozedUntilUtc: snoozeUntil,
        );
      }).toList(),
    );
  }

  /// Marks an alarm as rung & dismissed: clears snooze, one-off disables,
  /// repeat stays armed.
  Future<void> markRung(String id) async {
    final current = state.value;
    if (current == null) return;
    await _commit(
      current
          .map(
            (alarm) => alarm.id == id
                ? alarm.copyWith(
                    enabled: alarm.repeats,
                    skipNext: false,
                    clearSnooze: true,
                    snoozeCount: 0,
                  )
                : alarm,
          )
          .toList(),
    );
  }

  Future<void> _commit(List<Alarm> alarms) async {
    final sorted = _sorted(alarms);
    state = AsyncData(sorted);
    await _repository.saveAll(sorted);
    await _syncNative(sorted);
    try {
      ref.read(widgetSyncServiceProvider).syncAllWidgets();
    } catch (_) {}
  }

  Future<void> _syncNative(List<Alarm> alarms) async {
    final nowLocal = ref.read(clockProvider).nowUtc().toLocal();
    await _platform.syncAlarms(alarms, nowLocal);
  }

  List<Alarm> _sorted(List<Alarm> alarms) {
    final copy = List<Alarm>.of(alarms)
      ..sort(
        (a, b) => (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute),
      );
    return List<Alarm>.unmodifiable(copy);
  }

  String _newId(DateTime now) {
    final random = Random().nextInt(1 << 32).toRadixString(16);
    return '${now.microsecondsSinceEpoch.toRadixString(16)}-$random';
  }
}

/// Formats the distance to the next ring for the alarm list.
String nextRingLabel(Alarm alarm, DateTime nowLocal) {
  if (alarm.isSnoozedAt(nowLocal.toUtc())) {
    final snoozeLocal = alarm.snoozedUntilUtc!.toLocal();
    final hh = snoozeLocal.hour.toString().padLeft(2, '0');
    final mm = snoozeLocal.minute.toString().padLeft(2, '0');
    return 'Snoozed until $hh:$mm';
  }
  final next = alarm.nextOccurrence(nowLocal);
  if (next == null) return 'Off';
  final delta = next.difference(nowLocal);
  if (delta.inMinutes < 60) {
    final minutes = max(delta.inMinutes, 1);
    return 'Rings in $minutes ${minutes == 1 ? 'minute' : 'minutes'}';
  }
  if (delta.inHours < 24) {
    return 'Rings in ${delta.inHours}h ${delta.inMinutes % 60}m';
  }
  return 'Rings in ${delta.inDays} ${delta.inDays == 1 ? 'day' : 'days'}';
}
