import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';

import '../../../features/alarm/presentation/alarm_controller.dart';
import '../../../features/moments/domain/moment_phase.dart';
import '../../../features/moments/presentation/moment_controller.dart';
import '../../../features/settings/presentation/settings_controller.dart';
import 'kairos_widget_canvas.dart';
import 'widget_artwork_renderer.dart';
import 'widget_config.dart';
import 'widget_data_snapshot.dart';

class WidgetSyncService {
  const WidgetSyncService(this._ref);

  final Ref _ref;

  static const String appGroupId = 'group.com.samyukt.kairos';

  static const List<String> widgetProviderClasses = [
    'com.samyukt.kairos.widgets.ClockWidgetProvider',
    'com.samyukt.kairos.widgets.WorldClockWidgetProvider',
    'com.samyukt.kairos.widgets.NextMomentWidgetProvider',
    'com.samyukt.kairos.widgets.ThenMomentWidgetProvider',
    'com.samyukt.kairos.widgets.InteractiveWidgetProvider',
    'com.samyukt.kairos.widgets.ComboWidgetProvider',
  ];

  Future<void> syncConfig(WidgetConfig config, {int? appWidgetId}) async {
    final jsonStr = jsonEncode(config.toJson());
    final id = appWidgetId ?? config.appWidgetId;
    if (id != null) {
      await HomeWidget.saveWidgetData<String>(
        'kairos_widget_config_$id',
        jsonStr,
      );
    } else {
      await HomeWidget.saveWidgetData<String>(
        'kairos_widget_config_global',
        jsonStr,
      );
    }

    await HomeWidget.saveWidgetData<bool>(
      'is_dark',
      config.themeMode == 'dark',
    );
    await HomeWidget.saveWidgetData<String>('accent_hex', config.accentHex);
    await HomeWidget.saveWidgetData<bool>('use_24h', config.use24Hour);
    await HomeWidget.saveWidgetData<bool>('show_seconds', config.showSeconds);
    await HomeWidget.saveWidgetData<String>('font_style', config.fontStyle);

    await _renderCanvas(config, id);

    for (final cls in widgetProviderClasses) {
      try {
        await HomeWidget.updateWidget(
          qualifiedAndroidName: cls,
          name: cls.split('.').last,
        );
      } catch (_) {}
    }
  }

  Future<void> _renderCanvas(WidgetConfig config, int? appWidgetId) async {
    final data = _buildSnapshot(config);
    final size = _sizeFor(config.sizeClass);
    final key = appWidgetId != null
        ? 'kairos_widget_$appWidgetId'
        : 'kairos_widget_global';
    try {
      await HomeWidget.renderFlutterWidget(
        KairosWidgetCanvas(spec: config, data: data, size: size),
        key: key,
        logicalSize: size,
        pixelRatio: 3.0,
      );
      await HomeWidget.saveWidgetData<String>(
        'kairos_widget_bitmap_${appWidgetId ?? 'global'}',
        key,
      );
      await HomeWidget.saveWidgetData<bool>(
        'kairos_widget_render_ok_${appWidgetId ?? 'global'}',
        true,
      );
    } catch (e) {
      // Safe fallback: native shows "Open Kairos"; never crash.
      await HomeWidget.saveWidgetData<bool>(
        'kairos_widget_render_ok_${appWidgetId ?? 'global'}',
        false,
      );
      await HomeWidget.saveWidgetData<String>(
        'kairos_widget_render_error_${appWidgetId ?? 'global'}',
        e.toString(),
      );
    }
  }

  KairosWidgetDataSnapshot _buildSnapshot(WidgetConfig config) {
    final nowUtc = DateTime.now().toUtc();
    final moments = _ref.read(momentListProvider).value ?? const [];
    final alarms = _ref.read(alarmListProvider).value ?? const [];
    final settings = _ref.read(settingsProvider);

    final nextMoments = moments
        .where((m) => phaseAt(m, nowUtc) is! ThenPhase)
        .map(
          (m) =>
              jsonDecode(KairosWidgetDataSnapshot.encodeMoment(m, nowUtc))
                  as Map<String, dynamic>,
        )
        .toList(growable: false);
    final pastMoments = moments
        .where((m) => phaseAt(m, nowUtc) is ThenPhase)
        .map(
          (m) =>
              jsonDecode(KairosWidgetDataSnapshot.encodeMoment(m, nowUtc))
                  as Map<String, dynamic>,
        )
        .toList(growable: false);

    final localNow = DateTime.now();
    final enabledAlarms =
        alarms
            .where((a) => a.enabled && a.nextOccurrence(localNow) != null)
            .toList(growable: false)
          ..sort(
            (a, b) => a
                .nextOccurrence(localNow)!
                .compareTo(b.nextOccurrence(localNow)!),
          );
    final nextAlarm = enabledAlarms.firstOrNull;

    final accentColor = settings.themeMode == ThemeMode.dark
        ? settings.accentPalette.darkColor
        : settings.accentPalette.lightColor;
    final accentHex =
        '#${accentColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';

    return KairosWidgetDataSnapshot(
      generatedAtUtc: nowUtc,
      isDark: config.themeMode == 'dark',
      accentColorHex: config.accentHex.isNotEmpty
          ? config.accentHex
          : accentHex,
      use24HourFormat: config.use24Hour,
      showSeconds: config.showSeconds,
      firstDayMonday: settings.firstDayMonday,
      nextMoments: config.demoData
          ? KairosWidgetDataSnapshot.demo(nowUtc).nextMoments
          : nextMoments,
      pastMoments: pastMoments,
      worldClockCities: const <Map<String, dynamic>>[
        <String, dynamic>{
          'name': 'Mumbai',
          'offset': 330,
          'tz': 'Asia/Kolkata',
        },
        <String, dynamic>{'name': 'London', 'offset': 0, 'tz': 'Europe/London'},
        <String, dynamic>{
          'name': 'New York',
          'offset': -300,
          'tz': 'America/New_York',
        },
        <String, dynamic>{'name': 'Tokyo', 'offset': 540, 'tz': 'Asia/Tokyo'},
      ],
      nextAlarm: nextAlarm != null
          ? jsonDecode(KairosWidgetDataSnapshot.encodeAlarm(nextAlarm))
                as Map<String, dynamic>
          : null,
      focusTodayCount: 0,
      focusStreakDays: 0,
    );
  }

  Size _sizeFor(String sizeClass) => switch (sizeClass) {
    '2x1' => const Size(304, 152),
    '2x2' => const Size(304, 304),
    '4x2' => const Size(304, 152),
    '4x4' => const Size(304, 304),
    _ => const Size(304, 152),
  };

  Future<void> syncAllWidgets({WidgetConfig? config}) async {
    if (config != null) {
      await syncConfig(config);
    }
    final nowUtc = DateTime.now().toUtc();
    final moments = _ref.read(momentListProvider).value ?? const [];
    final alarms = _ref.read(alarmListProvider).value ?? const [];
    final settings = _ref.read(settingsProvider);

    // 1. Filter Next (upcoming) and Then (past) moments. Recurring moments
    // resolve to the occurrence the user is actually counting to.
    final nextMoments =
        moments
            .where((m) => phaseAt(m, nowUtc) is! ThenPhase)
            .toList(growable: false)
          ..sort(
            (a, b) => phaseAt(
              a,
              nowUtc,
            ).instant.compareTo(phaseAt(b, nowUtc).instant),
          );

    final pastMoments =
        moments
            .where((m) => phaseAt(m, nowUtc) is ThenPhase)
            .toList(growable: false)
          ..sort(
            (a, b) => phaseAt(
              b,
              nowUtc,
            ).instant.compareTo(phaseAt(a, nowUtc).instant),
          );

    // 2. Next enabled alarm, soonest first.
    final localNow = DateTime.now();
    final enabledAlarms =
        alarms
            .where((a) => a.enabled && a.nextOccurrence(localNow) != null)
            .toList(growable: false)
          ..sort(
            (a, b) => a
                .nextOccurrence(localNow)!
                .compareTo(b.nextOccurrence(localNow)!),
          );
    final nextAlarm = enabledAlarms.firstOrNull;

    // 3. World clock cities (default curated list)
    const cities = <Map<String, dynamic>>[
      {'name': 'Mumbai', 'offset': 330},
      {'name': 'London', 'offset': 0},
      {'name': 'New York', 'offset': -300},
      {'name': 'Tokyo', 'offset': 540},
    ];

    final isDark = settings.themeMode == ThemeMode.dark;
    final accentColor = isDark
        ? settings.accentPalette.darkColor
        : settings.accentPalette.lightColor;
    final accentHex =
        '#${accentColor.toARGB32().toRadixString(16).padLeft(8, '0').substring(2)}';

    // 4. Save individual top-level keys for native RemoteViews to read instantly
    await HomeWidget.saveWidgetData<bool>('is_dark', isDark);
    await HomeWidget.saveWidgetData<String>('accent_hex', accentHex);
    await HomeWidget.saveWidgetData<bool>('use_24h', settings.use24HourFormat);
    await HomeWidget.saveWidgetData<bool>('show_seconds', settings.showSeconds);

    // World Clock Cities sync
    await HomeWidget.saveWidgetData<String>('world_city_1', 'London');
    await HomeWidget.saveWidgetData<String>('world_tz_1', 'Europe/London');
    await HomeWidget.saveWidgetData<String>('world_city_2', 'New York');
    await HomeWidget.saveWidgetData<String>('world_tz_2', 'America/New_York');
    await HomeWidget.saveWidgetData<String>('world_city_3', 'Tokyo');
    await HomeWidget.saveWidgetData<String>('world_tz_3', 'Asia/Tokyo');

    String formatMomentValue(Duration diff, String unit) {
      switch (unit) {
        case 'continuous':
        case 'live_countdown':
          final d = diff.inDays;
          final h = diff.inHours % 24;
          final m = diff.inMinutes % 60;
          final s = diff.inSeconds % 60;
          if (d > 0) {
            return '${d}d ${h}h ${m}m ${s}s';
          } else if (h > 0) {
            return '${h}h ${m}m ${s}s';
          } else if (m > 0) {
            return '${m}m ${s}s';
          } else {
            return '${s}s';
          }
        case 'seconds':
          return '${diff.inSeconds}s';
        case 'minutes':
          return '${diff.inMinutes}m';
        case 'hours':
          return '${diff.inHours}h';
        case 'weeks':
          final w = diff.inDays / 7.0;
          return '${w.toStringAsFixed(1)}w';
        case 'months_days':
          final m = diff.inDays ~/ 30;
          final d = diff.inDays % 30;
          return m > 0 ? '${m}m ${d}d' : '${d}d';
        case 'percent':
          return '72%';
        case 'days':
        default:
          return '${diff.inDays}d';
      }
    }

    String getUnitLabel(String unit) {
      switch (unit) {
        case 'continuous':
        case 'live_countdown':
          return '';
        case 'seconds':
          return 'seconds';
        case 'minutes':
          return 'mins';
        case 'weeks':
          return 'weeks';
        case 'hours':
          return 'hours';
        case 'percent':
          return 'complete';
        case 'months_days':
          return 'remaining';
        case 'days':
        default:
          return 'days';
      }
    }

    // Check if user picked a specific moment in Widget Studio
    final chosenMoment =
        (config?.selectedMomentId != null &&
            config!.selectedMomentId!.isNotEmpty)
        ? moments.where((m) => m.id == config.selectedMomentId).firstOrNull
        : null;

    final targetNextMoment = chosenMoment ?? nextMoments.firstOrNull;

    if (targetNextMoment != null) {
      final target = targetNextMoment.effectiveTargetUtc(nowUtc);
      final diff = target.difference(nowUtc);
      final absDiff = diff.abs();
      final days = absDiff.inDays;
      final isToday = absDiff.inHours < 24 && target.day == nowUtc.day;
      final unit = (config?.momentUnit != null && config!.momentUnit != 'days')
          ? config.momentUnit
          : targetNextMoment.countingMode.name;
      final formattedVal = formatMomentValue(absDiff, unit);
      final unitLabel = getUnitLabel(unit);

      await HomeWidget.saveWidgetData<String>(
        'next_moment_title',
        targetNextMoment.title,
      );
      await HomeWidget.saveWidgetData<String>(
        'next_moment_subtitle',
        targetNextMoment.subtitle ?? '',
      );
      await HomeWidget.saveWidgetData<int>('next_moment_days', days);
      await HomeWidget.saveWidgetData<String>(
        'next_moment_value',
        formattedVal,
      );
      await HomeWidget.saveWidgetData<String>(
        'next_moment_unit_label',
        unitLabel,
      );
      await HomeWidget.saveWidgetData<int>(
        'next_moment_target_epoch',
        target.millisecondsSinceEpoch,
      );
      await HomeWidget.saveWidgetData<String>(
        'next_moment_counting_mode',
        unit,
      );
      await HomeWidget.saveWidgetData<String>(
        'next_moment_category',
        targetNextMoment.category.name,
      );
      await HomeWidget.saveWidgetData<bool>('next_moment_is_today', isToday);
      await HomeWidget.saveWidgetData<double>('next_moment_progress', 0.72);

      // Render Hero progress ring artwork (e.g. 70% completed toward target)
      try {
        await HomeWidget.renderFlutterWidget(
          WidgetProgressRing(
            progress: 0.72,
            accentColor: accentColor,
            size: 160,
            strokeWidth: 10,
          ),
          key: 'next_moment_ring',
          logicalSize: const Size(160, 160),
          pixelRatio: 3.0,
        );
      } catch (_) {
        // Safe fallback in environments without Flutter render engine
      }
    } else {
      await HomeWidget.saveWidgetData<String>(
        'next_moment_title',
        'Nothing ahead yet',
      );
      await HomeWidget.saveWidgetData<int>('next_moment_days', 0);
      await HomeWidget.saveWidgetData<String>('next_moment_value', '0');
      await HomeWidget.saveWidgetData<String>('next_moment_unit_label', 'days');
      await HomeWidget.saveWidgetData<bool>('next_moment_is_today', false);
      await HomeWidget.saveWidgetData<int>('next_moment_target_epoch', 0);
      await HomeWidget.saveWidgetData<String>(
        'next_moment_counting_mode',
        'days',
      );
    }

    if (pastMoments.isNotEmpty) {
      final p = pastMoments.first;
      final pastTarget = p.effectiveTargetUtc(nowUtc);
      final diff = nowUtc.difference(pastTarget);
      final pastUnit =
          (config?.momentUnit != null && config!.momentUnit != 'days')
          ? config.momentUnit
          : p.countingMode.name;
      final formattedVal = formatMomentValue(diff, pastUnit);
      final unitLabel = getUnitLabel(pastUnit);

      await HomeWidget.saveWidgetData<String>('then_moment_title', p.title);
      await HomeWidget.saveWidgetData<int>('then_moment_days', diff.inDays);
      await HomeWidget.saveWidgetData<String>(
        'then_moment_value',
        formattedVal,
      );
      await HomeWidget.saveWidgetData<String>(
        'then_moment_unit_label',
        unitLabel,
      );
      await HomeWidget.saveWidgetData<int>(
        'then_moment_target_epoch',
        pastTarget.millisecondsSinceEpoch,
      );
      await HomeWidget.saveWidgetData<String>(
        'then_moment_counting_mode',
        pastUnit,
      );
    }

    if (nextAlarm != null) {
      final timeStr =
          '${nextAlarm.hour.toString().padLeft(2, '0')}:${nextAlarm.minute.toString().padLeft(2, '0')}';
      await HomeWidget.saveWidgetData<String>('next_alarm_time', timeStr);
      await HomeWidget.saveWidgetData<String>(
        'next_alarm_label',
        nextAlarm.label,
      );
      await HomeWidget.saveWidgetData<bool>('next_alarm_enabled', true);
    } else {
      await HomeWidget.saveWidgetData<String>('next_alarm_time', '--:--');
      await HomeWidget.saveWidgetData<String>(
        'next_alarm_label',
        'No alarms set',
      );
      await HomeWidget.saveWidgetData<bool>('next_alarm_enabled', false);
    }

    // 5. Render Focus 7-day streak bars
    try {
      await HomeWidget.renderFlutterWidget(
        WidgetStreakBars(
          activeDays: const [true, true, true, true, false, true, true],
          accentColor: accentColor,
        ),
        key: 'focus_streak_bars',
        logicalSize: const Size(140, 32),
        pixelRatio: 3.0,
      );
    } catch (_) {}

    // 6. Render Life Progress concentric rings
    try {
      final dayPct = (nowUtc.hour * 60 + nowUtc.minute) / (24 * 60);
      final weekPct = (nowUtc.weekday) / 7.0;
      final monthPct = (nowUtc.day) / 30.0;
      final yearPct = (nowUtc.month) / 12.0;

      await HomeWidget.renderFlutterWidget(
        WidgetLifeProgressRings(
          dayProgress: dayPct,
          weekProgress: weekPct,
          monthProgress: monthPct,
          yearProgress: yearPct,
          accentColor: accentColor,
          size: 180,
        ),
        key: 'life_progress_rings',
        logicalSize: const Size(180, 180),
        pixelRatio: 3.0,
      );
    } catch (_) {}

    // 7. Save full snapshot JSON payload
    final snapshot = KairosWidgetDataSnapshot(
      generatedAtUtc: nowUtc,
      isDark: isDark,
      accentColorHex: accentHex,
      use24HourFormat: settings.use24HourFormat,
      showSeconds: settings.showSeconds,
      firstDayMonday: settings.firstDayMonday,
      nextMoments: nextMoments
          .map(
            (m) =>
                jsonDecode(KairosWidgetDataSnapshot.encodeMoment(m, nowUtc))
                    as Map<String, dynamic>,
          )
          .toList(),
      pastMoments: pastMoments
          .map(
            (m) =>
                jsonDecode(KairosWidgetDataSnapshot.encodeMoment(m, nowUtc))
                    as Map<String, dynamic>,
          )
          .toList(),
      worldClockCities: cities,
      nextAlarm: nextAlarm != null
          ? jsonDecode(KairosWidgetDataSnapshot.encodeAlarm(nextAlarm))
                as Map<String, dynamic>
          : null,
      focusTodayCount: 3,
      focusStreakDays: 5,
    );

    await HomeWidget.saveWidgetData<String>(
      'kairos_widget_snapshot_json',
      jsonEncode(snapshot.toJson()),
    );

    // 8. Request Android native widget updates across all 6 widget families
    for (final cls in widgetProviderClasses) {
      try {
        await HomeWidget.updateWidget(
          qualifiedAndroidName: cls,
          name: cls.split('.').last,
        );
      } catch (_) {}
    }
  }
}

final widgetSyncServiceProvider = Provider<WidgetSyncService>((ref) {
  return WidgetSyncService(ref);
});
