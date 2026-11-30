import 'dart:async';
import 'dart:convert';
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
import '../../../core/widgets/widget_suite/kairos_widget_canvas.dart';
import '../../../core/widgets/widget_suite/widget_config.dart';
import '../../../core/widgets/widget_suite/widget_data_snapshot.dart';
import '../../../core/widgets/widget_suite/widget_sync_service.dart';
import '../../../features/alarm/presentation/alarm_controller.dart';
import '../../../features/moments/domain/moment_phase.dart';
import '../../../features/moments/presentation/moment_controller.dart';
import '../../../features/settings/presentation/settings_controller.dart';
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
  final bool _showMomentNote = false;

  bool _isSaving = false;
  Timer? _debounceTimer;
  late final WidgetSyncService _widgetSyncService;
  Timer? _previewTick; // refreshes live preview every minute

  @override
  void initState() {
    super.initState();
    _widgetSyncService = ref.read(widgetSyncServiceProvider);
    _accentHex = _colorToHex(_activeLook.accentColor);
    // Tick every 30 s so the preview stays live (time + date)
    _previewTick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _previewTick?.cancel();
    // Flush the last change; debounce alone would drop it on screen exit.
    unawaited(_flushSync());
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
      showDayName: _showDayName,
      showMonth: true,
      showYear: false,
      showWeekNumber: false,
      showDayOfYear: false,
      showTimeZone: false,
      momentDirection: 'auto',
      showMomentTitle: _showMomentTitle,
      showMomentCategory: _showMomentCategory,
      showMomentDate: _showMomentDate,
      showMomentProgress: _showMomentProgress,
      showMomentNote: _showMomentNote,
      selectedMomentId: null,
      alignment: _alignment,
      type: _widgetTypeFor(_selectedFamily),
      sizeClass: '2x1',
      version: 3,
    );
  }

  String _widgetTypeFor(_WidgetFamily family) => switch (family) {
    _WidgetFamily.clock => 'clock',
    _WidgetFamily.nextMoment => 'next_moment',
    _WidgetFamily.worldClock => 'world_clock',
    _WidgetFamily.thenMoment => 'then_moment',
    _WidgetFamily.interactive => 'alarm',
    _WidgetFamily.combo => 'dashboard',
  };

  void _scheduleSync() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 250), _flushSync);
  }

  Future<void> _flushSync() async {
    _debounceTimer?.cancel();
    final config = _buildCurrentConfig();
    await _widgetSyncService.syncConfig(config);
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
      await _widgetSyncService.syncAllWidgets(config: config);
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
            clipBehavior: Clip.none,
            padding: const EdgeInsets.symmetric(horizontal: Space.md),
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
                    label: Text(
                      label,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.visible,
                    ),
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
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    labelPadding: const EdgeInsets.symmetric(horizontal: 4),
                    materialTapTargetSize: MaterialTapTargetSize.padded,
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
                          maxLines: 2,
                          softWrap: true,
                          overflow: TextOverflow.fade,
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
    final config = _buildCurrentConfig();
    final moments = ref.watch(momentListProvider).value ?? const [];
    final alarms = ref.watch(alarmListProvider).value ?? const [];
    final settings = ref.watch(settingsProvider);
    final nowUtc = DateTime.now().toUtc();
    final nextMoments = moments
        .where((m) => phaseAt(m, nowUtc) is! ThenPhase)
        .map(
          (m) => Map<String, dynamic>.from(
            jsonDecode(KairosWidgetDataSnapshot.encodeMoment(m, nowUtc)) as Map,
          ),
        )
        .toList(growable: false);
    final pastMoments = moments
        .where((m) => phaseAt(m, nowUtc) is ThenPhase)
        .map(
          (m) => Map<String, dynamic>.from(
            jsonDecode(KairosWidgetDataSnapshot.encodeMoment(m, nowUtc)) as Map,
          ),
        )
        .toList(growable: false);
    final data = KairosWidgetDataSnapshot(
      generatedAtUtc: nowUtc,
      isDark: config.themeMode == 'dark',
      accentColorHex: config.accentHex,
      use24HourFormat: settings.use24HourFormat,
      showSeconds: settings.showSeconds,
      firstDayMonday: settings.firstDayMonday,
      nextMoments: nextMoments,
      pastMoments: pastMoments,
      worldClockCities: const <Map<String, dynamic>>[],
      nextAlarm: alarms.isEmpty
          ? null
          : Map<String, dynamic>.from(
              jsonDecode(KairosWidgetDataSnapshot.encodeAlarm(alarms.first))
                  as Map,
            ),
      focusTodayCount: 0,
      focusStreakDays: 0,
      activeLook: _activeLook.name,
    );
    return KairosWidgetCanvas(
      spec: config,
      data: data,
      size: const Size(304, 152),
    );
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
