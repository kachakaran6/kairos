import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/time/clock_provider.dart';
import '../data/alarm_platform_service.dart';
import '../domain/alarm.dart';
import 'alarm_controller.dart';
import 'alarm_ring_page.dart';

/// Watches both the native exact-alarm bridge and the in-app clock so alarms
/// ring reliably whether the app was closed, in recents, or open on screen.
class AlarmWatcher extends ConsumerStatefulWidget {
  const AlarmWatcher({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<AlarmWatcher> createState() => _AlarmWatcherState();
}

class _AlarmWatcherState extends ConsumerState<AlarmWatcher> {
  Timer? _ticker;
  final Set<String> _fired = <String>{};
  bool _ringing = false;
  late final AlarmPlatformService _platform;

  @override
  void initState() {
    super.initState();
    _platform = ref.read(alarmPlatformServiceProvider);
    _platform.setOnRingCallback(_handleNativeRing);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final pending = await _platform.consumePendingRing();
      if (pending != null) {
        _handleNativeRing(pending);
      }
    });
    _ticker = Timer.periodic(const Duration(seconds: 10), (_) => _check());
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _platform.setOnRingCallback(null);
    super.dispose();
  }

  Future<void> _handleNativeRing(Map<String, dynamic> payload) async {
    if (_ringing || !mounted) return;
    final alarmId = payload['alarmId']?.toString() ?? '';
    final alarms = ref.read(alarmListProvider).value ?? const <Alarm>[];
    final matched = alarms.where((a) => a.id == alarmId).firstOrNull;

    final label = payload['label']?.toString() ?? matched?.label ?? 'Alarm';
    final timeLabel =
        payload['timeLabel']?.toString() ?? matched?.timeLabel ?? '00:00';
    final soundId =
        payload['soundId']?.toString() ?? matched?.soundId ?? 'default';
    final volumeRamp =
        (payload['volumeRampMinutes'] as num?)?.toInt() ??
        matched?.volumeRampMinutes ??
        0;
    final dismissalName =
        payload['dismissal']?.toString() ?? matched?.dismissal.name ?? 'tap';
    final dismissal = AlarmDismissal.values.firstWhere(
      (value) => value.name == dismissalName,
      orElse: () => AlarmDismissal.tap,
    );

    await _showRingScreen(
      alarmId: alarmId,
      label: label,
      timeLabel: timeLabel,
      soundId: soundId,
      volumeRampMinutes: volumeRamp,
      dismissal: dismissal,
      snoozeMinutes: matched?.snoozeMinutes ?? 5,
      canSnooze: matched == null || matched.snoozeCount < matched.maxSnoozes,
      vibrate: matched?.vibrate ?? true,
      mathDifficulty: matched?.mathDifficulty ?? 1,
      shakeSensitivity: matched?.shakeSensitivity ?? 2,
    );
  }

  Future<void> _check() async {
    if (_ringing || !mounted) return;
    final alarms = ref.read(alarmListProvider).value ?? const <Alarm>[];
    final nowUtc = ref.read(clockProvider).nowUtc();
    final nowLocal = nowUtc.toLocal();

    for (final alarm in alarms) {
      final snoozeLocal = alarm.snoozedUntilUtc?.toLocal();
      final isSnoozeDue =
          snoozeLocal != null &&
          snoozeLocal.year == nowLocal.year &&
          snoozeLocal.month == nowLocal.month &&
          snoozeLocal.day == nowLocal.day &&
          snoozeLocal.hour == nowLocal.hour &&
          snoozeLocal.minute == nowLocal.minute;

      final isScheduledDue =
          alarm.enabled &&
          alarm.hour == nowLocal.hour &&
          alarm.minute == nowLocal.minute &&
          (!alarm.repeats || alarm.repeatDays.contains(nowLocal.weekday));

      if (!isSnoozeDue && !isScheduledDue) {
        continue;
      }

      final key =
          '${alarm.id}-${nowLocal.year}-${nowLocal.month}-${nowLocal.day}-${nowLocal.hour}-${nowLocal.minute}';
      if (_fired.contains(key)) continue;
      _fired.add(key);

      final notifier = ref.read(alarmListProvider.notifier);
      if (alarm.skipNext && !isSnoozeDue) {
        await notifier.replace(alarm.copyWith(skipNext: false));
        continue;
      }

      await _showRingScreen(
        alarmId: alarm.id,
        label: alarm.label,
        timeLabel: alarm.timeLabel,
        soundId: alarm.soundId,
        volumeRampMinutes: alarm.volumeRampMinutes,
        dismissal: alarm.dismissal,
        snoozeMinutes: alarm.snoozeMinutes,
        canSnooze: alarm.snoozeCount < alarm.maxSnoozes,
        vibrate: alarm.vibrate,
        mathDifficulty: alarm.mathDifficulty,
        shakeSensitivity: alarm.shakeSensitivity,
      );
    }
  }

  Future<void> _showRingScreen({
    required String alarmId,
    required String label,
    required String timeLabel,
    required String soundId,
    required int volumeRampMinutes,
    required AlarmDismissal dismissal,
    required int snoozeMinutes,
    required bool canSnooze,
    required bool vibrate,
    required int mathDifficulty,
    required int shakeSensitivity,
  }) async {
    if (_ringing || !mounted) return;
    _ringing = true;
    final result = await Navigator.of(context).push<AlarmRingResult>(
      MaterialPageRoute<AlarmRingResult>(
        builder: (_) => AlarmRingPage(
          alarmId: alarmId,
          label: label,
          timeLabel: timeLabel,
          soundId: soundId,
          volumeRampMinutes: volumeRampMinutes,
          dismissal: dismissal,
          snoozeMinutes: snoozeMinutes,
          canSnooze: canSnooze,
          vibrate: vibrate,
          mathDifficulty: mathDifficulty,
          shakeSensitivity: shakeSensitivity,
        ),
      ),
    );
    final notifier = ref.read(alarmListProvider.notifier);
    if (result == AlarmRingResult.snooze && alarmId.isNotEmpty) {
      await notifier.snoozeAlarm(alarmId);
    } else if (alarmId.isNotEmpty) {
      await notifier.markRung(alarmId);
    }
    _ringing = false;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
