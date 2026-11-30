import 'package:flutter/services.dart';

import '../domain/alarm.dart';

/// Snapshot of Android/platform alarm reliability permissions & OEM info.
class AlarmReliabilityStatus {
  const AlarmReliabilityStatus({
    this.notificationsEnabled = true,
    this.exactAlarmsAllowed = true,
    this.fullScreenIntentAllowed = true,
    this.ignoringBatteryOptimizations = true,
    this.manufacturer = '',
  });

  final bool notificationsEnabled;
  final bool exactAlarmsAllowed;
  final bool fullScreenIntentAllowed;
  final bool ignoringBatteryOptimizations;
  final String manufacturer;

  bool get allHealthy =>
      notificationsEnabled &&
      exactAlarmsAllowed &&
      fullScreenIntentAllowed &&
      ignoringBatteryOptimizations;
}

/// Platform bridge for native exact-alarm scheduling, sound enumeration,
/// custom file picking, reliability checks, and shake-sensor streaming.
abstract interface class AlarmPlatformService {
  Future<void> syncAlarms(List<Alarm> alarms, DateTime nowLocal);
  Future<List<AlarmSound>> getAvailableSounds();
  Future<AlarmSound?> pickCustomSound();
  Future<void> previewSound(String soundId);
  Future<void> stopPreview();
  Future<void> testVibration();
  Future<void> startRinging({
    required String alarmId,
    required String label,
    required String timeLabel,
    required String soundId,
    required int volumeRampMinutes,
    bool vibrate = true,
  });
  Future<void> stopRinging();
  Future<Map<String, dynamic>?> consumePendingRing();
  Future<void> requestPermissions();
  Future<AlarmReliabilityStatus> getReliabilityStatus();
  Future<void> openReliabilitySetting(String key);
  Stream<double> shakeMagnitudeStream();
  void setOnRingCallback(void Function(Map<String, dynamic> payload)? callback);
}

class MethodChannelAlarmPlatformService implements AlarmPlatformService {
  MethodChannelAlarmPlatformService({
    MethodChannel? channel,
    EventChannel? shakeChannel,
  }) : _channel = channel ?? const MethodChannel('app.kairos/alarms'),
       _shakeChannel = shakeChannel ?? const EventChannel('app.kairos/shake');

  final MethodChannel _channel;
  final EventChannel _shakeChannel;
  void Function(Map<String, dynamic> payload)? _onRingCallback;
  bool _handlerRegistered = false;

  static const List<AlarmSound> fallbackSounds = <AlarmSound>[
    AlarmSound(id: 'default', name: 'Default Alarm'),
    AlarmSound(id: 'silent', name: 'Silent (Vibrate Only)'),
  ];

  void _ensureHandler() {
    if (_handlerRegistered) return;
    _handlerRegistered = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onAlarmRing') {
        final args = call.arguments;
        if (args is Map) {
          _onRingCallback?.call(Map<String, dynamic>.from(args));
        }
      }
    });
  }

  @override
  void setOnRingCallback(
    void Function(Map<String, dynamic> payload)? callback,
  ) {
    _onRingCallback = callback;
    _ensureHandler();
  }

  @override
  Future<void> syncAlarms(List<Alarm> alarms, DateTime nowLocal) async {
    final nowUtc = nowLocal.toUtc();
    final payload = alarms
        .where((alarm) => alarm.enabled || alarm.isSnoozedAt(nowUtc))
        .map((alarm) {
          final next = alarm.nextOccurrence(nowLocal);
          return <String, dynamic>{
            'id': alarm.id,
            'label': alarm.label,
            'hour': alarm.hour,
            'minute': alarm.minute,
            'repeatDays': alarm.repeatDays.toList()..sort(),
            'enabled': alarm.enabled,
            'wakeWindowMinutes': alarm.wakeWindowMinutes,
            'volumeRampMinutes': alarm.volumeRampMinutes,
            'dismissal': alarm.dismissal.name,
            'skipNext': alarm.skipNext,
            'soundId': alarm.soundId,
            'soundName': alarm.soundName,
            'vibrate': alarm.vibrate,
            'snoozeMinutes': alarm.snoozeMinutes,
            'snoozedUntilEpochMs': alarm.snoozedUntilUtc
                ?.toUtc()
                .millisecondsSinceEpoch,
            'triggerAtEpochMs': next?.toUtc().millisecondsSinceEpoch,
          };
        })
        .where((item) => item['triggerAtEpochMs'] != null)
        .toList(growable: false);

    try {
      await _channel.invokeMethod<void>('syncAlarms', <String, dynamic>{
        'alarms': payload,
      });
    } catch (_) {}
  }

  @override
  Future<List<AlarmSound>> getAvailableSounds() async {
    try {
      final result = await _channel.invokeListMethod<dynamic>(
        'getAvailableSounds',
      );
      if (result == null || result.isEmpty) {
        return fallbackSounds;
      }
      final sounds = <AlarmSound>[];
      for (final item in result) {
        if (item is Map) {
          final id = item['id']?.toString();
          final name = item['name']?.toString();
          if (id != null && name != null && name.isNotEmpty) {
            sounds.add(AlarmSound(id: id, name: name));
          }
        }
      }
      return sounds.isEmpty ? fallbackSounds : sounds;
    } catch (_) {
      return fallbackSounds;
    }
  }

  @override
  Future<AlarmSound?> pickCustomSound() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'pickCustomSound',
      );
      if (result == null) return null;
      final id = result['id']?.toString();
      final name = result['name']?.toString();
      if (id == null || id.isEmpty) return null;
      return AlarmSound(id: id, name: name ?? 'Custom Sound');
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> previewSound(String soundId) async {
    try {
      await _channel.invokeMethod<void>('previewSound', <String, dynamic>{
        'soundId': soundId,
      });
    } catch (_) {}
  }

  @override
  Future<void> stopPreview() async {
    try {
      await _channel.invokeMethod<void>('stopPreview');
    } catch (_) {}
  }

  @override
  Future<void> testVibration() async {
    try {
      await _channel.invokeMethod<void>('testVibration');
    } catch (_) {}
  }

  @override
  Future<void> startRinging({
    required String alarmId,
    required String label,
    required String timeLabel,
    required String soundId,
    required int volumeRampMinutes,
    bool vibrate = true,
  }) async {
    try {
      await _channel.invokeMethod<void>('startRinging', <String, dynamic>{
        'alarmId': alarmId,
        'label': label,
        'timeLabel': timeLabel,
        'soundId': soundId,
        'volumeRampMinutes': volumeRampMinutes,
        'vibrate': vibrate,
      });
    } catch (_) {}
  }

  @override
  Future<void> stopRinging() async {
    try {
      await _channel.invokeMethod<void>('stopRinging');
    } catch (_) {}
  }

  @override
  Future<Map<String, dynamic>?> consumePendingRing() async {
    try {
      final result = await _channel.invokeMapMethod<String, dynamic>(
        'consumePendingRing',
      );
      return result;
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> requestPermissions() async {
    try {
      await _channel.invokeMethod<void>('requestPermissions');
    } catch (_) {}
  }

  @override
  Future<AlarmReliabilityStatus> getReliabilityStatus() async {
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>(
        'getReliabilityStatus',
      );
      if (map == null) return const AlarmReliabilityStatus();
      return AlarmReliabilityStatus(
        notificationsEnabled: map['notificationsEnabled'] as bool? ?? true,
        exactAlarmsAllowed: map['exactAlarmsAllowed'] as bool? ?? true,
        fullScreenIntentAllowed:
            map['fullScreenIntentAllowed'] as bool? ?? true,
        ignoringBatteryOptimizations:
            map['ignoringBatteryOptimizations'] as bool? ?? true,
        manufacturer: map['manufacturer']?.toString() ?? '',
      );
    } catch (_) {
      return const AlarmReliabilityStatus();
    }
  }

  @override
  Future<void> openReliabilitySetting(String key) async {
    try {
      await _channel.invokeMethod<void>(
        'openReliabilitySetting',
        <String, dynamic>{'key': key},
      );
    } catch (_) {}
  }

  @override
  Stream<double> shakeMagnitudeStream() {
    try {
      return _shakeChannel
          .receiveBroadcastStream()
          .where((event) => event is num)
          .map((event) => (event as num).toDouble());
    } catch (_) {
      return const Stream<double>.empty();
    }
  }
}
