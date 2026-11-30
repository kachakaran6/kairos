import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kairos/app/theme/kairos_theme_data.dart';
import 'package:kairos/core/time/time_service.dart';
import 'package:kairos/features/alarm/data/alarm_platform_service.dart';
import 'package:kairos/features/alarm/data/alarm_repository.dart';
import 'package:kairos/features/alarm/domain/alarm.dart';
import 'package:kairos/features/alarm/presentation/alarm_controller.dart';
import 'package:kairos/features/alarm/presentation/alarm_page.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAlarmPlatformService implements AlarmPlatformService {
  int syncCalls = 0;
  List<Alarm> lastSynced = const <Alarm>[];
  String? lastPreviewed;

  @override
  Future<void> syncAlarms(List<Alarm> alarms, DateTime nowLocal) async {
    syncCalls++;
    lastSynced = List<Alarm>.of(alarms);
  }

  @override
  Future<List<AlarmSound>> getAvailableSounds() async => const <AlarmSound>[
    AlarmSound(id: 'default', name: 'Default Alarm'),
    AlarmSound(id: 'bell', name: 'Morning Bell'),
    AlarmSound(id: 'silent', name: 'Silent (Vibrate Only)'),
  ];

  @override
  Future<AlarmSound?> pickCustomSound() async => null;

  @override
  Future<void> previewSound(String soundId) async {
    lastPreviewed = soundId;
  }

  @override
  Future<void> stopPreview() async {}

  @override
  Future<void> testVibration() async {}

  @override
  Future<void> startRinging({
    required String alarmId,
    required String label,
    required String timeLabel,
    required String soundId,
    required int volumeRampMinutes,
    bool vibrate = true,
  }) async {}

  @override
  Future<void> stopRinging() async {}

  @override
  Future<Map<String, dynamic>?> consumePendingRing() async => null;

  @override
  Future<void> requestPermissions() async {}

  @override
  Future<AlarmReliabilityStatus> getReliabilityStatus() async =>
      const AlarmReliabilityStatus();

  @override
  Future<void> openReliabilitySetting(String key) async {}

  @override
  Stream<double> shakeMagnitudeStream() => const Stream<double>.empty();

  @override
  void setOnRingCallback(
    void Function(Map<String, dynamic> payload)? callback,
  ) {}
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  Widget wrap(
    AlarmRepository repository,
    Clock clock, {
    AlarmPlatformService? platform,
  }) {
    return ProviderScope(
      overrides: [
        alarmRepositoryProvider.overrideWithValue(repository),
        alarmPlatformServiceProvider.overrideWithValue(
          platform ?? _FakeAlarmPlatformService(),
        ),
      ],
      child: MaterialApp(
        theme: KairosThemeData.dark(),
        home: AlarmPage(clock: clock),
      ),
    );
  }

  testWidgets('alarm list shows the empty state', (tester) async {
    final clock = FixedClock(DateTime.utc(2026, 11, 16, 2));
    await tester.pumpWidget(wrap(InMemoryAlarmRepository(), clock));
    await tester.pumpAndSettle();

    expect(find.text('No alarms yet'), findsOneWidget);
    expect(find.text('Alarm'), findsWidgets);
  });

  testWidgets('alarm list shows time, label and next ring', (tester) async {
    final clock = FixedClock(DateTime.utc(2026, 11, 16, 2));
    final alarm = Alarm(
      id: 'a1',
      label: 'Wake up',
      hour: 7,
      minute: 30,
      repeatDays: const <int>{DateTime.monday},
      createdAtUtc: DateTime.utc(2026, 11, 16),
    );
    await tester.pumpWidget(
      wrap(InMemoryAlarmRepository(<Alarm>[alarm]), clock),
    );
    await tester.pumpAndSettle();

    expect(find.text('07:30'), findsOneWidget);
    expect(find.text('Wake up'), findsWidgets);
    expect(find.text('Mon'), findsOneWidget);
    expect(find.textContaining('Rings in'), findsWidgets);
  });

  testWidgets('the add button opens the editor', (tester) async {
    final clock = FixedClock(DateTime.utc(2026, 11, 16, 2));
    await tester.pumpWidget(wrap(InMemoryAlarmRepository(), clock));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Alarm'));
    await tester.pumpAndSettle();

    expect(find.text('New alarm'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Sound & Vibration'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('Sound & Vibration'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Preview Alarm Ring'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Preview Alarm Ring'), findsOneWidget);
  });

  testWidgets('alarm editor allows selecting and saving an alarm sound', (
    tester,
  ) async {
    final clock = FixedClock(DateTime.utc(2026, 11, 16, 2));
    final platform = _FakeAlarmPlatformService();
    await tester.pumpWidget(
      wrap(InMemoryAlarmRepository(), clock, platform: platform),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Alarm'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Default Alarm'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(find.text('Default Alarm'), findsOneWidget);

    await tester.tap(find.text('Default Alarm'));
    await tester.pumpAndSettle();

    expect(find.text('Alarm Sound'), findsOneWidget);
    await tester.tap(find.text('Morning Bell'));
    await tester.pumpAndSettle();
    expect(platform.lastPreviewed, 'bell');

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Morning Bell'), findsOneWidget);

    await tester.tap(find.text('Save Alarm'));
    await tester.pumpAndSettle();
    expect(platform.syncCalls, greaterThanOrEqualTo(2));
    expect(platform.lastSynced.single.soundId, 'bell');
    expect(platform.lastSynced.single.soundName, 'Morning Bell');
  });

  testWidgets('snoozed alarm shows chip on original card without new row', (
    tester,
  ) async {
    final clock = FixedClock(DateTime.utc(2026, 11, 16, 2, 0));
    final snoozeUntil = DateTime.utc(2026, 11, 16, 2, 10);
    final alarm = Alarm(
      id: 'a1',
      label: 'Morning',
      hour: 7,
      minute: 30,
      snoozedUntilUtc: snoozeUntil,
      createdAtUtc: DateTime.utc(2026, 11, 16),
    );
    await tester.pumpWidget(
      wrap(InMemoryAlarmRepository(<Alarm>[alarm]), clock),
    );
    await tester.pumpAndSettle();

    expect(find.text('Morning'), findsWidgets);
    expect(find.textContaining('Snoozed until'), findsWidgets);
  });

  testWidgets('alarm page renders at 310% text scale without overflow', (
    tester,
  ) async {
    final clock = FixedClock(DateTime.utc(2026, 11, 16, 2));
    final alarm = Alarm(
      id: 'a1',
      label: 'Wake up',
      hour: 7,
      minute: 30,
      createdAtUtc: DateTime.utc(2026, 11, 16),
    );
    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(3.1)),
        child: wrap(InMemoryAlarmRepository(<Alarm>[alarm]), clock),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('07:30'), findsOneWidget);
  });
}
