import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/spacing_tokens.dart';
import '../../../core/theme/theme_extension.dart';
import '../../../core/time/clock_provider.dart';
import '../../../core/widgets/depth/depth_button.dart';
import '../../../core/widgets/depth/inset_well.dart';
import '../../../core/widgets/depth/raised_card.dart';
import '../../../core/widgets/kairos_3d_icon.dart';
import '../../../core/widgets/kairos_scaffold.dart';
import 'alarm_controller.dart';

/// In-app diagnostics and one-tap fixes so alarms ring reliably even when the
/// app is closed, killed, or the phone is locked.
class AlarmReliabilityPage extends ConsumerStatefulWidget {
  const AlarmReliabilityPage({super.key});

  @override
  ConsumerState<AlarmReliabilityPage> createState() =>
      _AlarmReliabilityPageState();
}

class _AlarmReliabilityPageState extends ConsumerState<AlarmReliabilityPage>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.invalidate(alarmReliabilityProvider);
    }
  }

  Future<void> _scheduleTestAlarm() async {
    final platform = ref.read(alarmPlatformServiceProvider);
    await platform.requestPermissions();
    final nowLocal = ref.read(clockProvider).nowUtc().toLocal();
    final testAt = nowLocal.add(const Duration(minutes: 1));
    await ref
        .read(alarmListProvider.notifier)
        .add(label: 'Test Alarm', hour: testAt.hour, minute: testAt.minute);
    if (!mounted) return;
    final hh = testAt.hour.toString().padLeft(2, '0');
    final mm = testAt.minute.toString().padLeft(2, '0');
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Test alarm scheduled for $hh:$mm (in ~1 minute).'),
      ),
    );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final statusAsync = ref.watch(alarmReliabilityProvider);
    final platform = ref.read(alarmPlatformServiceProvider);

    return KairosScaffold(
      title: 'Alarm Reliability',
      showBackButton: true,
      body: statusAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(
          child: Text('Could not inspect device alarm permissions.'),
        ),
        data: (status) {
          final mfr = status.manufacturer.toLowerCase();
          return ListView(
            padding: const EdgeInsets.symmetric(vertical: Space.md),
            children: <Widget>[
              RaisedCard(
                padding: const EdgeInsets.all(Space.lg),
                child: Row(
                  children: <Widget>[
                    Kairos3DIcon(
                      name: status.allHealthy
                          ? KairosIconName.check
                          : KairosIconName.shield,
                      size: 28,
                      showTile: true,
                      tileSize: 54,
                    ),
                    const SizedBox(width: Space.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            status.allHealthy
                                ? 'All system checks passed'
                                : 'Action needed for reliable alarms',
                            style: kairos.typeScale.section.copyWith(
                              color: colours.textPrimary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            status.allHealthy
                                ? 'Alarms are cleared to wake your screen and ring on time.'
                                : 'Grant the checks below so alarms ring when the app is closed.',
                            style: kairos.typeScale.caption.copyWith(
                              color: colours.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.lg),
              _CheckCard(
                title: 'Notifications',
                subtitle: 'Required to run the foreground alarm service.',
                passed: status.notificationsEnabled,
                onFix: () async {
                  await platform.requestPermissions();
                  await platform.openReliabilitySetting('notifications');
                },
              ),
              const SizedBox(height: Space.sm),
              _CheckCard(
                title: 'Exact Alarms',
                subtitle: 'Fires at the exact minute without Doze delay.',
                passed: status.exactAlarmsAllowed,
                onFix: () => platform.openReliabilitySetting('exactAlarms'),
              ),
              const SizedBox(height: Space.sm),
              _CheckCard(
                title: 'Full-Screen Lockscreen Display',
                subtitle: 'Shows Snooze & Stop over the lock screen.',
                passed: status.fullScreenIntentAllowed,
                onFix: () =>
                    platform.openReliabilitySetting('fullScreenIntent'),
              ),
              const SizedBox(height: Space.sm),
              _CheckCard(
                title: 'Unrestricted Battery',
                subtitle: 'Prevents the OS from killing background alarms.',
                passed: status.ignoringBatteryOptimizations,
                onFix: () =>
                    platform.openReliabilitySetting('batteryOptimization'),
              ),
              const SizedBox(height: Space.lg),
              Text(
                'DEVICE-SPECIFIC GUIDE',
                style: kairos.typeScale.label.copyWith(
                  color: colours.textTertiary,
                ),
              ),
              const SizedBox(height: Space.sm),
              InsetWell(
                padding: const EdgeInsets.all(Space.md),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    _OemTip(
                      brand: 'Xiaomi / HyperOS / POCO',
                      highlight:
                          mfr.contains('xiaomi') ||
                          mfr.contains('redmi') ||
                          mfr.contains('poco'),
                      steps:
                          'App Info → Other permissions → Enable "Display pop-up windows while running in the background", "Show on Lock screen", and "Autostart".',
                    ),
                    const SizedBox(height: Space.sm),
                    _OemTip(
                      brand: 'Vivo / iQOO / Oppo / Realme',
                      highlight:
                          mfr.contains('vivo') ||
                          mfr.contains('iqoo') ||
                          mfr.contains('oppo') ||
                          mfr.contains('realme'),
                      steps:
                          'App Info → Battery → Unrestricted, and Permissions → enable "Floating window / Display over other apps" and "Lock screen display".',
                    ),
                    const SizedBox(height: Space.sm),
                    _OemTip(
                      brand: 'Samsung (One UI)',
                      highlight: mfr.contains('samsung'),
                      steps:
                          'App Info → Battery → Unrestricted, and ensure Kairos is not in "Sleeping" or "Deep sleeping" apps.',
                    ),
                    const SizedBox(height: Space.md),
                    DepthButton(
                      onPressed: () =>
                          platform.openReliabilitySetting('appInfo'),
                      label: 'Open App Info Settings',
                      variant: DepthButtonVariant.secondary,
                      height: 48,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: Space.xl),
              DepthButton(
                onPressed: _scheduleTestAlarm,
                label: 'Test Alarm in 1 Minute',
                icon: const Kairos3DIcon(
                  name: KairosIconName.bell,
                  size: 20,
                  tint: Colors.white,
                ),
                variant: DepthButtonVariant.primary,
              ),
              const SizedBox(height: Space.xl),
            ],
          );
        },
      ),
    );
  }
}

class _CheckCard extends StatelessWidget {
  const _CheckCard({
    required this.title,
    required this.subtitle,
    required this.passed,
    required this.onFix,
  });

  final String title;
  final String subtitle;
  final bool passed;
  final VoidCallback onFix;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    return RaisedCard(
      padding: const EdgeInsets.all(Space.md),
      child: Row(
        children: <Widget>[
          Kairos3DIcon(
            name: passed ? KairosIconName.check : KairosIconName.shield,
            size: 22,
            showTile: true,
            tileSize: 44,
          ),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  style: kairos.typeScale.body.copyWith(
                    color: colours.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: kairos.typeScale.caption.copyWith(
                    color: colours.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          if (!passed) ...<Widget>[
            const SizedBox(width: Space.sm),
            DepthButton(
              onPressed: onFix,
              label: 'Fix',
              variant: DepthButtonVariant.primary,
              height: 40,
            ),
          ],
        ],
      ),
    );
  }
}

class _OemTip extends StatelessWidget {
  const _OemTip({
    required this.brand,
    required this.steps,
    this.highlight = false,
  });

  final String brand;
  final String steps;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          highlight ? '$brand (Your Device)' : brand,
          style: kairos.typeScale.caption.copyWith(
            color: highlight ? colours.accent : colours.textPrimary,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          steps,
          style: kairos.typeScale.caption.copyWith(
            color: colours.textSecondary,
          ),
        ),
      ],
    );
  }
}
