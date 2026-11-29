import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/time/clock_provider.dart';

class KairosTimerItem {
  const KairosTimerItem({
    required this.id,
    required this.label,
    required this.totalSeconds,
    required this.remainingSeconds,
    this.endTimeUtc,
    this.running = false,
  });

  final String id;
  final String label;
  final int totalSeconds;
  final int remainingSeconds;
  final DateTime? endTimeUtc;
  final bool running;

  int currentRemaining(DateTime nowUtc) {
    if (!running || endTimeUtc == null) return remainingSeconds;
    final diff = endTimeUtc!.difference(nowUtc).inSeconds;
    return diff < 0 ? 0 : diff;
  }

  KairosTimerItem copyWith({
    String? label,
    int? totalSeconds,
    int? remainingSeconds,
    DateTime? endTimeUtc,
    bool clearEndTime = false,
    bool? running,
  }) {
    return KairosTimerItem(
      id: id,
      label: label ?? this.label,
      totalSeconds: totalSeconds ?? this.totalSeconds,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      endTimeUtc: clearEndTime ? null : (endTimeUtc ?? this.endTimeUtc),
      running: running ?? this.running,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'id': id,
    'label': label,
    'totalSeconds': totalSeconds,
    'remainingSeconds': remainingSeconds,
    'endTimeUtc': endTimeUtc?.toUtc().toIso8601String(),
    'running': running,
  };

  factory KairosTimerItem.fromJson(Map<String, dynamic> json) {
    final endRaw = json['endTimeUtc'] as String?;
    return KairosTimerItem(
      id: json['id'] as String,
      label: json['label'] as String? ?? 'Timer',
      totalSeconds: json['totalSeconds'] as int? ?? 300,
      remainingSeconds: json['remainingSeconds'] as int? ?? 300,
      endTimeUtc: endRaw == null ? null : DateTime.parse(endRaw).toUtc(),
      running: json['running'] as bool? ?? false,
    );
  }
}

final timerListProvider =
    NotifierProvider<TimerListNotifier, List<KairosTimerItem>>(
      TimerListNotifier.new,
    );

class TimerListNotifier extends Notifier<List<KairosTimerItem>> {
  static const String _storageKey = 'kairos.timers.v1';

  @override
  List<KairosTimerItem> build() {
    unawaited(_load());
    return const <KairosTimerItem>[
      KairosTimerItem(
        id: 'default-5m',
        label: '5 min Timer',
        totalSeconds: 300,
        remainingSeconds: 300,
      ),
    ];
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final list = (jsonDecode(raw) as List<dynamic>)
          .whereType<Map<String, dynamic>>()
          .map(KairosTimerItem.fromJson)
          .toList(growable: false);
      if (list.isNotEmpty) {
        state = list;
      }
    } catch (_) {}
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(state.map((t) => t.toJson()).toList()),
      );
    } catch (_) {}
  }

  void addPreset(int minutes, {bool startNow = false}) {
    final nowUtc = ref.read(clockProvider).nowUtc();
    final id = '${nowUtc.microsecondsSinceEpoch}-${Random().nextInt(1 << 16)}';
    final total = minutes * 60;
    final item = KairosTimerItem(
      id: id,
      label: '$minutes min Timer',
      totalSeconds: total,
      remainingSeconds: total,
      endTimeUtc: startNow ? nowUtc.add(Duration(seconds: total)) : null,
      running: startNow,
    );
    state = <KairosTimerItem>[item, ...state];
    unawaited(_save());
  }

  void setDuration(String id, int minutes) {
    final total = minutes * 60;
    state = state
        .map(
          (t) => t.id == id
              ? t.copyWith(
                  label: '$minutes min Timer',
                  totalSeconds: total,
                  remainingSeconds: total,
                  running: false,
                  clearEndTime: true,
                )
              : t,
        )
        .toList(growable: false);
    unawaited(_save());
  }

  void toggle(String id) {
    final nowUtc = ref.read(clockProvider).nowUtc();
    state = state
        .map((t) {
          if (t.id != id) return t;
          if (t.running) {
            final rem = t.currentRemaining(nowUtc);
            return t.copyWith(
              remainingSeconds: rem,
              running: false,
              clearEndTime: true,
            );
          } else {
            final rem = t.remainingSeconds <= 0
                ? t.totalSeconds
                : t.remainingSeconds;
            return t.copyWith(
              remainingSeconds: rem,
              endTimeUtc: nowUtc.add(Duration(seconds: rem)),
              running: true,
            );
          }
        })
        .toList(growable: false);
    unawaited(_save());
  }

  void addMinute(String id) {
    final nowUtc = ref.read(clockProvider).nowUtc();
    state = state
        .map((t) {
          if (t.id != id) return t;
          final rem = t.currentRemaining(nowUtc) + 60;
          return t.copyWith(
            totalSeconds: t.totalSeconds + 60,
            remainingSeconds: rem,
            endTimeUtc: t.running ? nowUtc.add(Duration(seconds: rem)) : null,
          );
        })
        .toList(growable: false);
    unawaited(_save());
  }

  void reset(String id) {
    state = state
        .map(
          (t) => t.id == id
              ? t.copyWith(
                  remainingSeconds: t.totalSeconds,
                  running: false,
                  clearEndTime: true,
                )
              : t,
        )
        .toList(growable: false);
    unawaited(_save());
  }

  void remove(String id) {
    if (state.length <= 1) return;
    state = state.where((t) => t.id != id).toList(growable: false);
    unawaited(_save());
  }

  void markFinished(String id) {
    state = state
        .map(
          (t) => t.id == id
              ? t.copyWith(
                  remainingSeconds: 0,
                  running: false,
                  clearEndTime: true,
                )
              : t,
        )
        .toList(growable: false);
    unawaited(_save());
  }
}
