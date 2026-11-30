import 'dart:async';

import 'package:flutter/foundation.dart';

import 'time_service.dart';

/// Single aligned UTC ticker. Publishes at each real second boundary, correcting drift.
class KairosClockTicker extends ValueNotifier<DateTime> {
  KairosClockTicker(this.clock) : super(clock.nowUtc().toUtc());

  final Clock clock;
  Timer? _timer;
  bool _running = false;
  bool _disposed = false;

  bool get running => _running;

  void start() {
    if (_disposed) return;
    if (_running) return;
    _running = true;
    _tick();
  }

  void stop() {
    _running = false;
    _timer?.cancel();
    _timer = null;
  }

  void pause() => stop();

  void resume() => start();

  void _tick() {
    if (!_running || _disposed) return;
    final now = clock.nowUtc().toUtc();
    value = now;
    _scheduleNext();
  }

  void _scheduleNext() {
    if (!_running || _disposed) return;
    _timer?.cancel();
    final now = clock.nowUtc().toUtc();
    final msIntoSecond = now.millisecondsSinceEpoch % 1000;
    final delayMs = msIntoSecond == 0 ? 1000 : 1000 - msIntoSecond;
    _timer = Timer(Duration(milliseconds: delayMs), _tick);
  }

  @override
  void dispose() {
    _disposed = true;
    stop();
    super.dispose();
  }
}
