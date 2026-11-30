import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'widget_config.dart';
import 'widget_data_snapshot.dart';

/// One shared render path for Studio preview and Android home-screen bitmap.
class KairosWidgetCanvas extends StatelessWidget {
  const KairosWidgetCanvas({
    super.key,
    required this.spec,
    required this.data,
    required this.size,
    this.showSecondsOverlayNote = false,
  });

  final WidgetSpec spec;
  final KairosWidgetDataSnapshot data;
  final Size size;
  final bool showSecondsOverlayNote;

  static const List<String> _weekdays = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];
  static const List<String> _weekdaysFull = <String>[
    'Monday',
    'Tuesday',
    'Wednesday',
    'Thursday',
    'Friday',
    'Saturday',
    'Sunday',
  ];
  static const List<String> _months = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  static const List<String> _monthsFull = <String>[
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

  @override
  Widget build(BuildContext context) {
    final effectiveData = spec.demoData
        ? KairosWidgetDataSnapshot.demo(DateTime.now().toUtc())
        : data;
    final now = effectiveData.generatedAtUtc.toUtc();
    final local = now.toLocal();
    final colours = _colours();
    final accent = _parseColour(spec.accentHex, colours.accent);
    final textPrimary = _parseColour(spec.textColor, colours.textPrimary);
    final textSecondary = _parseColour(
      spec.textSecondaryColor,
      colours.textSecondary,
    );
    final bg = _parseColour(spec.backgroundColor, colours.background);
    final scale = spec.scaleFactor.clamp(0.6, 1.6);
    final elementScale = spec.elementScale.clamp(0.6, 1.6);
    final padding = spec.padding.clamp(0.0, 40.0);
    final radius = spec.cornerRadius.clamp(0.0, 40.0);
    final opacity = spec.backgroundOpacity.clamp(0.0, 1.0);
    final fontFamily = _fontFamily(spec.fontStyle);
    final textCase = spec.textCase;

    Widget styledText(
      String text,
      double fontSize, {
      Color? color,
      FontWeight? weight,
      String? element,
      TextAlign? align,
    }) {
      final el = element ?? 'text';
      final elStyle = (spec.elementStyles[el] as Map?)?.cast<String, dynamic>();
      final elColor = elStyle?['color']?.toString();
      final elWeight = (elStyle?['weight'] as num?)?.toInt();
      final elSize = (elStyle?['size'] as num?)?.toDouble();
      return Text(
        _caseText(text, elStyle?['textCase']?.toString() ?? textCase),
        maxLines: (elStyle?['maxLines'] as int?) ?? 2,
        overflow: TextOverflow.ellipsis,
        textAlign: align ?? _textAlign(spec.alignment),
        style: TextStyle(
          fontFamily: elStyle?['fontFamily']?.toString() ?? fontFamily,
          fontSize: (fontSize * scale * elementScale * (elSize ?? 1.0)).clamp(
            4.0,
            200.0,
          ),
          fontWeight:
              _weight(elWeight ?? spec.fontWeight) ?? weight ?? FontWeight.w500,
          color: elColor != null ? _parseColour(elColor, textPrimary) : color,
          fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
          height: 1.05,
        ),
      );
    }

    final child = _buildType(
      context,
      effectiveData,
      local,
      accent,
      textPrimary,
      textSecondary,
      styledText,
    );

    return RepaintBoundary(
      child: SizedBox(
        width: size.width,
        height: size.height,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(radius),
          child: DecoratedBox(
            decoration: _background(bg, accent, opacity, radius, spec),
            child: Padding(
              padding: EdgeInsets.all(padding),
              child: Stack(
                children: <Widget>[
                  Positioned.fill(child: child),
                  if (showSecondsOverlayNote && spec.showSeconds)
                    Positioned(
                      left: padding,
                      bottom: padding / 2,
                      child: _note(
                        'Updates every minute',
                        textSecondary,
                        fontFamily,
                      ),
                    ),
                  if (spec.showSeconds && spec.secondsStyle == 'native_seconds')
                    _note('Updates every minute', textSecondary, fontFamily),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildType(
    BuildContext context,
    KairosWidgetDataSnapshot data,
    DateTime local,
    Color accent,
    Color textPrimary,
    Color textSecondary,
    Widget Function(
      String text,
      double fontSize, {
      Color? color,
      FontWeight? weight,
      String? element,
      TextAlign? align,
    })
    text,
  ) {
    switch (spec.type) {
      case 'next_moment':
      case 'nextMoment':
      case 'moment':
        return _moment(
          data,
          accent,
          textPrimary,
          textSecondary,
          text,
          past: false,
        );
      case 'then_moment':
      case 'thenMoment':
      case 'memory':
      case 'life_progress':
      case 'lifeProgress':
        if (spec.type == 'life_progress' || spec.type == 'lifeProgress') {
          return _lifeProgress(local, accent, textPrimary, textSecondary, text);
        }
        return _moment(
          data,
          accent,
          textPrimary,
          textSecondary,
          text,
          past: true,
        );
      case 'world_clock':
      case 'worldClock':
        return _worldClock(
          data,
          local,
          accent,
          textPrimary,
          textSecondary,
          text,
        );
      case 'alarm':
        return _alarm(data, accent, textPrimary, textSecondary, text);
      case 'timer':
        return _simpleInfo(
          'Timer',
          data.nextAlarm?['label']?.toString() ?? 'No timer',
          accent,
          textPrimary,
          textSecondary,
          text,
        );
      case 'focus':
        return _focus(data, accent, textPrimary, textSecondary, text);
      case 'today':
        return _today(local, data, accent, textPrimary, textSecondary, text);
      case 'dashboard':
      case 'combo':
        return _dashboard(
          data,
          local,
          accent,
          textPrimary,
          textSecondary,
          text,
        );
      case 'clock':
      default:
        return _clock(local, accent, textPrimary, textSecondary, text);
    }
  }

  Widget _clock(
    DateTime local,
    Color accent,
    Color textPrimary,
    Color textSecondary,
    Widget Function(
      String,
      double, {
      Color? color,
      FontWeight? weight,
      String? element,
      TextAlign? align,
    })
    text,
  ) {
    final hour24 = local.hour;
    final hour12raw = hour24 == 0 ? 12 : (hour24 > 12 ? hour24 - 12 : hour24);
    final hour = spec.use24Hour ? hour24 : hour12raw;
    final hourStr = _leading(hour);
    final minuteStr = local.minute.toString().padLeft(2, '0');
    final secondStr = local.second.toString().padLeft(2, '0');
    final period = spec.showAmPm && !spec.use24Hour
        ? (hour24 >= 12 ? 'PM' : 'AM')
        : '';
    final sep = switch (spec.timeSeparator) {
      'dot' => '.',
      'dash' => '-',
      'space' => ' ',
      'none' => '',
      _ => ':',
    };
    final timeStr = spec.customFormat.trim().isNotEmpty
        ? _applyCustomFormat(spec.customFormat, local)
        : _composeTime(hourStr, minuteStr, secondStr, sep, period);
    final dateStr = _dateString(local);
    final datePart = spec.showDate ? _joinDate(local, dateStr) : '';

    if (spec.timeLayout == 'words') {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: _crossAxis(spec.alignment),
        children: <Widget>[
          text(_wordsTime(local), 20, color: textSecondary, element: 'words'),
          text(
            hour12raw.toString().toUpperCase(),
            42,
            color: accent,
            element: 'hours',
            weight: FontWeight.w800,
          ),
          if (spec.showDate && datePart.isNotEmpty)
            text(datePart, 11, color: textSecondary, element: 'date'),
        ],
      );
    }

    final timeWidget = text(
      timeStr,
      spec.timeLayout == 'split' ? 34 : 50,
      color: textPrimary,
      element: 'time',
    );

    if (spec.timeLayout == 'stacked' || spec.timeLayout == 'vertical') {
      return Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: _crossAxis(spec.alignment),
        children: <Widget>[
          if (spec.showHours)
            text(
              hourStr,
              48,
              color: textPrimary,
              element: 'hours',
              weight: FontWeight.w600,
            ),
          if (spec.showMinutes)
            text(
              minuteStr,
              48,
              color: accent,
              element: 'minutes',
              weight: FontWeight.w600,
            ),
          if (spec.showSeconds)
            text(secondStr, 24, color: accent, element: 'seconds'),
          if (period.isNotEmpty)
            text(period, 12, color: textSecondary, element: 'ampm'),
          if (spec.showDate && datePart.isNotEmpty)
            text(
              datePart,
              10,
              color: textSecondary,
              element: 'date',
              weight: FontWeight.w600,
            ),
        ],
      );
    }

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: _crossAxis(spec.alignment),
      children: <Widget>[
        Row(
          mainAxisAlignment: _mainAxis(spec.alignment),
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Flexible(child: timeWidget),
            if (period.isNotEmpty) ...<Widget>[
              const SizedBox(width: 4),
              text(period, 12, color: textSecondary, element: 'ampm'),
            ],
          ],
        ),
        if (spec.showDate && datePart.isNotEmpty) ...<Widget>[
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: _mainAxis(spec.alignment),
            children: <Widget>[
              Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                  color: accent,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: text(
                  datePart,
                  12,
                  color: textSecondary,
                  element: 'date',
                  weight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ],
    );
  }

  String _composeTime(String h, String m, String s, String sep, String period) {
    final parts = <String>[];
    if (spec.showHours) parts.add(h);
    if (spec.showMinutes) parts.add(m);
    if (spec.showSeconds) parts.add(s);
    var t = parts.join(sep);
    if (period.isNotEmpty) t = '$t $period';
    return t;
  }

  String _dateString(DateTime local) {
    final wd = spec.showDayName ? _weekdays[local.weekday - 1] : '';
    final mon = spec.showMonth ? _months[local.month - 1] : '';
    final day = local.day.toString();
    final year = spec.showYear ? local.year.toString() : '';
    return <String>[wd, day, mon, year].where((s) => s.isNotEmpty).join(' ');
  }

  String _joinDate(DateTime local, String dateStr) {
    final wd = spec.showDayName ? '${_weekdays[local.weekday - 1]}, ' : '';
    final day = local.day.toString();
    final mon = spec.showMonth ? ' ${_months[local.month - 1]}' : '';
    final year = spec.showYear ? ' ${local.year}' : '';
    final week = spec.showWeekNumber ? ' W${_isoWeek(local)}' : '';
    final base = '$wd$day$mon$year$week';
    return base.trim().isEmpty ? dateStr : base.trim();
  }

  Widget _moment(
    KairosWidgetDataSnapshot data,
    Color accent,
    Color textPrimary,
    Color textSecondary,
    Widget Function(
      String,
      double, {
      Color? color,
      FontWeight? weight,
      String? element,
      TextAlign? align,
    })
    text, {
    required bool past,
  }) {
    final list = past ? data.pastMoments : data.nextMoments;
    final chosen = list.isEmpty ? null : list.first;
    if (chosen == null) {
      return Center(
        child: text(
          past ? 'No memories yet' : 'Nothing ahead yet',
          14,
          color: textSecondary,
          element: 'empty',
        ),
      );
    }
    final title = chosen['title']?.toString() ?? 'Moment';
    final category = chosen['category']?.toString() ?? '';
    final target =
        DateTime.tryParse(chosen['targetUtc']?.toString() ?? '')?.toUtc() ??
        data.generatedAtUtc.toUtc();
    final diff = past
        ? data.generatedAtUtc.toUtc().difference(target)
        : target.difference(data.generatedAtUtc.toUtc());
    final value = _formatMoment(diff, spec.momentUnit);
    final progress = ((chosen['days'] as num?)?.toDouble() ?? 0.0).clamp(
      0.0,
      1.0,
    );
    final unitLabel = _momentUnitLabel(spec.momentUnit);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (spec.showMomentCategory && category.isNotEmpty)
          text(
            category.toUpperCase(),
            10,
            color: accent,
            element: 'category',
            weight: FontWeight.w700,
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: <Widget>[
            Flexible(
              child: text(
                value,
                44,
                color: textPrimary,
                element: 'value',
                weight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 4),
            text(unitLabel, 13, color: textSecondary, element: 'unit'),
          ],
        ),
        if (spec.showMomentTitle)
          text(title, 15, color: textPrimary, element: 'title'),
        if (spec.showMomentDate)
          text(
            _formatDate(target.toLocal()),
            11,
            color: textSecondary,
            element: 'date',
          ),
        if (spec.showMomentNote &&
            (chosen['subtitle']?.toString().isNotEmpty ?? false))
          text(
            chosen['subtitle'].toString(),
            10,
            color: textSecondary,
            element: 'note',
          ),
        if (spec.showMomentProgress)
          _progress(spec.momentVisual, progress, accent, 8.0),
      ],
    );
  }

  Widget _progress(
    String visual,
    double progress,
    Color accent,
    double height,
  ) {
    if (visual == 'dots') {
      return Row(
        children: List<Widget>.generate(
          8,
          (i) => Container(
            width: 6,
            height: 6,
            margin: const EdgeInsets.only(right: 4),
            decoration: BoxDecoration(
              color: i / 8 <= progress
                  ? accent
                  : accent.withValues(alpha: 0.18),
              shape: BoxShape.circle,
            ),
          ),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: LinearProgressIndicator(
        value: progress.clamp(0.0, 1.0),
        minHeight: height,
        backgroundColor: accent.withValues(alpha: 0.18),
        valueColor: AlwaysStoppedAnimation<Color>(accent),
      ),
    );
  }

  Widget _worldClock(
    KairosWidgetDataSnapshot data,
    DateTime local,
    Color accent,
    Color textPrimary,
    Color textSecondary,
    Widget Function(
      String,
      double, {
      Color? color,
      FontWeight? weight,
      String? element,
      TextAlign? align,
    })
    text,
  ) {
    final cities = data.worldClockCities.isEmpty
        ? const <Map<String, dynamic>>[]
        : data.worldClockCities;
    final maxCities = switch (spec.sizeClass) {
      '2x1' => 2,
      '4x2' => 4,
      '4x4' => 6,
      _ => 4,
    };
    final items = cities.take(maxCities).toList(growable: false);
    if (items.isEmpty)
      return Center(
        child: text('Add a city', 14, color: textSecondary, element: 'empty'),
      );
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: items.map((c) {
        final offset =
            (c['offset'] as num?)?.toInt() ??
            (c['utcOffsetMinutes'] as num?)?.toInt() ??
            0;
        final t = local.toUtc().add(Duration(minutes: offset));
        final name = c['name']?.toString() ?? c['city']?.toString() ?? 'City';
        final hh = t.hour.toString().padLeft(2, '0');
        final mm = t.minute.toString().padLeft(2, '0');
        final isDay = t.hour >= 6 && t.hour < 18;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: <Widget>[
              Icon(
                isDay ? Icons.wb_sunny : Icons.nights_stay,
                size: 12,
                color: accent,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: text(name, 11, color: textSecondary, element: 'city'),
              ),
              text(
                '$hh:$mm',
                16,
                color: textPrimary,
                element: 'time',
                weight: FontWeight.w600,
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _alarm(
    KairosWidgetDataSnapshot data,
    Color accent,
    Color textPrimary,
    Color textSecondary,
    Widget Function(
      String,
      double, {
      Color? color,
      FontWeight? weight,
      String? element,
      TextAlign? align,
    })
    text,
  ) {
    final a = data.nextAlarm;
    final time = a == null
        ? '--:--'
        : '${(a['hour'] ?? 0).toString().padLeft(2, '0')}:${(a['minute'] ?? 0).toString().padLeft(2, '0')}';
    final label = a?['label']?.toString() ?? 'No alarms set';
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        text(
          'NEXT ALARM',
          10,
          color: accent,
          element: 'category',
          weight: FontWeight.w700,
        ),
        text(time, 28, color: textPrimary, element: 'time'),
        text(label, 11, color: textSecondary, element: 'label'),
      ],
    );
  }

  Widget _focus(
    KairosWidgetDataSnapshot data,
    Color accent,
    Color textPrimary,
    Color textSecondary,
    Widget Function(
      String,
      double, {
      Color? color,
      FontWeight? weight,
      String? element,
      TextAlign? align,
    })
    text,
  ) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        text(
          'Focus',
          10,
          color: accent,
          element: 'category',
          weight: FontWeight.w700,
        ),
        text(
          '${data.focusTodayCount}',
          42,
          color: textPrimary,
          element: 'value',
          weight: FontWeight.w600,
        ),
        text(
          'today · ${data.focusStreakDays} day streak',
          11,
          color: textSecondary,
          element: 'label',
        ),
      ],
    );
  }

  Widget _today(
    DateTime local,
    KairosWidgetDataSnapshot data,
    Color accent,
    Color textPrimary,
    Color textSecondary,
    Widget Function(
      String,
      double, {
      Color? color,
      FontWeight? weight,
      String? element,
      TextAlign? align,
    })
    text,
  ) {
    final date =
        '${_weekdaysFull[local.weekday - 1]}, ${local.day} ${_monthsFull[local.month - 1]}';
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        text(
          date,
          14,
          color: textPrimary,
          element: 'date',
          weight: FontWeight.w700,
        ),
        const SizedBox(height: 6),
        text(
          '${data.nextMoments.length} upcoming · ${data.pastMoments.length} memories',
          11,
          color: textSecondary,
          element: 'summary',
        ),
      ],
    );
  }

  Widget _dashboard(
    KairosWidgetDataSnapshot data,
    DateTime local,
    Color accent,
    Color textPrimary,
    Color textSecondary,
    Widget Function(
      String,
      double, {
      Color? color,
      FontWeight? weight,
      String? element,
      TextAlign? align,
    })
    text,
  ) {
    final time =
        '${local.hour.toString().padLeft(2, '0')}:${local.minute.toString().padLeft(2, '0')}';
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        text(
          time,
          34,
          color: textPrimary,
          element: 'time',
          weight: FontWeight.w500,
        ),
        text(
          _joinDate(local, _dateString(local)),
          10,
          color: textSecondary,
          element: 'date',
          weight: FontWeight.w600,
        ),
        const SizedBox(height: 8),
        text(
          data.nextMoments.isEmpty
              ? 'No upcoming moments'
              : data.nextMoments.first['title']?.toString() ?? 'Moment',
          11,
          color: accent,
          element: 'moment',
        ),
      ],
    );
  }

  Widget _lifeProgress(
    DateTime local,
    Color accent,
    Color textPrimary,
    Color textSecondary,
    Widget Function(
      String,
      double, {
      Color? color,
      FontWeight? weight,
      String? element,
      TextAlign? align,
    })
    text,
  ) {
    final dayPct = (local.hour * 60 + local.minute) / (24 * 60);
    final weekPct = local.weekday / 7.0;
    final monthPct = local.day / 30.0;
    final yearPct = local.month / 12.0;
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        text(
          'Life progress',
          10,
          color: accent,
          element: 'category',
          weight: FontWeight.w700,
        ),
        const SizedBox(height: 6),
        _progress('bar', dayPct, accent, 6),
        const SizedBox(height: 4),
        _progress('bar', weekPct, accent, 6),
        const SizedBox(height: 4),
        _progress('bar', monthPct.clamp(0.0, 1.0), accent, 6),
        const SizedBox(height: 4),
        _progress('bar', yearPct, accent, 6),
      ],
    );
  }

  Widget _simpleInfo(
    String label,
    String value,
    Color accent,
    Color textPrimary,
    Color textSecondary,
    Widget Function(
      String,
      double, {
      Color? color,
      FontWeight? weight,
      String? element,
      TextAlign? align,
    })
    text,
  ) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        text(
          label,
          10,
          color: accent,
          element: 'category',
          weight: FontWeight.w700,
        ),
        text(value, 24, color: textPrimary, element: 'value'),
      ],
    );
  }

  Widget _note(String s, Color color, String fontFamily) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        s,
        style: TextStyle(fontSize: 8, color: color, fontFamily: fontFamily),
      ),
    );
  }

  BoxDecoration _background(
    Color bg,
    Color accent,
    double opacity,
    double radius,
    WidgetSpec spec,
  ) {
    Color solid = bg.withValues(alpha: opacity);
    Gradient? gradient;
    switch (spec.backgroundType) {
      case 'gradient':
        final angle = spec.backgroundGradientAngle * math.pi / 180.0;
        gradient = LinearGradient(
          begin: Alignment(-math.cos(angle), -math.sin(angle)),
          end: Alignment(math.cos(angle), math.sin(angle)),
          colors: <Color>[
            bg.withValues(alpha: opacity),
            Color.alphaBlend(
              accent.withValues(alpha: 0.25 * opacity),
              bg,
            ).withValues(alpha: opacity),
          ],
        );
        solid = Colors.transparent;
        break;
      case 'transparent':
        solid = Colors.transparent;
        break;
      case 'glass':
        solid = Colors.white.withValues(alpha: 0.18 * opacity);
        gradient = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: <Color>[
            Colors.white.withValues(alpha: 0.25 * opacity),
            Colors.white.withValues(alpha: 0.08 * opacity),
          ],
        );
        break;
      case 'dark_ink':
        solid = const Color(0xFF141210).withValues(alpha: opacity);
        break;
      case 'terracotta':
        solid = const Color(0xFFC85A32).withValues(alpha: opacity);
        break;
      case 'photo':
        solid = Colors.black.withValues(
          alpha: 1.0 - spec.photoScrim.clamp(0.0, 1.0),
        );
        break;
      default:
        break;
    }
    return BoxDecoration(
      color: gradient == null ? solid : null,
      gradient: gradient,
      borderRadius: BorderRadius.circular(radius),
      border: spec.borderEnabled
          ? Border.all(
              color: accent.withValues(alpha: 0.35),
              width: spec.borderWidthDp.clamp(0.0, 4.0),
            )
          : null,
      image:
          spec.backgroundType == 'photo' &&
              spec.photoPath != null &&
              spec.photoPath!.isNotEmpty
          ? DecorationImage(
              image: FileImage(File(spec.photoPath!)),
              fit: BoxFit.cover,
              colorFilter: ColorFilter.mode(
                Colors.black.withValues(alpha: spec.photoScrim.clamp(0.0, 1.0)),
                BlendMode.darken,
              ),
            )
          : null,
    );
  }

  _Colours _colours() {
    final dark =
        spec.themeMode == 'dark' ||
        (spec.themeMode == 'system' &&
            WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.dark);
    if (dark) {
      return const _Colours(
        Color(0xFF0F0D0B),
        Color(0xFFF4EFE8),
        Color(0xFF9E968D),
        Color(0xFF141210),
        Color(0xFFE8895A),
      );
    }
    return const _Colours(
      Color(0xFFFAF7F2),
      Color(0xFF14120E),
      Color(0xFF68625B),
      Color(0xFFFFFFFF),
      Color(0xFFA9552B),
    );
  }

  static Color _parseColour(String hex, Color fallback) {
    try {
      var s = hex.trim();
      if (s.startsWith('#')) s = s.substring(1);
      if (s.length == 6) s = 'FF$s';
      if (s.length == 8) return Color(int.parse(s, radix: 16));
      return fallback;
    } catch (_) {
      return fallback;
    }
  }

  static String _fontFamily(String style) => switch (style.toLowerCase()) {
    'serif' => 'serif',
    'mono' || 'monospace' => 'monospace',
    'rounded' => 'sans-serif-rounded',
    'display' => 'sans-serif',
    'modern' => 'sans-serif',
    _ => 'sans-serif',
  };

  static FontWeight? _weight(int w) =>
      FontWeight.values[((w.clamp(100, 900) - 100) / 100).round().clamp(
        0,
        FontWeight.values.length - 1,
      )];

  static TextAlign _textAlign(String a) => switch (a) {
    'left' || 'start' => TextAlign.left,
    'right' || 'end' => TextAlign.right,
    _ => TextAlign.center,
  };

  static CrossAxisAlignment _crossAxis(String a) => switch (a) {
    'left' || 'start' => CrossAxisAlignment.start,
    'right' || 'end' => CrossAxisAlignment.end,
    _ => CrossAxisAlignment.center,
  };

  static MainAxisAlignment _mainAxis(String a) => switch (a) {
    'left' || 'start' => MainAxisAlignment.start,
    'right' || 'end' => MainAxisAlignment.end,
    _ => MainAxisAlignment.center,
  };

  static String _caseText(String s, String mode) => switch (mode) {
    'upper' || 'uppercase' => s.toUpperCase(),
    'lower' || 'lowercase' => s.toLowerCase(),
    'title' => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1),
    _ => s,
  };

  String _leading(int h) =>
      spec.leadingZero ? h.toString().padLeft(2, '0') : h.toString();

  static int _isoWeek(DateTime d) {
    final week =
        (d.difference(DateTime(d.year, 1, 1)).inDays +
            DateTime(d.year, 1, 1).weekday +
            6) ~/
        7;
    return week.clamp(1, 53);
  }

  static String _formatDate(DateTime d) =>
      '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]} ${d.year}';

  static String _formatMoment(Duration diff, String unit) {
    final abs = diff.abs();
    return switch (unit) {
      'hours' => '${abs.inHours}',
      'weeks' => (abs.inDays / 7.0).toStringAsFixed(1),
      'dd_hh_mm_ss' || 'DD:HH:MM:SS' =>
        '${abs.inDays.toString().padLeft(2, '0')}:${(abs.inHours % 24).toString().padLeft(2, '0')}:${(abs.inMinutes % 60).toString().padLeft(2, '0')}:${(abs.inSeconds % 60).toString().padLeft(2, '0')}',
      'ymd' || 'y/m/d' =>
        '${abs.inDays ~/ 365}y ${(abs.inDays % 365) ~/ 30}m ${abs.inDays % 30}d',
      'days' => '${abs.inDays}',
      _ => '${abs.inDays}',
    };
  }

  static String _momentUnitLabel(String unit) => switch (unit) {
    'hours' => 'hours',
    'weeks' => 'weeks',
    'dd_hh_mm_ss' || 'DD:HH:MM:SS' => '',
    'ymd' || 'y/m/d' => 'left',
    _ => 'days',
  };

  static String _wordsTime(DateTime local) {
    const words = <int, String>{
      0: 'midnight',
      1: 'one',
      2: 'two',
      3: 'three',
      4: 'four',
      5: 'five',
      6: 'six',
      7: 'seven',
      8: 'eight',
      9: 'nine',
      10: 'ten',
      11: 'eleven',
      12: 'noon',
      13: 'one',
      14: 'two',
      15: 'three',
      16: 'four',
      17: 'five',
      18: 'six',
      19: 'seven',
      20: 'eight',
      21: 'nine',
      22: 'ten',
      23: 'eleven',
    };
    final h = words[local.hour] ?? '';
    final m = local.minute == 0
        ? 'o\'clock'
        : 'past ${words[local.minute] ?? local.minute.toString()}';
    return '$h $m';
  }

  static String _applyCustomFormat(String fmt, DateTime local) {
    String out = fmt;
    out = out.replaceAll('yyyy', local.year.toString().padLeft(4, '0'));
    out = out.replaceAll('YYYY', local.year.toString().padLeft(4, '0'));
    out = out.replaceAll('yy', (local.year % 100).toString().padLeft(2, '0'));
    out = out.replaceAll('MMMM', _monthsFull[local.month - 1]);
    out = out.replaceAll('MMM', _months[local.month - 1]);
    out = out.replaceAll('MM', local.month.toString().padLeft(2, '0'));
    out = out.replaceAll('M', local.month.toString());
    out = out.replaceAll('dd', local.day.toString().padLeft(2, '0'));
    out = out.replaceAll('DD', local.day.toString().padLeft(2, '0'));
    out = out.replaceAll('d', local.day.toString());
    out = out.replaceAll('EEEE', _weekdaysFull[local.weekday - 1]);
    out = out.replaceAll('E', _weekdays[local.weekday - 1]);
    out = out.replaceAll('HH', local.hour.toString().padLeft(2, '0'));
    out = out.replaceAll('H', local.hour.toString());
    final h12 = local.hour == 0
        ? 12
        : (local.hour > 12 ? local.hour - 12 : local.hour);
    out = out.replaceAll('hh', h12.toString().padLeft(2, '0'));
    out = out.replaceAll('h', h12.toString());
    out = out.replaceAll('mm', local.minute.toString().padLeft(2, '0'));
    out = out.replaceAll('m', local.minute.toString());
    out = out.replaceAll('ss', local.second.toString().padLeft(2, '0'));
    out = out.replaceAll('s', local.second.toString());
    out = out.replaceAll('a', local.hour >= 12 ? 'PM' : 'AM');
    return out;
  }

  /// Custom format tokens validation for Studio live validation.
  static bool isValidCustomFormat(String fmt) {
    if (fmt.trim().isEmpty) return true;
    const allowed = <String>[
      'yyyy',
      'YYYY',
      'yy',
      'MMMM',
      'MMM',
      'MM',
      'M',
      'dd',
      'DD',
      'd',
      'EEEE',
      'E',
      'HH',
      'H',
      'hh',
      'h',
      'mm',
      'm',
      'ss',
      's',
      'a',
    ];
    final tokenRe = RegExp(r'[A-Za-z]+');
    for (final m in tokenRe.allMatches(fmt)) {
      if (!allowed.contains(m.group(0))) return false;
    }
    return true;
  }
}

class _Colours {
  const _Colours(
    this.background,
    this.textPrimary,
    this.textSecondary,
    this.surface,
    this.accent,
  );
  final Color background;
  final Color textPrimary;
  final Color textSecondary;
  final Color surface;
  final Color accent;
}
