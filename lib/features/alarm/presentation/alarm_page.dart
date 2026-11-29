import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/radius_tokens.dart';
import '../../../core/design/spacing_tokens.dart';
import '../../../core/theme/theme_extension.dart';
import '../../../core/time/time_service.dart';
import '../../../core/widgets/depth/depth_button.dart';
import '../../../core/widgets/depth/depth_switch.dart';
import '../../../core/widgets/depth/raised_card.dart';
import '../../../core/widgets/kairos_3d_icon.dart';
import '../../../core/widgets/kairos_scaffold.dart';
import '../domain/alarm.dart';
import 'alarm_controller.dart';
import 'alarm_editor_page.dart';
import 'alarm_reliability_page.dart';

/// Alarm instrument: Next-alarm hero, reliability banner, readable cards with
/// DepthSwitch, swipe-to-delete with Undo, and a centred Add Alarm FAB.
class AlarmPage extends ConsumerWidget {
  const AlarmPage({super.key, this.clock = const SystemClock()});

  final Clock clock;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final alarms = ref.watch(alarmListProvider);
    final reliability = ref.watch(alarmReliabilityProvider).value;
    final nowLocal = clock.nowUtc().toLocal();
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;

    return KairosScaffold(
      title: 'Alarm',
      showBackButton: true,
      actions: <Widget>[
        DepthButton(
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => const AlarmReliabilityPage(),
            ),
          ),
          variant: DepthButtonVariant.icon,
          semanticsLabel: 'Alarm reliability check',
          icon: const Kairos3DIcon(name: KairosIconName.shield, size: 20),
        ),
      ],
      floatingActionButton: DepthButton(
        onPressed: () {
          HapticFeedback.lightImpact();
          Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const AlarmEditorPage()),
          );
        },
        label: 'Add Alarm',
        width: 196,
        variant: DepthButtonVariant.fab,
        icon: const Kairos3DIcon(
          name: KairosIconName.add,
          size: 20,
          tint: Colors.white,
        ),
      ),
      body: alarms.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) =>
            Center(child: Text('Could not load alarms: $error')),
        data: (items) {
          if (items.isEmpty) {
            return ListView(
              padding: const EdgeInsets.fromLTRB(0, Space.lg, 0, 110),
              children: <Widget>[
                if (reliability != null && !reliability.allHealthy) ...<Widget>[
                  _ReliabilityWarningBanner(
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AlarmReliabilityPage(),
                      ),
                    ),
                  ),
                  const SizedBox(height: Space.md),
                ],
                RaisedCard(
                  padding: const EdgeInsets.all(Space.xl),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Kairos3DIcon(
                        name: KairosIconName.alarm,
                        size: 32,
                        showTile: true,
                        tileSize: 60,
                      ),
                      const SizedBox(height: Space.lg),
                      Text(
                        'No alarms yet',
                        style: kairos.typeScale.title.copyWith(
                          color: colours.textPrimary,
                        ),
                      ),
                      const SizedBox(height: Space.xs),
                      Text(
                        'An alarm is a calm promise the phone keeps for your morning.',
                        style: kairos.typeScale.body.copyWith(
                          color: colours.textSecondary,
                        ),
                      ),
                      const SizedBox(height: Space.lg),
                      DepthButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const AlarmEditorPage(),
                          ),
                        ),
                        label: 'Add an alarm',
                        variant: DepthButtonVariant.primary,
                      ),
                    ],
                  ),
                ),
              ],
            );
          }

          final nextAlarm = _findNextAlarm(items, nowLocal);

          return ListView(
            padding: const EdgeInsets.fromLTRB(0, Space.md, 0, 112),
            children: <Widget>[
              if (reliability != null && !reliability.allHealthy) ...<Widget>[
                _ReliabilityWarningBanner(
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const AlarmReliabilityPage(),
                    ),
                  ),
                ),
                const SizedBox(height: Space.md),
              ],
              if (nextAlarm != null) ...<Widget>[
                _NextAlarmHero(
                  alarm: nextAlarm.$1,
                  nextAt: nextAlarm.$2,
                  nowLocal: nowLocal,
                ),
                const SizedBox(height: Space.lg),
              ],
              for (var i = 0; i < items.length; i++) ...<Widget>[
                if (i > 0) const SizedBox(height: Space.sm),
                _DismissibleAlarmCard(
                  alarm: items[i],
                  nowLocal: nowLocal,
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AlarmEditorPage(alarm: items[i]),
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  (Alarm, DateTime)? _findNextAlarm(List<Alarm> items, DateTime nowLocal) {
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

class _ReliabilityWarningBanner extends StatelessWidget {
  const _ReliabilityWarningBanner({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    return RaisedCard(
      onTap: onTap,
      isSelected: true,
      padding: const EdgeInsets.all(Space.md),
      child: Row(
        children: <Widget>[
          const Kairos3DIcon(
            name: KairosIconName.shield,
            size: 22,
            showTile: true,
            tileSize: 42,
          ),
          const SizedBox(width: Space.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Check alarm permissions',
                  style: kairos.typeScale.body.copyWith(
                    color: colours.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Tap to make sure alarms ring when the app is closed.',
                  style: kairos.typeScale.caption.copyWith(
                    color: colours.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right, color: colours.accent),
        ],
      ),
    );
  }
}

class _NextAlarmHero extends StatelessWidget {
  const _NextAlarmHero({
    required this.alarm,
    required this.nextAt,
    required this.nowLocal,
  });

  final Alarm alarm;
  final DateTime nextAt;
  final DateTime nowLocal;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final hh = nextAt.hour.toString().padLeft(2, '0');
    final mm = nextAt.minute.toString().padLeft(2, '0');
    final today = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    final targetDay = DateTime(nextAt.year, nextAt.month, nextAt.day);
    final diff = targetDay.difference(today).inDays;
    final dayText = diff == 0
        ? 'Today'
        : (diff == 1 ? 'Tomorrow' : alarm.repeatSummary(nowLocal));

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
                  'NEXT ALARM',
                  style: kairos.typeScale.caption.copyWith(
                    color: colours.accent,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.0,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${nextRingLabel(alarm, nowLocal)} · $dayText $hh:$mm',
                  style: kairos.typeScale.section.copyWith(
                    color: colours.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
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
        ],
      ),
    );
  }
}

class _DismissibleAlarmCard extends ConsumerWidget {
  const _DismissibleAlarmCard({
    required this.alarm,
    required this.nowLocal,
    required this.onTap,
  });

  final Alarm alarm;
  final DateTime nowLocal;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final isSnoozed = alarm.isSnoozedAt(nowLocal.toUtc());
    final active = alarm.enabled || isSnoozed;

    return Dismissible(
      key: ValueKey<String>(alarm.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: Space.xl),
        decoration: BoxDecoration(
          color: colours.danger.withValues(alpha: 0.16),
          borderRadius: RadiusTokens.cardRadius,
        ),
        child: const Kairos3DIcon(name: KairosIconName.delete, size: 24),
      ),
      onDismissed: (_) {
        final removed = alarm;
        final notifier = ref.read(alarmListProvider.notifier);
        notifier.remove(removed.id);
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Deleted "${removed.label}"'),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () => notifier.restore(removed),
              ),
            ),
          );
      },
      child: RaisedCard(
        isSelected: active,
        onTap: onTap,
        padding: const EdgeInsets.all(Space.lg),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    alarm.timeLabel,
                    style: kairos.typeScale.title.copyWith(
                      fontSize: 34,
                      fontWeight: FontWeight.w600,
                      color: active
                          ? colours.textPrimary
                          : colours.textSecondary.withValues(alpha: 0.68),
                      fontFeatures: const <FontFeature>[
                        FontFeature.tabularFigures(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    alarm.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: kairos.typeScale.section.copyWith(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: active
                          ? colours.textPrimary
                          : colours.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    <String>[
                      alarm.repeatSummary(nowLocal),
                      if (alarm.wakeWindowMinutes > 0)
                        '${alarm.wakeWindowMinutes}m window',
                      if (alarm.skipNext) 'next skipped',
                    ].join(' · '),
                    style: kairos.typeScale.caption.copyWith(
                      color: colours.textSecondary,
                    ),
                  ),
                  if (active) ...<Widget>[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: colours.accent.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(RadiusTokens.pill),
                      ),
                      child: Text(
                        nextRingLabel(alarm, nowLocal),
                        style: kairos.typeScale.caption.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: colours.accent,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            DepthSwitch(
              value: alarm.enabled,
              semanticsLabel: 'Toggle ${alarm.label}',
              onChanged: (_) =>
                  ref.read(alarmListProvider.notifier).toggle(alarm.id),
            ),
          ],
        ),
      ),
    );
  }
}
