import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum FocusLockMode {
  callsOnly('calls_only', 'Calls Only', 'Allow incoming calls, silence apps'),
  messagesOnly(
    'messages_only',
    'Messages Only',
    'Allow SMS/messages, silence calls & apps',
  ),
  callsAndMessages(
    'calls_and_messages',
    'Calls + Messages',
    'Allow calls & SMS, silence all other apps',
  ),
  totalSilence(
    'total_silence',
    'Total Silence',
    'Block all calls, messages, and notifications',
  );

  const FocusLockMode(this.wireValue, this.label, this.subtitle);
  final String wireValue;
  final String label;
  final String subtitle;

  static FocusLockMode fromWire(String? value) {
    return FocusLockMode.values.firstWhere(
      (e) => e.wireValue == value,
      orElse: () => FocusLockMode.callsOnly,
    );
  }
}

enum FocusChallengeType {
  math('math', 'Math Brainstorm', 'Solve 2 multi-step equations to unlock'),
  typing(
    'typing',
    'Commitment Phrase',
    'Type a 9-word focus pledge accurately',
  ),
  hold3('hold3', '3-Step Deliberate', '3 sequential confirmations to unlock');

  const FocusChallengeType(this.wireValue, this.label, this.subtitle);
  final String wireValue;
  final String label;
  final String subtitle;

  static FocusChallengeType fromWire(String? value) {
    return FocusChallengeType.values.firstWhere(
      (e) => e.wireValue == value,
      orElse: () => FocusChallengeType.math,
    );
  }
}

class FocusLockState {
  const FocusLockState({
    this.lockActive = false,
    this.mode = FocusLockMode.callsOnly,
    this.blockedPackages = const <String>{
      'com.whatsapp',
      'com.instagram.android',
    },
    this.whatsappVipOnly = false,
    this.vipContacts = const <String>[],
    this.challengeType = FocusChallengeType.math,
    this.scheduleEnabled = false,
    this.scheduleStartMinutes = 9 * 60,
    this.scheduleEndMinutes = 18 * 60,
    this.dndGranted = false,
    this.accessibilityGranted = false,
    this.notificationListenerGranted = false,
  });

  final bool lockActive;
  final FocusLockMode mode;
  final Set<String> blockedPackages;
  final bool whatsappVipOnly;
  final List<String> vipContacts;
  final FocusChallengeType challengeType;
  final bool scheduleEnabled;
  final int scheduleStartMinutes;
  final int scheduleEndMinutes;
  final bool dndGranted;
  final bool accessibilityGranted;
  final bool notificationListenerGranted;

  FocusLockState copyWith({
    bool? lockActive,
    FocusLockMode? mode,
    Set<String>? blockedPackages,
    bool? whatsappVipOnly,
    List<String>? vipContacts,
    FocusChallengeType? challengeType,
    bool? scheduleEnabled,
    int? scheduleStartMinutes,
    int? scheduleEndMinutes,
    bool? dndGranted,
    bool? accessibilityGranted,
    bool? notificationListenerGranted,
  }) {
    return FocusLockState(
      lockActive: lockActive ?? this.lockActive,
      mode: mode ?? this.mode,
      blockedPackages: blockedPackages ?? this.blockedPackages,
      whatsappVipOnly: whatsappVipOnly ?? this.whatsappVipOnly,
      vipContacts: vipContacts ?? this.vipContacts,
      challengeType: challengeType ?? this.challengeType,
      scheduleEnabled: scheduleEnabled ?? this.scheduleEnabled,
      scheduleStartMinutes: scheduleStartMinutes ?? this.scheduleStartMinutes,
      scheduleEndMinutes: scheduleEndMinutes ?? this.scheduleEndMinutes,
      dndGranted: dndGranted ?? this.dndGranted,
      accessibilityGranted: accessibilityGranted ?? this.accessibilityGranted,
      notificationListenerGranted:
          notificationListenerGranted ?? this.notificationListenerGranted,
    );
  }

  Map<String, dynamic> toNativeConfig() {
    return <String, dynamic>{
      'mode': mode.wireValue,
      'blockedPackages': blockedPackages.toList(),
      'vipWhatsAppContacts': vipContacts,
      'whatsappVipOnly': whatsappVipOnly,
      'challengeType': challengeType.wireValue,
      'scheduleEnabled': scheduleEnabled,
      'scheduleStartMin': scheduleStartMinutes,
      'scheduleEndMin': scheduleEndMinutes,
    };
  }
}

final focusLockProvider = NotifierProvider<FocusLockNotifier, FocusLockState>(
  FocusLockNotifier.new,
);

class FocusLockNotifier extends Notifier<FocusLockState> {
  static const String _storageKey = 'kairos.focus_lock.v1';
  static const MethodChannel _channel = MethodChannel('app.kairos/focus');

  @override
  FocusLockState build() {
    unawaited(_load());
    unawaited(refreshPermissions());
    return const FocusLockState();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_storageKey);
      if (raw == null || raw.isEmpty) return;
      final map = jsonDecode(raw) as Map<String, dynamic>;
      state = state.copyWith(
        lockActive: map['lockActive'] as bool? ?? false,
        mode: FocusLockMode.fromWire(map['mode'] as String?),
        blockedPackages:
            (map['blockedPackages'] as List<dynamic>? ??
                    const <dynamic>['com.whatsapp', 'com.instagram.android'])
                .whereType<String>()
                .toSet(),
        whatsappVipOnly: map['whatsappVipOnly'] as bool? ?? false,
        vipContacts: (map['vipContacts'] as List<dynamic>? ?? const <dynamic>[])
            .whereType<String>()
            .toList(),
        challengeType: FocusChallengeType.fromWire(
          map['challengeType'] as String?,
        ),
        scheduleEnabled: map['scheduleEnabled'] as bool? ?? false,
        scheduleStartMinutes: map['scheduleStartMinutes'] as int? ?? 9 * 60,
        scheduleEndMinutes: map['scheduleEndMinutes'] as int? ?? 18 * 60,
      );
      await _syncNativeConfig();
    } catch (_) {
      // Ignore corrupt storage
    }
  }

  Future<void> _save() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _storageKey,
        jsonEncode(<String, dynamic>{
          'lockActive': state.lockActive,
          'mode': state.mode.wireValue,
          'blockedPackages': state.blockedPackages.toList(),
          'whatsappVipOnly': state.whatsappVipOnly,
          'vipContacts': state.vipContacts,
          'challengeType': state.challengeType.wireValue,
          'scheduleEnabled': state.scheduleEnabled,
          'scheduleStartMinutes': state.scheduleStartMinutes,
          'scheduleEndMinutes': state.scheduleEndMinutes,
        }),
      );
    } catch (_) {
      // Best effort
    }
  }

  Future<void> _syncNativeConfig() async {
    try {
      await _channel.invokeMethod<void>(
        'updateFocusConfig',
        state.toNativeConfig(),
      );
    } catch (_) {
      // Non-Android / test environment
    }
  }

  Future<void> refreshPermissions() async {
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>(
        'getPermissionsStatus',
      );
      if (map == null) return;
      state = state.copyWith(
        dndGranted: map['dnd'] as bool? ?? false,
        accessibilityGranted: map['accessibility'] as bool? ?? false,
        notificationListenerGranted:
            map['notificationListener'] as bool? ?? false,
      );
    } catch (_) {
      // Non-Android / test environment
    }
  }

  Future<void> openDndSettings() async {
    try {
      await _channel.invokeMethod<void>('openDndSettings');
    } catch (_) {}
  }

  Future<void> openAccessibilitySettings() async {
    try {
      await _channel.invokeMethod<void>('openAccessibilitySettings');
    } catch (_) {}
  }

  Future<void> openNotificationListenerSettings() async {
    try {
      await _channel.invokeMethod<void>('openNotificationListenerSettings');
    } catch (_) {}
  }

  Future<void> toggleLock() async {
    final next = !state.lockActive;
    state = state.copyWith(lockActive: next);
    await _save();
    try {
      if (next) {
        await _channel.invokeMethod<void>(
          'startFocusLock',
          state.toNativeConfig(),
        );
      } else {
        await _channel.invokeMethod<void>('stopFocusLock');
      }
    } catch (_) {}
  }

  Future<void> setMode(FocusLockMode mode) async {
    state = state.copyWith(mode: mode);
    await _save();
    await _syncNativeConfig();
  }

  Future<void> toggleBlockedPackage(String packageName) async {
    final next = Set<String>.from(state.blockedPackages);
    if (next.contains(packageName)) {
      next.remove(packageName);
    } else {
      next.add(packageName);
    }
    state = state.copyWith(blockedPackages: next);
    await _save();
    await _syncNativeConfig();
  }

  Future<void> setWhatsappVipOnly(bool enabled) async {
    state = state.copyWith(whatsappVipOnly: enabled);
    await _save();
    await _syncNativeConfig();
  }

  Future<void> addVipContact(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    if (state.vipContacts.any(
      (c) => c.toLowerCase() == trimmed.toLowerCase(),
    )) {
      return;
    }
    state = state.copyWith(
      vipContacts: <String>[...state.vipContacts, trimmed],
    );
    await _save();
    await _syncNativeConfig();
  }

  Future<void> removeVipContact(String name) async {
    state = state.copyWith(
      vipContacts: state.vipContacts.where((c) => c != name).toList(),
    );
    await _save();
    await _syncNativeConfig();
  }

  Future<void> setChallengeType(FocusChallengeType type) async {
    state = state.copyWith(challengeType: type);
    await _save();
    await _syncNativeConfig();
  }

  Future<void> setSchedule({
    required bool enabled,
    int? startMinutes,
    int? endMinutes,
  }) async {
    state = state.copyWith(
      scheduleEnabled: enabled,
      scheduleStartMinutes: startMinutes ?? state.scheduleStartMinutes,
      scheduleEndMinutes: endMinutes ?? state.scheduleEndMinutes,
    );
    await _save();
    await _syncNativeConfig();
  }
}
