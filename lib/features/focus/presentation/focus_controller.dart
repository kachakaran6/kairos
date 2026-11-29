import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/time/clock_provider.dart';

class FocusState {
  const FocusState({
    this.workMinutes = 25,
    this.restMinutes = 5,
    this.remainingSeconds = 25 * 60,
    this.endTimeUtc,
    this.running = false,
    this.resting = false,
    this.completedSessions = 0,
    this.weeklyCounts = const <int>[0, 0, 0, 0, 0, 0, 0],
    this.soundName = 'Gentle Rain',
  });

  final int workMinutes;
  final int restMinutes;
  final int remainingSeconds;
  final DateTime? endTimeUtc;
  final bool running;
  final bool resting;
  final int completedSessions;
  final List<int> weeklyCounts;
  final String soundName;

  int get totalSeconds => (resting ? restMinutes : workMinutes) * 60;

  int currentRemaining(DateTime nowUtc) {
    if (!running || endTimeUtc == null) return remainingSeconds;
    final diff = endTimeUtc!.difference(nowUtc).inSeconds;
    return diff < 0 ? 0 : diff;
  }

  FocusState copyWith({
    int? workMinutes,
    int? restMinutes,
    int? remainingSeconds,
    DateTime? endTimeUtc,
    bool clearEndTime = false,
    bool? running,
    bool? resting,
    int? completedSessions,
    List<int>? weeklyCounts,
    String? soundName,
  }) {
    return FocusState(
      workMinutes: workMinutes ?? this.workMinutes,
      restMinutes: restMinutes ?? this.restMinutes,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      endTimeUtc: clearEndTime ? null : (endTimeUtc ?? this.endTimeUtc),
      running: running ?? this.running,
      resting: resting ?? this.resting,
      completedSessions: completedSessions ?? this.completedSessions,
      weeklyCounts: weeklyCounts ?? this.weeklyCounts,
      soundName: soundName ?? this.soundName,
    );
  }
}

final focusProvider = NotifierProvider<FocusNotifier, FocusState>(
  FocusNotifier.new,
);

class FocusNotifier extends Notifier<FocusState> {
  static const String _storageKey = 'kairos.focus.v1';

  @override
  FocusState build() {
    unawaited(_load());
    return const FocusState();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final endRaw = map['endTimeUtc'] as String?;
      final counts =
          (map['weeklyCounts'] as List<dynamic>? ?? const <dynamic>[])
              .whereType<int>()
              .toList();
      state = FocusState(
        workMinutes: map['workMinutes'] as int? ?? 25,
        restMinutes: map['restMinutes'] as int? ?? 5,
        remainingSeconds: map['remainingSeconds'] as int? ?? 25 * 60,
        endTimeUtc: endRaw == null ? null : DateTime.parse(endRaw).toUtc(),
        running: map['running'] as bool? ?? false,
        resting: map['resting'] as bool? ?? false,
        completedSessions: map['completedSessions'] as int? ?? 0,
        weeklyCounts: counts.length == 7
            ? counts
            : const <int>[0, 0, 0, 0, 0, 0, 0],
        soundName: map['soundName'] as String? ?? 'Gentle Rain',
      );
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(<String, dynamic>{
          'workMinutes': state.workMinutes,
          'restMinutes': state.restMinutes,
          'remainingSeconds': state.remainingSeconds,
          'endTimeUtc': state.endTimeUtc?.toUtc().toIso8601String(),
          'running': state.running,
          'resting': state.resting,
          'completedSessions': state.completedSessions,
          'weeklyCounts': state.weeklyCounts,
          'soundName': state.soundName,
        }),
      );
    } catch (_) {}
  }

  void selectDuration(int minutes) {
    if (state.running) return;
    state = state.copyWith(
      workMinutes: minutes,
      remainingSeconds: state.resting ? state.remainingSeconds : minutes * 60,
    );
    unawaited(_save());
  }

  void setSoundName(String name) {
    state = state.copyWith(soundName: name);
    unawaited(_save());
  }

  void toggle() {
    final nowUtc = ref.read(clockProvider).nowUtc();
    if (state.running) {
      final rem = state.currentRemaining(nowUtc);
      state = state.copyWith(
        remainingSeconds: rem,
        running: false,
        clearEndTime: true,
      );
    } else {
      final rem = state.remainingSeconds <= 0
          ? state.totalSeconds
          : state.remainingSeconds;
      state = state.copyWith(
        remainingSeconds: rem,
        endTimeUtc: nowUtc.add(Duration(seconds: rem)),
        running: true,
      );
    }
    unawaited(_save());
  }

  void completePhase() {
    final nowLocal = ref.read(clockProvider).nowUtc().toLocal();
    if (state.resting) {
      state = state.copyWith(
        resting: false,
        running: false,
        clearEndTime: true,
        remainingSeconds: state.workMinutes * 60,
      );
    } else {
      final counts = List<int>.of(state.weeklyCounts);
      final idx = (nowLocal.weekday - 1).clamp(0, 6);
      counts[idx] = counts[idx] + 1;
      state = state.copyWith(
        resting: true,
        running: false,
        clearEndTime: true,
        completedSessions: state.completedSessions + 1,
        weeklyCounts: counts,
        remainingSeconds: state.restMinutes * 60,
      );
    }
    unawaited(_save());
  }

  void reset() {
    state = state.copyWith(
      running: false,
      clearEndTime: true,
      remainingSeconds: state.totalSeconds,
    );
    unawaited(_save());
  }
}
