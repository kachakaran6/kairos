import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/design/depth_tokens.dart';
import '../../core/design/radius_tokens.dart';
import '../../core/design/spacing_tokens.dart';
import '../../core/theme/theme_extension.dart';
import '../../core/time/clock_provider.dart';
import '../../core/time/clock_ticker.dart';
import '../../core/widgets/depth/depth_button.dart';
import '../../core/widgets/depth/depth_switch.dart';
import '../../core/widgets/depth/glass_panel.dart';
import '../../core/widgets/depth/raised_card.dart';
import '../../core/widgets/glass/atmospheric_background.dart';
import '../../core/widgets/kairos_3d_icon.dart';
import '../../core/widgets/rolling_digit.dart';
import '../../features/alarm/domain/alarm.dart';
import '../../features/alarm/presentation/alarm_controller.dart';
import '../../features/alarm/presentation/alarm_editor_page.dart';
import '../../features/alarm/presentation/alarm_page.dart';
import '../../features/focus/presentation/focus_controller.dart';
import '../../features/focus/presentation/focus_page.dart';
import '../../features/moments/domain/moment.dart';
import '../../features/moments/domain/moment_phase.dart';
import '../../features/moments/domain/moment_reading.dart';
import '../../features/moments/presentation/moment_controller.dart';
import '../../features/moments/presentation/moment_detail_page.dart';
import '../../features/moments/presentation/moment_editor_page.dart';
import '../../features/moments/presentation/moments_page.dart';
import '../../features/settings/domain/user_settings.dart';
import '../../features/settings/presentation/settings_controller.dart';
import '../../features/settings/presentation/settings_page.dart';
import '../../features/stopwatch/presentation/stopwatch_controller.dart';
import '../../features/stopwatch/presentation/stopwatch_page.dart';
import '../../features/timer/presentation/timer_controller.dart';
import '../../features/timer/presentation/timer_page.dart';
import '../../features/widgets/presentation/widget_studio_page.dart';
import '../../features/world_clock/presentation/world_clock_page.dart';
import 'kairos_bottom_nav.dart';

/// Three-tab shell: Moments, Now, Widgets.
class KairosShell extends StatefulWidget {
  const KairosShell({super.key, this.initialIndex = 1});

  final int initialIndex;

  @override
  State<KairosShell> createState() => _KairosShellState();
}

class _KairosShellState extends State<KairosShell> {
  late int _index = widget.initialIndex;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    return PopScope(
      canPop: _index == 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index != 1) {
          setState(() => _index = 1);
        }
      },
      child: Scaffold(
        backgroundColor: kairos.colours.background,
        extendBody: true,
        body: AtmosphericBackground(
          child: IndexedStack(
            index: _index,
            children: const <Widget>[
              MomentsPage(),
              _NowPage(),
              WidgetStudioPage(),
            ],
          ),
        ),
        bottomNavigationBar: KairosBottomNav(
          currentIndex: _index,
          onChanged: (value) => setState(() => _index = value),
        ),
      ),
    );
  }
}

class _NowPage extends ConsumerStatefulWidget {
  const _NowPage();

  @override
  ConsumerState<_NowPage> createState() => _NowPageState();
}

class _NowPageState extends ConsumerState<_NowPage>
    with WidgetsBindingObserver {
  late final KairosClockTicker _ticker;
  int _coachStep = 0;
  bool _coachDismissed = false;

  DateTime get _nowUtc => _ticker.value;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _ticker = KairosClockTicker(ref.read(clockProvider))..start();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _ticker.start();
    } else {
      _ticker.stop(); // pause ticker in background / not visible
    }
  }

  String _greetingFor(int hour) {
    if (hour >= 5 && hour < 12) return 'Good morning';
    if (hour >= 12 && hour < 17) return 'Good afternoon';
    if (hour >= 17 && hour < 21) return 'Good evening';
    return 'Good night';
  }

  Color _skyTintFor(int hour, bool isDark) {
    if (hour >= 5 && hour < 9) {
      return isDark ? DepthTokens.skyDawnDark : DepthTokens.skyDawnLight;
    }
    if (hour >= 9 && hour < 17) {
      return isDark ? DepthTokens.skyDayDark : DepthTokens.skyDayLight;
    }
    if (hour >= 17 && hour < 21) {
      return isDark ? DepthTokens.skyDuskDark : DepthTokens.skyDuskLight;
    }
    return isDark ? DepthTokens.skyNightDark : DepthTokens.skyNightLight;
  }

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final nowLocal = _nowUtc.toLocal();
    final alarms = ref.watch(alarmListProvider).value ?? const <Alarm>[];
    final moments = ref.watch(momentListProvider).value ?? const <Moment>[];
    final timers = ref.watch(timerListProvider);
    final focus = ref.watch(focusProvider);
    final stopwatch = ref.watch(stopwatchProvider);

    final runningTimer = timers.where((t) => t.running).firstOrNull;
    final activeAlarm = _nextAlarm(alarms, nowLocal);
    final upcomingMoments =
        moments
            .where(
              (m) =>
                  phaseAt(m, _nowUtc) is NextPhase ||
                  phaseAt(m, _nowUtc) is NowPhase,
            )
            .toList(growable: false)
          ..sort((a, b) => a.targetUtc.compareTo(b.targetUtc));
    final nextMoment = upcomingMoments.firstOrNull;

    final showFirstRunGuide =
        !_coachDismissed && alarms.isEmpty && moments.isEmpty;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(Space.xl, Space.md, Space.xl, 120),
          children: <Widget>[
            // 1. Header with time-of-day sky tint, greeting, rolling clock & Settings DepthButton
            Container(
              padding: const EdgeInsets.all(Space.md),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: <Color>[
                    _skyTintFor(nowLocal.hour, colours.isDark),
                    Colors.transparent,
                  ],
                ),
                borderRadius: RadiusTokens.cardRadius,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          _greetingFor(nowLocal.hour),
                          style: kairos.typeScale.caption.copyWith(
                            color: colours.accent,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                        const SizedBox(height: 4),
                        _LiveClockBlock(ticker: _ticker),
                      ],
                    ),
                  ),
                  Tooltip(
                    message: 'Settings',
                    child: DepthButton(
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const SettingsPage(),
                        ),
                      ),
                      variant: DepthButtonVariant.icon,
                      semanticsLabel: 'Settings',
                      icon: Stack(
                        alignment: Alignment.center,
                        children: [
                          Icon(
                            LucideIcons.settings,
                            size: 0,
                            color: Colors.transparent,
                          ),
                          const Kairos3DIcon(
                            name: KairosIconName.settings,
                            size: 22,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: Space.md),

            // Optional 3-step first-run coach card when empty
            if (showFirstRunGuide) ...<Widget>[
              _FirstRunGuideCard(
                step: _coachStep,
                onNext: () {
                  if (_coachStep < 2) {
                    setState(() => _coachStep += 1);
                  } else {
                    setState(() => _coachDismissed = true);
                  }
                },
                onDismiss: () => setState(() => _coachDismissed = true),
              ),
              const SizedBox(height: Space.md),
            ],

            // 2. "Up next" smart hero card
            _UpNextHeroCard(
              nowUtc: _nowUtc,
              nowLocal: nowLocal,
              runningTimer: runningTimer,
              focus: focus,
              nextAlarm: activeAlarm,
              nextMoment: nextMoment,
            ),

            const SizedBox(height: Space.lg),

            // 3. Quick Actions Row (4 large depth actions)
            Text(
              'QUICK ACTIONS',
              style: kairos.typeScale.label.copyWith(
                color: colours.textTertiary,
              ),
            ),
            const SizedBox(height: Space.sm),
            _QuickActionsRow(),

            const SizedBox(height: Space.lg),

            // 4. Instruments Bento Grid (with live facts & long-press menus)
            Text(
              'INSTRUMENTS',
              style: kairos.typeScale.label.copyWith(
                color: colours.textTertiary,
              ),
            ),
            const SizedBox(height: Space.sm),
            _InstrumentBentoGrid(
              nowUtc: _nowUtc,
              nowLocal: nowLocal,
              nextAlarm: activeAlarm,
              runningTimer: runningTimer,
              stopwatch: stopwatch,
              focus: focus,
            ),

            const SizedBox(height: Space.xl),

            // 5. Today section: 7 raised streak dots + upcoming moments this week
            Text(
              'TODAY',
              style: kairos.typeScale.label.copyWith(
                color: colours.textTertiary,
              ),
            ),
            const SizedBox(height: Space.sm),
            _TodaySection(
              nowUtc: _nowUtc,
              nowLocal: nowLocal,
              focus: focus,
              upcomingMoments: upcomingMoments,
            ),
          ],
        ),
      ),
    );
  }

  (Alarm, DateTime)? _nextAlarm(List<Alarm> items, DateTime nowLocal) {
    (Alarm, DateTime)? best;
    for (final alarm in items) {
      final occ = alarm.nextOccurrence(nowLocal);
      if (occ == null) continue;
      if (best == null || occ.isBefore(best.$2)) {
        best = (alarm, occ);
      }
    }
    return best;
  }
}

class _LiveClockBlock extends ConsumerWidget {
  const _LiveClockBlock({required this.ticker});

  final KairosClockTicker ticker;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return RepaintBoundary(
      child: ValueListenableBuilder<DateTime>(
        valueListenable: ticker,
        builder: (context, nowUtc, _) => _LiveClockBlockContent(nowUtc: nowUtc),
      ),
    );
  }
}

class _LiveClockBlockContent extends ConsumerWidget {
  const _LiveClockBlockContent({required this.nowUtc});

  final DateTime nowUtc;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final settings = ref.watch(settingsProvider);
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    final local = nowUtc.toLocal();
    final use24h = settings.use24HourFormat;

    final String hourStr;
    final String periodStr;
    if (use24h) {
      hourStr = local.hour.toString().padLeft(2, '0');
      periodStr = '';
    } else {
      final h = local.hour == 0
          ? 12
          : (local.hour > 12 ? local.hour - 12 : local.hour);
      hourStr = h.toString();
      periodStr = local.hour >= 12 ? ' PM' : ' AM';
    }
    final minuteStr = local.minute.toString().padLeft(2, '0');
    final seconds = local.second.toString().padLeft(2, '0');
    final secondsStyle = settings.secondsStyle;
    final secondsVisible =
        settings.showSeconds && secondsStyle != SecondsStyle.hidden;

    const months = <String>[
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];
    const weekdays = <String>[
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    final date =
        '${weekdays[local.weekday - 1]}, ${local.day} ${months[local.month - 1]}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              RollingDigit(
                digit: hourStr,
                reduceMotion: reduceMotion,
                style: kairos.typeScale.display.copyWith(
                  fontSize: 68,
                  height: 1.0,
                  fontWeight: FontWeight.w200,
                  color: colours.textPrimary,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
              Text(
                ':',
                style: kairos.typeScale.display.copyWith(
                  fontSize: 68,
                  height: 1.0,
                  fontWeight: FontWeight.w200,
                  color: colours.textPrimary,
                ),
              ),
              RollingDigit(
                digit: minuteStr,
                reduceMotion: reduceMotion,
                style: kairos.typeScale.display.copyWith(
                  fontSize: 68,
                  height: 1.0,
                  fontWeight: FontWeight.w200,
                  color: colours.textPrimary,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
              if (secondsVisible) ...<Widget>[
                const SizedBox(width: Space.xs),
                if (secondsStyle == SecondsStyle.smoothSweep) ...<Widget>[
                  SmoothSecondsSweep(color: colours.accent, size: 24),
                  const SizedBox(width: Space.xs),
                ],
                if (secondsStyle == SecondsStyle.rollingDigits ||
                    secondsStyle == SecondsStyle.smoothSweep)
                  RollingDigit(
                    digit: seconds,
                    reduceMotion: reduceMotion,
                    style: kairos.typeScale.title.copyWith(
                      fontSize: 24,
                      fontWeight: FontWeight.w400,
                      color: colours.accent,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
              ],
              if (periodStr.isNotEmpty) ...<Widget>[
                const SizedBox(width: Space.xs),
                Text(
                  periodStr,
                  style: kairos.typeScale.title.copyWith(
                    fontSize: 20,
                    fontWeight: FontWeight.w400,
                    color: colours.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 4),
        Text(
          date,
          style: kairos.typeScale.caption.copyWith(
            color: colours.textSecondary,
            fontSize: 14,
          ),
        ),
      ],
    );
  }
}

class _FirstRunGuideCard extends StatelessWidget {
  const _FirstRunGuideCard({
    required this.step,
    required this.onNext,
    required this.onDismiss,
  });

  final int step;
  final VoidCallback onNext;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    const steps = <(String, String)>[
      (
        'Welcome to Kairos',
        'Set a reliable alarm or start a 5-minute timer in one tap below.',
      ),
      (
        'Track Moments',
        'Count days, sleeps, or hours to trips, birthdays, and milestones.',
      ),
      (
        'Home Screen Widgets',
        'Customize clean clock & countdown widgets in the Widgets tab.',
      ),
    ];
    final current = steps[step.clamp(0, 2)];

    return RaisedCard(
      padding: const EdgeInsets.all(Space.md),
      child: Row(
        children: <Widget>[
          const Kairos3DIcon(
            name: KairosIconName.bell,
            size: 24,
            showTile: true,
            tileSize: 46,
          ),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${current.$1} (${step + 1}/3)',
                  style: kairos.typeScale.body.copyWith(
                    color: colours.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  current.$2,
                  style: kairos.typeScale.caption.copyWith(
                    color: colours.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: onNext,
            child: Text(step < 2 ? 'Next' : 'Done'),
          ),
          IconButton(
            onPressed: onDismiss,
            icon: Icon(Icons.close, size: 18, color: colours.textTertiary),
          ),
        ],
      ),
    );
  }
}

class _UpNextHeroCard extends ConsumerWidget {
  const _UpNextHeroCard({
    required this.nowUtc,
    required this.nowLocal,
    required this.runningTimer,
    required this.focus,
    required this.nextAlarm,
    required this.nextMoment,
  });

  final DateTime nowUtc;
  final DateTime nowLocal;
  final KairosTimerItem? runningTimer;
  final FocusState focus;
  final (Alarm, DateTime)? nextAlarm;
  final Moment? nextMoment;

  String _fmtSeconds(int sec) {
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;

    // 1. Live Running Timer
    if (runningTimer != null) {
      final rem = runningTimer!.currentRemaining(nowUtc);
      return RaisedCard(
        isSelected: true,
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const TimerPage())),
        padding: const EdgeInsets.all(Space.lg),
        child: Row(
          children: <Widget>[
            const Kairos3DIcon(
              name: KairosIconName.timer,
              size: 30,
              showTile: true,
              tileSize: 56,
            ),
            const SizedBox(width: Space.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'TIMER RUNNING',
                    style: kairos.typeScale.caption.copyWith(
                      color: colours.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    _fmtSeconds(rem),
                    style: kairos.typeScale.title.copyWith(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: colours.textPrimary,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                  Text(
                    runningTimer!.label,
                    style: kairos.typeScale.caption.copyWith(
                      color: colours.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            DepthButton(
              onPressed: () =>
                  ref.read(timerListProvider.notifier).toggle(runningTimer!.id),
              label: 'Pause',
              height: 44,
              variant: DepthButtonVariant.primary,
            ),
          ],
        ),
      );
    }

    // 2. Live Focus Session
    if (focus.running) {
      final rem = focus.currentRemaining(nowUtc);
      return RaisedCard(
        isSelected: true,
        onTap: () => Navigator.of(
          context,
        ).push(MaterialPageRoute<void>(builder: (_) => const FocusPage())),
        padding: const EdgeInsets.all(Space.lg),
        child: Row(
          children: <Widget>[
            const Kairos3DIcon(
              name: KairosIconName.focus,
              size: 30,
              showTile: true,
              tileSize: 56,
            ),
            const SizedBox(width: Space.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    focus.resting ? 'FOCUS BREAK' : 'DEEP FOCUS',
                    style: kairos.typeScale.caption.copyWith(
                      color: colours.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    _fmtSeconds(rem),
                    style: kairos.typeScale.title.copyWith(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      color: colours.textPrimary,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                  Text(
                    focus.soundName,
                    style: kairos.typeScale.caption.copyWith(
                      color: colours.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            DepthButton(
              onPressed: () => ref.read(focusProvider.notifier).toggle(),
              label: 'Pause',
              height: 44,
              variant: DepthButtonVariant.primary,
            ),
          ],
        ),
      );
    }

    // 3. Next Alarm
    if (nextAlarm != null) {
      final alarm = nextAlarm!.$1;
      return RaisedCard(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => AlarmEditorPage(alarm: alarm),
          ),
        ),
        padding: const EdgeInsets.all(Space.lg),
        child: Row(
          children: <Widget>[
            const Kairos3DIcon(
              name: KairosIconName.alarm,
              size: 30,
              showTile: true,
              tileSize: 56,
            ),
            const SizedBox(width: Space.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'UP NEXT · ALARM',
                    style: kairos.typeScale.caption.copyWith(
                      color: colours.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${alarm.timeLabel} · ${nextRingLabel(alarm, nowLocal)}',
                    style: kairos.typeScale.section.copyWith(
                      color: colours.textPrimary,
                      fontWeight: FontWeight.w700,
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                  Text(
                    alarm.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: kairos.typeScale.caption.copyWith(
                      color: colours.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            DepthSwitch(
              value: alarm.enabled,
              semanticsLabel: 'Toggle next alarm',
              onChanged: (_) =>
                  ref.read(alarmListProvider.notifier).toggle(alarm.id),
            ),
          ],
        ),
      );
    }

    // 4. Next Moment
    if (nextMoment != null) {
      final reading = readMoment(nextMoment!, nowUtc);
      return RaisedCard(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => MomentDetailPage(momentId: nextMoment!.id),
          ),
        ),
        padding: const EdgeInsets.all(Space.lg),
        child: Row(
          children: <Widget>[
            const Kairos3DIcon(
              name: KairosIconName.moments,
              size: 30,
              showTile: true,
              tileSize: 56,
            ),
            const SizedBox(width: Space.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'UP NEXT · MOMENT',
                    style: kairos.typeScale.caption.copyWith(
                      color: colours.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${nextMoment!.title} · ${reading.value} ${reading.unit}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: kairos.typeScale.section.copyWith(
                      color: colours.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    'Tap to inspect countdown',
                    style: kairos.typeScale.caption.copyWith(
                      color: colours.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // 5. Friendly Setup Prompt
    return RaisedCard(
      padding: const EdgeInsets.all(Space.lg),
      child: Row(
        children: <Widget>[
          const Kairos3DIcon(
            name: KairosIconName.alarm,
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
                  'Your day is clear',
                  style: kairos.typeScale.section.copyWith(
                    color: colours.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Set a morning alarm or add a Moment.',
                  style: kairos.typeScale.caption.copyWith(
                    color: colours.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          DepthButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AlarmEditorPage()),
            ),
            label: 'Set',
            height: 44,
            variant: DepthButtonVariant.primary,
          ),
        ],
      ),
    );
  }
}

class _QuickActionsRow extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Row(
      children: <Widget>[
        Expanded(
          child: _QuickActionTile(
            icon: KairosIconName.alarm,
            label: 'New alarm',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const AlarmEditorPage()),
            ),
            onLongPress: () => _showPresets(context, 'Alarm Presets', [
              (
                '06:30 Morning',
                () => ref
                    .read(alarmListProvider.notifier)
                    .add(label: 'Morning', hour: 6, minute: 30),
              ),
              (
                '07:00 Wake up',
                () => ref
                    .read(alarmListProvider.notifier)
                    .add(label: 'Wake up', hour: 7, minute: 0),
              ),
            ]),
          ),
        ),
        const SizedBox(width: Space.xs),
        Expanded(
          child: _QuickActionTile(
            icon: KairosIconName.timer,
            label: '5m timer',
            onTap: () {
              ref.read(timerListProvider.notifier).addPreset(5, startNow: true);
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const TimerPage()),
              );
            },
            onLongPress: () => _showPresets(context, 'Timer Presets', [
              (
                '1 min',
                () {
                  ref
                      .read(timerListProvider.notifier)
                      .addPreset(1, startNow: true);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const TimerPage()),
                  );
                },
              ),
              (
                '10 min',
                () {
                  ref
                      .read(timerListProvider.notifier)
                      .addPreset(10, startNow: true);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const TimerPage()),
                  );
                },
              ),
              (
                '25 min',
                () {
                  ref
                      .read(timerListProvider.notifier)
                      .addPreset(25, startNow: true);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const TimerPage()),
                  );
                },
              ),
            ]),
          ),
        ),
        const SizedBox(width: Space.xs),
        Expanded(
          child: _QuickActionTile(
            icon: KairosIconName.focus,
            label: 'Start focus',
            onTap: () {
              ref.read(focusProvider.notifier).selectDuration(25);
              if (!ref.read(focusProvider).running) {
                ref.read(focusProvider.notifier).toggle();
              }
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const FocusPage()),
              );
            },
            onLongPress: () => _showPresets(context, 'Focus Presets', [
              (
                '15 min Sprint',
                () {
                  ref.read(focusProvider.notifier).selectDuration(15);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const FocusPage()),
                  );
                },
              ),
              (
                '45 min Deep',
                () {
                  ref.read(focusProvider.notifier).selectDuration(45);
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(builder: (_) => const FocusPage()),
                  );
                },
              ),
            ]),
          ),
        ),
        const SizedBox(width: Space.xs),
        Expanded(
          child: _QuickActionTile(
            icon: KairosIconName.moments,
            label: 'New moment',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const MomentEditorPage()),
            ),
          ),
        ),
      ],
    );
  }

  void _showPresets(
    BuildContext context,
    String title,
    List<(String, VoidCallback)> items,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => GlassPanel(
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(RadiusTokens.card),
        ),
        padding: const EdgeInsets.all(Space.lg),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(title, style: KairosTheme.of(ctx).typeScale.title),
            const SizedBox(height: Space.sm),
            for (final item in items)
              ListTile(
                title: Text(item.$1),
                onTap: () {
                  Navigator.of(ctx).pop();
                  item.$2();
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.icon,
    required this.label,
    required this.onTap,
    this.onLongPress,
  });

  final KairosIconName icon;
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    return RaisedCard(
      onTap: onTap,
      onLongPress: onLongPress,
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: Space.sm),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Kairos3DIcon(name: icon, size: 30, active: true),
          const SizedBox(height: 6),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: kairos.typeScale.caption.copyWith(
              color: kairos.colours.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _InstrumentBentoGrid extends StatelessWidget {
  const _InstrumentBentoGrid({
    required this.nowUtc,
    required this.nowLocal,
    required this.nextAlarm,
    required this.runningTimer,
    required this.stopwatch,
    required this.focus,
  });

  final DateTime nowUtc;
  final DateTime nowLocal;
  final (Alarm, DateTime)? nextAlarm;
  final KairosTimerItem? runningTimer;
  final StopwatchState stopwatch;
  final FocusState focus;

  @override
  Widget build(BuildContext context) {
    final tokyo = nowUtc.add(const Duration(hours: 9));
    final london = nowUtc;
    final ny = nowUtc.subtract(const Duration(hours: 5));
    String hm(DateTime d) =>
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

    final alarmSubtitle = nextAlarm != null
        ? 'Next ${nextAlarm!.$1.timeLabel}'
        : 'No alarms';

    final timerSubtitle = runningTimer != null
        ? '${(runningTimer!.currentRemaining(nowUtc) ~/ 60).toString().padLeft(2, '0')}:${(runningTimer!.currentRemaining(nowUtc) % 60).toString().padLeft(2, '0')}'
        : '5 min';

    final swElapsed = stopwatch.elapsedAt(nowUtc);
    final swSubtitle = stopwatch.running || swElapsed > Duration.zero
        ? '${swElapsed.inMinutes.toString().padLeft(2, '0')}:${(swElapsed.inSeconds % 60).toString().padLeft(2, '0')}'
        : 'Not running';

    final focusSubtitle =
        '${focus.completedSessions} done · ${focus.weeklyCounts.where((c) => c > 0).length}d';

    return Column(
      children: <Widget>[
        _BentoTile(
          icon: KairosIconName.worldClock,
          title: 'World clock',
          subtitle: 'TYO ${hm(tokyo)}  ·  LON ${hm(london)}  ·  NYC ${hm(ny)}',
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const WorldClockPage()),
          ),
        ),
        const SizedBox(height: Space.sm),
        Row(
          children: <Widget>[
            Expanded(
              child: _BentoTile(
                icon: KairosIconName.alarm,
                title: 'Alarm',
                subtitle: alarmSubtitle,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const AlarmPage()),
                ),
              ),
            ),
            const SizedBox(width: Space.sm),
            Expanded(
              child: _BentoTile(
                icon: KairosIconName.timer,
                title: 'Timer',
                subtitle: timerSubtitle,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const TimerPage()),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: Space.sm),
        Row(
          children: <Widget>[
            Expanded(
              child: _BentoTile(
                icon: KairosIconName.stopwatch,
                title: 'Stopwatch',
                subtitle: swSubtitle,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const StopwatchPage(),
                  ),
                ),
              ),
            ),
            const SizedBox(width: Space.sm),
            Expanded(
              child: _BentoTile(
                icon: KairosIconName.focus,
                title: 'Focus',
                subtitle: focusSubtitle,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(builder: (_) => const FocusPage()),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _BentoTile extends StatelessWidget {
  const _BentoTile({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final KairosIconName icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    return RaisedCard(
      onTap: onTap,
      padding: const EdgeInsets.all(Space.md),
      child: Row(
        children: <Widget>[
          Kairos3DIcon(name: icon, size: 26, showTile: true, tileSize: 52),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: kairos.typeScale.section.copyWith(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: colours.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: kairos.typeScale.caption.copyWith(
                    color: colours.textSecondary,
                    fontFeatures: const <FontFeature>[
                      FontFeature.tabularFigures(),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TodaySection extends StatelessWidget {
  const _TodaySection({
    required this.nowUtc,
    required this.nowLocal,
    required this.focus,
    required this.upcomingMoments,
  });

  final DateTime nowUtc;
  final DateTime nowLocal;
  final FocusState focus;
  final List<Moment> upcomingMoments;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    const dayLetters = <String>['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    final todayIdx = (nowLocal.weekday - 1).clamp(0, 6);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Weekly Focus Streak Strip with 7 raised dots
        RaisedCard(
          padding: const EdgeInsets.all(Space.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Text(
                    'Weekly Focus',
                    style: kairos.typeScale.body.copyWith(
                      color: colours.textPrimary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '${focus.completedSessions} sessions',
                    style: kairos.typeScale.caption.copyWith(
                      color: colours.accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: Space.sm),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List<Widget>.generate(7, (i) {
                  final active = focus.weeklyCounts[i] > 0;
                  final isToday = i == todayIdx;
                  return Column(
                    children: <Widget>[
                      Container(
                        width: 28,
                        height: 28,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: active
                              ? colours.accent
                              : colours.surfaceElevated,
                          border: Border.all(
                            color: isToday ? colours.accent : colours.border,
                            width: isToday ? 1.8 : 1.0,
                          ),
                          boxShadow: active
                              ? <BoxShadow>[
                                  BoxShadow(
                                    color: colours.accent.withValues(
                                      alpha: 0.3,
                                    ),
                                    blurRadius: 8,
                                    offset: const Offset(0, 3),
                                  ),
                                ]
                              : null,
                        ),
                        child: active
                            ? const Center(
                                child: Icon(
                                  Icons.check,
                                  size: 14,
                                  color: Colors.white,
                                ),
                              )
                            : null,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        dayLetters[i],
                        style: kairos.typeScale.caption.copyWith(
                          fontSize: 11,
                          fontWeight: isToday
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: isToday
                              ? colours.accent
                              : colours.textSecondary,
                        ),
                      ),
                    ],
                  );
                }),
              ),
            ],
          ),
        ),

        const SizedBox(height: Space.md),

        if (upcomingMoments.isEmpty)
          RaisedCard(
            padding: const EdgeInsets.all(Space.lg),
            child: Row(
              children: <Widget>[
                const Kairos3DIcon(
                  name: KairosIconName.moments,
                  size: 26,
                  showTile: true,
                  tileSize: 48,
                ),
                const SizedBox(width: Space.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'No upcoming moments this week',
                        style: kairos.typeScale.body.copyWith(
                          color: colours.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'Add a trip, deadline, or milestone to count down.',
                        style: kairos.typeScale.caption.copyWith(
                          color: colours.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                DepthButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const MomentEditorPage(),
                    ),
                  ),
                  label: 'Add',
                  height: 40,
                  variant: DepthButtonVariant.secondary,
                ),
              ],
            ),
          )
        else
          for (final moment in upcomingMoments.take(3)) ...<Widget>[
            Padding(
              padding: const EdgeInsets.only(bottom: Space.xs),
              child: RaisedCard(
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => MomentDetailPage(momentId: moment.id),
                  ),
                ),
                padding: const EdgeInsets.all(Space.md),
                child: Row(
                  children: <Widget>[
                    const Kairos3DIcon(
                      name: KairosIconName.moments,
                      size: 22,
                      showTile: true,
                      tileSize: 42,
                    ),
                    const SizedBox(width: Space.md),
                    Expanded(
                      child: Text(
                        moment.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: kairos.typeScale.body.copyWith(
                          color: colours.textPrimary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const SizedBox(width: Space.sm),
                    Text(
                      '${readMoment(moment, nowUtc).value} ${readMoment(moment, nowUtc).unit}',
                      style: kairos.typeScale.caption.copyWith(
                        color: colours.accent,
                        fontWeight: FontWeight.w700,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
      ],
    );
  }
}
