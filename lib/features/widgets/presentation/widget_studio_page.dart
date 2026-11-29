import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/design/radius_tokens.dart';
import '../../../core/design/spacing_tokens.dart';
import '../../../core/theme/theme_extension.dart';
import '../../../core/widgets/kairos_scaffold.dart';
import '../../../core/widgets/kairos_segmented_control.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/surface_card.dart';
import '../../../core/widgets/widget_suite/widget_artwork_renderer.dart';
import '../../../core/widgets/widget_suite/widget_config.dart';
import '../../../core/widgets/widget_suite/widget_sync_service.dart';
import '../domain/widget_look.dart';

/// Simplified Widget Studio for tailoring home screen widgets without clutter.
class WidgetStudioPage extends ConsumerStatefulWidget {
  const WidgetStudioPage({super.key});

  @override
  ConsumerState<WidgetStudioPage> createState() => _WidgetStudioPageState();
}

enum _WidgetFamily {
  clock,
  nextMoment,
  worldClock,
  thenMoment,
  interactive,
  combo,
}

class _WidgetStudioPageState extends ConsumerState<WidgetStudioPage> {
  _WidgetFamily _selectedFamily = _WidgetFamily.clock;

  final List<WidgetLook> _availableLooks = WidgetLook.all;
  WidgetLook _activeLook = WidgetLook.all[0];

  // Essential style & display properties
  String _backgroundType = 'warm_paper';
  double _backgroundOpacity = 1.0;
  final double _cornerRoundness = 28.0;
  final bool _borderEnabled = true;
  final double _borderWidthDp = 1.0;
  String _fontStyle = 'modern';
  final double _scaleFactor = 1.0;
  String _accentHex = '#E8895A';
  final String _alignment = 'center';

  bool _use24Hour = true;
  bool _showSeconds = false;
  bool _showDate = true;
  final bool _showDayName = true;
  final String _timeLayout = 'inline';
  final String _timeSeparator = 'colon';
  final String _secondsStyle = 'hidden';

  final String _momentVisual = 'ring';
  String _momentUnit = 'days';
  final bool _showMomentTitle = true;
  final bool _showMomentCategory = true;
  final bool _showMomentDate = true;
  final bool _showMomentProgress = true;

  bool _isSaving = false;
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _accentHex = _colorToHex(_activeLook.accentColor);
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    super.dispose();
  }

  String _colorToHex(Color c) {
    final val = c.toARGB32();
    return '#${val.toRadixString(16).padLeft(8, '0').substring(2)}';
  }

  Color _parseHex(String hex, Color fallback) {
    try {
      return Color(int.parse(hex.replaceFirst('#', '0xFF')));
    } catch (_) {
      return fallback;
    }
  }

  WidgetConfig _buildCurrentConfig() {
    return WidgetConfig(
      themeMode: _activeLook.isDark ? 'dark' : 'light',
      accentHex: _accentHex,
      textColor: _colorToHex(_activeLook.primaryTextColor),
      textSecondaryColor: _colorToHex(_activeLook.secondaryTextColor),
      backgroundColor: _colorToHex(_activeLook.backgroundColor),
      backgroundOpacity: _backgroundOpacity,
      backgroundType: _backgroundType,
      cornerRadius: _cornerRoundness,
      borderEnabled: _borderEnabled,
      borderWidthDp: _borderWidthDp,
      fontStyle: _fontStyle,
      lookId: _activeLook.id,
      use24Hour: _use24Hour,
      showSeconds: _showSeconds,
      showAmPm: !_use24Hour,
      showDate: _showDate,
      showAlarm: true,
      timeLayout: _timeLayout,
      timeSeparator: _timeSeparator,
      secondsStyle: _showSeconds ? 'badge' : _secondsStyle,
      customFormat: '',
      scaleFactor: _scaleFactor,
      momentVisual: _momentVisual,
      momentUnit: _momentUnit,
      leadingZero: true,
      batterySafeMode: true,
      secondsScreenOnOnly: true,
      showHours: true,
      showMinutes: true,
      showDayName: true,
      showMonth: true,
      showYear: false,
      showWeekNumber: false,
      showDayOfYear: false,
      showTimeZone: false,
      momentDirection: 'auto',
      showMomentTitle: true,
      showMomentCategory: true,
      showMomentDate: true,
      showMomentProgress: true,
      showMomentNote: false,
      selectedMomentId: null,
      alignment: _alignment,
      version: 2,
    );
  }

  void _scheduleSync() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 600), () async {
      final config = _buildCurrentConfig();
      await ref.read(widgetSyncServiceProvider).syncConfig(config);
    });
  }

  void _applyLook(WidgetLook look) {
    HapticFeedback.selectionClick();
    setState(() {
      _activeLook = look;
      _accentHex = _colorToHex(look.accentColor);
      _backgroundType = look.isDark ? 'dark_ink' : 'warm_paper';
    });
    _scheduleSync();
  }

  void _resetToDefaults() {
    HapticFeedback.mediumImpact();
    setState(() {
      _activeLook = WidgetLook.all[0];
      _backgroundType = 'warm_paper';
      _backgroundOpacity = 1.0;
      _fontStyle = 'modern';
      _accentHex = _colorToHex(_activeLook.accentColor);
      _use24Hour = true;
      _showSeconds = false;
      _showDate = true;
      _momentUnit = 'days';
    });
    _scheduleSync();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Reset widget settings to defaults')),
    );
  }

  Future<void> _applyAndSync() async {
    _debounceTimer?.cancel();
    setState(() => _isSaving = true);
    HapticFeedback.mediumImpact();

    try {
      final config = _buildCurrentConfig();
      await ref.read(widgetSyncServiceProvider).syncAllWidgets(config: config);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: _activeLook.surfaceColor,
            content: Text(
              'Widgets updated with ${_activeLook.name}!',
              style: TextStyle(color: _activeLook.primaryTextColor),
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;

    return KairosScaffold(
      title: 'Widget Studio',
      padding: EdgeInsets.zero,
      actions: [
        IconButton(
          tooltip: 'Reset to Defaults',
          icon: const Icon(LucideIcons.rotateCcw, size: 20),
          onPressed: _resetToDefaults,
        ),
      ],
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          Space.md,
          Space.md,
          Space.md,
          120, // Clear floating bottom nav bar
        ),
        children: <Widget>[
          // 1. Live Interactive Widget Preview Canvas
          Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 330,
              height: 184,
              padding: const EdgeInsets.all(18),
              decoration: _buildPreviewDecoration(),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(
                  (_cornerRoundness - 2).clamp(0.0, 38.0),
                ),
                child: _buildLiveWidgetPreview(),
              ),
            ),
          ),

          const SizedBox(height: Space.md),

          // 2. Widget Type Selector
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _WidgetFamily.values.map((family) {
                final isSelected = family == _selectedFamily;
                final label = switch (family) {
                  _WidgetFamily.clock => 'Clock',
                  _WidgetFamily.nextMoment => 'Next Moment',
                  _WidgetFamily.worldClock => 'World Clock',
                  _WidgetFamily.thenMoment => 'Memories',
                  _WidgetFamily.interactive => 'Instruments',
                  _WidgetFamily.combo => 'Combo',
                };

                return Padding(
                  padding: const EdgeInsets.only(right: Space.xs),
                  child: ChoiceChip(
                    label: Text(label),
                    selected: isSelected,
                    onSelected: (selected) {
                      if (selected) {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedFamily = family);
                      }
                    },
                    selectedColor: colours.accent.withValues(alpha: 0.2),
                    backgroundColor: colours.surfaceElevated,
                    labelStyle: TextStyle(
                      color: isSelected
                          ? colours.accent
                          : colours.textSecondary,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.w400,
                      fontSize: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(RadiusTokens.pill),
                      side: BorderSide(
                        color: isSelected ? colours.accent : colours.border,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),

          const SizedBox(height: Space.lg),

          // 3. Look Presets (1-tap themes)
          Text(
            'LOOK',
            style: kairos.typeScale.label.copyWith(color: colours.textTertiary),
          ),
          const SizedBox(height: Space.sm),
          SizedBox(
            height: 84,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              itemCount: _availableLooks.length,
              separatorBuilder: (_, __) => const SizedBox(width: Space.sm),
              itemBuilder: (context, index) {
                final look = _availableLooks[index];
                final selected = look.id == _activeLook.id;
                return GestureDetector(
                  onTap: () => _applyLook(look),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    width: 112,
                    padding: const EdgeInsets.all(Space.sm),
                    decoration: BoxDecoration(
                      color: look.surfaceColor,
                      borderRadius: BorderRadius.circular(RadiusTokens.card),
                      border: Border.all(
                        color: selected ? colours.accent : colours.border,
                        width: selected ? 2.0 : 1.0,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Container(
                              width: 14,
                              height: 14,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: look.accentColor,
                              ),
                            ),
                            if (selected)
                              Icon(
                                LucideIcons.check,
                                size: 14,
                                color: look.accentColor,
                              ),
                          ],
                        ),
                        Text(
                          look.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: kairos.typeScale.caption.copyWith(
                            color: look.primaryTextColor,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: Space.lg),

          // 4. Essential Widget Settings
          Text(
            'SETTINGS',
            style: kairos.typeScale.label.copyWith(color: colours.textTertiary),
          ),
          const SizedBox(height: Space.sm),
          SurfaceCard(
            padding: const EdgeInsets.all(Space.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                _SimpleSwitchRow(
                  icon: LucideIcons.clock,
                  title: '24-Hour Time',
                  value: _use24Hour,
                  onChanged: (v) {
                    setState(() => _use24Hour = v);
                    _scheduleSync();
                  },
                ),
                Divider(color: colours.border, height: 1),
                _SimpleSwitchRow(
                  icon: LucideIcons.calendar,
                  title: 'Show Date',
                  value: _showDate,
                  onChanged: (v) {
                    setState(() => _showDate = v);
                    _scheduleSync();
                  },
                ),
                Divider(color: colours.border, height: 1),
                _SimpleSwitchRow(
                  icon: LucideIcons.timer,
                  title: 'Show Seconds',
                  value: _showSeconds,
                  onChanged: (v) {
                    setState(() => _showSeconds = v);
                    _scheduleSync();
                  },
                ),
                Divider(color: colours.border, height: 1),
                const SizedBox(height: Space.md),
                Text(
                  'Font Style',
                  style: kairos.typeScale.caption.copyWith(
                    color: colours.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: Space.xs),
                KairosSegmentedControl<String>(
                  items: const <String, String>{
                    'modern': 'Modern',
                    'serif': 'Serif',
                    'mono': 'Mono',
                  },
                  selected: _fontStyle,
                  onChanged: (v) {
                    setState(() => _fontStyle = v);
                    _scheduleSync();
                  },
                ),
                const SizedBox(height: Space.md),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Background Opacity',
                      style: kairos.typeScale.caption.copyWith(
                        color: colours.textSecondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      '${(_backgroundOpacity * 100).round()}%',
                      style: kairos.typeScale.caption.copyWith(
                        color: colours.accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
                Slider(
                  value: _backgroundOpacity,
                  min: 0.2,
                  max: 1.0,
                  activeColor: colours.accent,
                  onChanged: (v) => setState(() => _backgroundOpacity = v),
                  onChangeEnd: (_) => _scheduleSync(),
                ),
                if (_selectedFamily == _WidgetFamily.nextMoment) ...[
                  const SizedBox(height: Space.sm),
                  Text(
                    'Countdown Unit',
                    style: kairos.typeScale.caption.copyWith(
                      color: colours.textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: Space.xs),
                  KairosSegmentedControl<String>(
                    items: const <String, String>{
                      'days': 'Days',
                      'sleeps': 'Sleeps',
                      'hours': 'Hours',
                    },
                    selected: _momentUnit,
                    onChanged: (v) {
                      setState(() => _momentUnit = v);
                      _scheduleSync();
                    },
                  ),
                ],
              ],
            ),
          ),

          const SizedBox(height: Space.xl),

          // 5. Apply Button
          PillButton(
            onPressed: _isSaving ? null : _applyAndSync,
            label: _isSaving ? 'Applying...' : 'Apply to Placed Widgets',
            icon: const Icon(LucideIcons.sparkles, size: 18),
            variant: PillButtonVariant.primary,
          ),

          const SizedBox(height: Space.huge),
        ],
      ),
    );
  }

  BoxDecoration _buildPreviewDecoration() {
    final accent = _parseHex(_accentHex, _activeLook.accentColor);
    final borderColor = _borderEnabled
        ? accent.withValues(alpha: 0.35)
        : Colors.transparent;

    Gradient? bgGradient;
    Color bgColor;

    switch (_backgroundType) {
      case 'dark_ink':
        bgColor = const Color(0xFF141210).withValues(alpha: _backgroundOpacity);
        bgGradient = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFF1E1C1A).withValues(alpha: _backgroundOpacity),
            const Color(0xFF0C0A09).withValues(alpha: _backgroundOpacity),
          ],
        );
        break;
      case 'terracotta':
        bgColor = const Color(0xFFC85A32).withValues(alpha: _backgroundOpacity);
        bgGradient = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFD96B43).withValues(alpha: _backgroundOpacity),
            const Color(0xFFB34A24).withValues(alpha: _backgroundOpacity),
          ],
        );
        break;
      case 'glass':
        bgColor = Colors.white.withValues(alpha: _backgroundOpacity * 0.18);
        bgGradient = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Colors.white.withValues(alpha: _backgroundOpacity * 0.25),
            Colors.white.withValues(alpha: _backgroundOpacity * 0.08),
          ],
        );
        break;
      case 'transparent':
        bgColor = Colors.transparent;
        break;
      case 'warm_paper':
      default:
        bgColor = const Color(0xFFFAF7F2).withValues(alpha: _backgroundOpacity);
        bgGradient = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            const Color(0xFFFCFAF6).withValues(alpha: _backgroundOpacity),
            const Color(0xFFF3EEE7).withValues(alpha: _backgroundOpacity),
          ],
        );
        break;
    }

    return BoxDecoration(
      color: bgColor,
      gradient: bgGradient,
      borderRadius: BorderRadius.circular(_cornerRoundness),
      border: Border.all(color: borderColor, width: _borderWidthDp),
      boxShadow: [
        BoxShadow(
          color: Colors.black.withValues(
            alpha: _activeLook.isDark ? 0.35 : 0.08,
          ),
          blurRadius: 20,
          offset: const Offset(0, 8),
        ),
      ],
    );
  }

  // --- LIVE WIDGET PREVIEW CANVAS RENDERING ---
  Widget _buildLiveWidgetPreview() {
    final accent = _parseHex(_accentHex, _activeLook.accentColor);
    final isDark =
        _backgroundType == 'dark_ink' ||
        (_backgroundType != 'warm_paper' && _activeLook.isDark);
    final textPrimary = isDark
        ? const Color(0xFFF4EFE8)
        : const Color(0xFF14120E);
    final textSecondary = isDark
        ? const Color(0xFF9E968D)
        : const Color(0xFF68625B);

    final String fontFamily = switch (_fontStyle) {
      'serif' => 'serif',
      'mono' => 'monospace',
      _ => 'sans-serif',
    };

    final nowLocal = DateTime.now();
    final hh =
        (_use24Hour
                ? nowLocal.hour
                : (nowLocal.hour == 0
                      ? 12
                      : (nowLocal.hour > 12
                            ? nowLocal.hour - 12
                            : nowLocal.hour)))
            .toString()
            .padLeft(2, '0');
    final mm = nowLocal.minute.toString().padLeft(2, '0');
    const dayShort = <String>['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
    const monShort = <String>[
      'JAN',
      'FEB',
      'MAR',
      'APR',
      'MAY',
      'JUN',
      'JUL',
      'AUG',
      'SEP',
      'OCT',
      'NOV',
      'DEC',
    ];
    final liveDateStr =
        '${dayShort[nowLocal.weekday - 1]}, ${nowLocal.day} ${monShort[nowLocal.month - 1]}';

    switch (_selectedFamily) {
      case _WidgetFamily.clock:
        String timeStr = '$hh:$mm';
        if (_timeSeparator == 'dot') timeStr = '$hh.$mm';
        if (_timeSeparator == 'dash') timeStr = '$hh-$mm';
        if (_timeSeparator == 'space') timeStr = '$hh $mm';

        if (_timeLayout == 'stacked') {
          return Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '10',
                style: TextStyle(
                  fontSize: 48 * _scaleFactor,
                  fontWeight: FontWeight.w600,
                  color: textPrimary,
                  fontFamily: fontFamily,
                  height: 0.9,
                ),
              ),
              Text(
                '30',
                style: TextStyle(
                  fontSize: 48 * _scaleFactor,
                  fontWeight: FontWeight.w600,
                  color: accent,
                  fontFamily: fontFamily,
                  height: 0.9,
                ),
              ),
              if (_showDate)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    liveDateStr,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: textSecondary,
                      letterSpacing: 1.0,
                    ),
                  ),
                ),
            ],
          );
        }

        if (_timeLayout == 'words') {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  'half past',
                  style: TextStyle(
                    fontSize: 20 * _scaleFactor,
                    fontFamily: 'serif',
                    color: textSecondary,
                  ),
                ),
                Text(
                  'TEN',
                  style: TextStyle(
                    fontSize: 42 * _scaleFactor,
                    fontWeight: FontWeight.w800,
                    color: accent,
                    letterSpacing: 2.0,
                  ),
                ),
                if (_showDate)
                  Text(
                    'Tuesday, November 17',
                    style: TextStyle(fontSize: 11, color: textSecondary),
                  ),
              ],
            ),
          );
        }

        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  timeStr,
                  style: TextStyle(
                    fontSize: 50 * _scaleFactor,
                    fontWeight: FontWeight.w500,
                    color: textPrimary,
                    fontFamily: fontFamily,
                    letterSpacing: -1.0,
                  ),
                ),
                if (_showSeconds) ...[
                  const SizedBox(width: 4),
                  Text(
                    '45',
                    style: TextStyle(
                      fontSize: _secondsStyle == 'superscript' ? 18 : 26,
                      fontWeight: FontWeight.w400,
                      color: accent,
                      fontFamily: fontFamily,
                    ),
                  ),
                ],
              ],
            ),
            if (_showDate) ...[
              const SizedBox(height: 4),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    _showDayName ? 'TUE, 17 NOV' : '17 NOV',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 1.2,
                      color: textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ],
        );

      case _WidgetFamily.nextMoment:
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (_showMomentCategory)
                  Text(
                    'TRAVEL',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: accent,
                      letterSpacing: 1.2,
                    ),
                  ),
                Builder(
                  builder: (context) {
                    final (valStr, unitStr, sz) = switch (_momentUnit) {
                      'continuous' ||
                      'live_countdown' => ('42d 14h 32m 45s', '', 22.0),
                      'hours' => ('1,022', 'hours', 38.0),
                      'minutes' => ('61,352', 'mins', 34.0),
                      'seconds' => ('3,681,120', 'secs', 30.0),
                      'weeks' => ('6.0', 'weeks', 42.0),
                      'months_days' => ('1m 12d', 'left', 36.0),
                      'percent' => ('72%', 'done', 44.0),
                      _ => ('42', 'days', 48.0),
                    };
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(
                          valStr,
                          style: TextStyle(
                            fontSize: sz * _scaleFactor,
                            fontWeight: FontWeight.w600,
                            color: textPrimary,
                            fontFamily: fontFamily,
                          ),
                        ),
                        if (unitStr.isNotEmpty) ...[
                          const SizedBox(width: 4),
                          Text(
                            unitStr,
                            style: TextStyle(
                              fontSize: 13,
                              color: textSecondary,
                            ),
                          ),
                        ],
                      ],
                    );
                  },
                ),
                if (_showMomentTitle)
                  Text(
                    'Trip to Kyoto',
                    style: TextStyle(
                      fontSize: 15,
                      fontFamily: 'serif',
                      color: textPrimary,
                    ),
                  ),
                if (_showMomentDate)
                  Text(
                    'Dec 29, 2026',
                    style: TextStyle(fontSize: 11, color: textSecondary),
                  ),
              ],
            ),
            if (_showMomentProgress)
              WidgetProgressRing(
                progress: 0.72,
                accentColor: accent,
                size: 82,
                strokeWidth: 6.5,
              ),
          ],
        );

      case _WidgetFamily.worldClock:
        return Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'London',
                    style: TextStyle(fontSize: 11, color: textSecondary),
                  ),
                  Text(
                    '05:00',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                      fontFamily: fontFamily,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Tokyo',
                    style: TextStyle(fontSize: 11, color: textSecondary),
                  ),
                  Text(
                    '14:00',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                      fontFamily: fontFamily,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'New York',
                    style: TextStyle(fontSize: 11, color: textSecondary),
                  ),
                  Text(
                    '00:00',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                      fontFamily: fontFamily,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Mumbai',
                    style: TextStyle(fontSize: 11, color: textSecondary),
                  ),
                  Text(
                    '10:30',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                      fontFamily: fontFamily,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

      case _WidgetFamily.thenMoment:
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'MEMORIES',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: textSecondary,
                letterSpacing: 1.2,
              ),
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '520',
                  style: TextStyle(
                    fontSize: 48 * _scaleFactor,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                    fontFamily: fontFamily,
                  ),
                ),
                Text(
                  ' days ago',
                  style: TextStyle(fontSize: 14, color: textSecondary),
                ),
              ],
            ),
            Text(
              'Graduation Day',
              style: TextStyle(
                fontSize: 16,
                fontFamily: 'serif',
                color: accent,
              ),
            ),
          ],
        );

      case _WidgetFamily.interactive:
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'NEXT ALARM',
                      style: TextStyle(
                        fontSize: 10,
                        color: accent,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '06:30',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w400,
                        color: textPrimary,
                        fontFamily: fontFamily,
                      ),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(RadiusTokens.pill),
                  ),
                  child: Text(
                    'ACTIVE',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: isDark ? Colors.black : Colors.white,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            WidgetStreakBars(
              activeDays: const [true, true, true, true, false, true, true],
              accentColor: accent,
            ),
          ],
        );

      case _WidgetFamily.combo:
        return Row(
          children: [
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '10:30',
                    style: TextStyle(
                      fontSize: 34 * _scaleFactor,
                      fontWeight: FontWeight.w500,
                      color: textPrimary,
                      fontFamily: fontFamily,
                    ),
                  ),
                  Text(
                    'TUE, 17 NOV',
                    style: TextStyle(
                      fontSize: 10,
                      color: textSecondary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(RadiusTokens.pill),
                    ),
                    child: Text(
                      'Alarm 06:30',
                      style: TextStyle(
                        fontSize: 10,
                        color: accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Container(
              width: 1,
              height: 80,
              color: textSecondary.withValues(alpha: 0.2),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'NEXT MOMENT',
                    style: TextStyle(
                      fontSize: 9,
                      color: accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '42 days',
                    style: TextStyle(
                      fontSize: 20 * _scaleFactor,
                      fontWeight: FontWeight.w600,
                      color: textPrimary,
                      fontFamily: fontFamily,
                    ),
                  ),
                  Text(
                    'Trip to Kyoto',
                    style: TextStyle(
                      fontSize: 11,
                      fontFamily: 'serif',
                      color: textSecondary,
                    ),
                    maxLines: 1,
                  ),
                ],
              ),
            ),
          ],
        );
    }
  }
}

class _SimpleSwitchRow extends StatelessWidget {
  const _SimpleSwitchRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Space.xs),
      child: Row(
        children: [
          Icon(icon, size: 18, color: colours.accent),
          const SizedBox(width: Space.md),
          Expanded(
            child: Text(
              title,
              style: kairos.typeScale.body.copyWith(
                color: colours.textPrimary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          Switch.adaptive(
            value: value,
            activeTrackColor: colours.accent,
            activeThumbColor: colours.onAccent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
