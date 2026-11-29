import 'dart:async';
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/time/clock_provider.dart';

class StopwatchState {
  const StopwatchState({
    this.accumulatedMs = 0,
    this.startedAtUtc,
    this.lapSplitsMs = const <int>[],
  });

  final int accumulatedMs;
  final DateTime? startedAtUtc;
  final List<int> lapSplitsMs;

  bool get running => startedAtUtc != null;

  Duration elapsedAt(DateTime nowUtc) {
    if (startedAtUtc == null) return Duration(milliseconds: accumulatedMs);
    final delta = nowUtc.difference(startedAtUtc!).inMilliseconds;
    return Duration(milliseconds: accumulatedMs + (delta < 0 ? 0 : delta));
  }
}

final stopwatchProvider = NotifierProvider<StopwatchNotifier, StopwatchState>(
  StopwatchNotifier.new,
);

class StopwatchNotifier extends Notifier<StopwatchState> {
  static const String _storageKey = 'kairos.stopwatch.v1';

  @override
  StopwatchState build() {
    unawaited(_load());
    return const StopwatchState();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final startRaw = map['startedAtUtc'] as String?;
      state = StopwatchState(
        accumulatedMs: map['accumulatedMs'] as int? ?? 0,
        startedAtUtc: startRaw == null
            ? null
            : DateTime.parse(startRaw).toUtc(),
        lapSplitsMs: (map['lapSplitsMs'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<int>()
            .toList(growable: false),
      );
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(<String, dynamic>{
          'accumulatedMs': state.accumulatedMs,
          'startedAtUtc': state.startedAtUtc?.toUtc().toIso8601String(),
          'lapSplitsMs': state.lapSplitsMs,
        }),
      );
    } catch (_) {}
  }

  void toggle() {
    final nowUtc = ref.read(clockProvider).nowUtc();
    if (state.running) {
      final total = state.elapsedAt(nowUtc).inMilliseconds;
      state = StopwatchState(
        accumulatedMs: total,
        startedAtUtc: null,
        lapSplitsMs: state.lapSplitsMs,
      );
    } else {
      state = StopwatchState(
        accumulatedMs: state.accumulatedMs,
        startedAtUtc: nowUtc,
        lapSplitsMs: state.lapSplitsMs,
      );
    }
    unawaited(_save());
  }

  void lap() {
    final nowUtc = ref.read(clockProvider).nowUtc();
    final totalMs = state.elapsedAt(nowUtc).inMilliseconds;
    if (totalMs <= 0) return;
    final previousTotal = state.lapSplitsMs.fold<int>(0, (a, b) => a + b);
    final split = totalMs - previousTotal;
    if (split <= 0) return;
    state = StopwatchState(
      accumulatedMs: state.accumulatedMs,
      startedAtUtc: state.startedAtUtc,
      lapSplitsMs: <int>[split, ...state.lapSplitsMs],
    );
    unawaited(_save());
  }

  void reset() {
    state = const StopwatchState();
    unawaited(_save());
  }
}
