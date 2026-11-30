import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/radius_tokens.dart';
import '../../../core/design/spacing_tokens.dart';
import '../../../core/theme/theme_extension.dart';
import '../../../core/time/clock_provider.dart';
import '../../../core/widgets/depth/depth_button.dart';
import '../../../core/widgets/depth/depth_controls.dart';
import '../../../core/widgets/depth/depth_switch.dart';
import '../../../core/widgets/depth/inset_well.dart';
import '../../../core/widgets/depth/raised_card.dart';
import '../../../core/widgets/kairos_3d_icon.dart';
import '../../../core/widgets/kairos_chips.dart';
import '../../../core/widgets/kairos_scaffold.dart';
import '../data/alarm_platform_service.dart';
import '../domain/alarm.dart';
import 'alarm_controller.dart';
import 'alarm_ring_page.dart';

class AlarmEditorPage extends ConsumerStatefulWidget {
  const AlarmEditorPage({super.key, this.alarm});

  final Alarm? alarm;

  @override
  ConsumerState<AlarmEditorPage> createState() => _AlarmEditorPageState();
}

class _AlarmEditorPageState extends ConsumerState<AlarmEditorPage> {
  late int _hour;
  late int _minute;
  late final TextEditingController _label;
  late Set<int> _repeatDays;
  late int _wakeWindow;
  late int _volumeRamp;
  late AlarmDismissal _dismissal;
  late bool _skipNext;
  late String _soundId;
  late String _soundName;
  late bool _vibrate;
  late int _snoozeMinutes;
  late int _maxSnoozes;
  late int _mathDifficulty;
  late int _shakeSensitivity;
  late final AlarmPlatformService _platform;
  late final FixedExtentScrollController _hourCtrl;
  late final FixedExtentScrollController _minCtrl;

  bool _previewingSound = false;
  int? _selectedCycle;
  bool _dirty = false;

  bool get _editing => widget.alarm != null;

  @override
  void initState() {
    super.initState();
    _platform = ref.read(alarmPlatformServiceProvider);
    final alarm = widget.alarm;
    final now = TimeOfDay.now();
    _hour = alarm?.hour ?? now.hour;
    _minute = alarm?.minute ?? now.minute;
    _label = TextEditingController(text: alarm?.label ?? '');
    _repeatDays = Set<int>.of(alarm?.repeatDays ?? const <int>{});
    _wakeWindow = alarm?.wakeWindowMinutes ?? 0;
    _volumeRamp = alarm?.volumeRampMinutes ?? 0;
    _dismissal = alarm?.dismissal ?? AlarmDismissal.tap;
    _skipNext = alarm?.skipNext ?? false;
    _soundId = alarm?.soundId ?? 'default';
    _soundName = alarm?.soundName ?? 'Default Alarm';
    _vibrate = alarm?.vibrate ?? true;
    _snoozeMinutes = alarm?.snoozeMinutes ?? 5;
    _maxSnoozes = alarm?.maxSnoozes ?? 3;
    _mathDifficulty = alarm?.mathDifficulty ?? 1;
    _shakeSensitivity = alarm?.shakeSensitivity ?? 2;
    _hourCtrl = FixedExtentScrollController(initialItem: _hour);
    _minCtrl = FixedExtentScrollController(initialItem: _minute);
    _label.addListener(() {
      if (!_dirty) _dirty = true;
    });
  }

  @override
  void dispose() {
    _platform.stopPreview();
    _hourCtrl.dispose();
    _minCtrl.dispose();
    _label.dispose();
    super.dispose();
  }

  void _markDirty() => _dirty = true;

  Future<bool> _confirmDiscardIfDirty() async {
    if (!_dirty) return true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('You have unsaved changes to this alarm.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep editing'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Discard'),
          ),
        ],
      ),
    );
    return discard ?? false;
  }

  Future<void> _save() async {
    await _platform.stopPreview();
    await _platform.requestPermissions();
    final notifier = ref.read(alarmListProvider.notifier);
    if (_editing) {
      await notifier.replace(
        widget.alarm!.copyWith(
          label: _label.text,
          hour: _hour,
          minute: _minute,
          repeatDays: _repeatDays,
          wakeWindowMinutes: _wakeWindow,
          volumeRampMinutes: _volumeRamp,
          dismissal: _dismissal,
          skipNext: _skipNext,
          soundId: _soundId,
          soundName: _soundName,
          vibrate: _vibrate,
          snoozeMinutes: _snoozeMinutes,
          maxSnoozes: _maxSnoozes,
          mathDifficulty: _mathDifficulty,
          shakeSensitivity: _shakeSensitivity,
        ),
      );
    } else {
      await notifier.add(
        label: _label.text,
        hour: _hour,
        minute: _minute,
        repeatDays: _repeatDays,
        wakeWindowMinutes: _wakeWindow,
        volumeRampMinutes: _volumeRamp,
        dismissal: _dismissal,
        soundId: _soundId,
        soundName: _soundName,
        vibrate: _vibrate,
        snoozeMinutes: _snoozeMinutes,
        maxSnoozes: _maxSnoozes,
        mathDifficulty: _mathDifficulty,
        shakeSensitivity: _shakeSensitivity,
      );
    }
    _dirty = false;
    if (mounted) Navigator.of(context).pop();
  }

  Future<void> _deleteWithUndo() async {
    final removed = widget.alarm!;
    final notifier = ref.read(alarmListProvider.notifier);
    await _platform.stopPreview();
    await notifier.remove(removed.id);
    _dirty = false;
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.of(context).pop();
    messenger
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
  }

  Future<void> _toggleSoundPreview() async {
    if (_previewingSound) {
      await _platform.stopPreview();
      if (mounted) setState(() => _previewingSound = false);
    } else {
      setState(() => _previewingSound = true);
      await _platform.previewSound(_soundId);
    }
  }

  Future<void> _pickSound() async {
    if (_previewingSound) {
      await _platform.stopPreview();
      if (mounted) setState(() => _previewingSound = false);
    }
    final sounds = await ref.read(alarmSoundsProvider.future);
    if (!mounted) return;
    final selected = await showModalBottomSheet<AlarmSound>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _SoundPickerSheet(
        sounds: sounds,
        selectedSoundId: _soundId,
        onPreview: (soundId) => _platform.previewSound(soundId),
        onPickCustomFile: () => _platform.pickCustomSound(),
      ),
    );
    await _platform.stopPreview();
    if (selected != null && mounted) {
      setState(() {
        _soundId = selected.id;
        _soundName = selected.name;
        _markDirty();
      });
    }
  }

  void _applyPreset(String preset) {
    HapticFeedback.selectionClick();
    setState(() {
      _markDirty();
      switch (preset) {
        case 'once':
          _repeatDays.clear();
          break;
        case 'weekdays':
          _repeatDays = <int>{
            DateTime.monday,
            DateTime.tuesday,
            DateTime.wednesday,
            DateTime.thursday,
            DateTime.friday,
          };
          break;
        case 'weekends':
          _repeatDays = <int>{DateTime.saturday, DateTime.sunday};
          break;
        case 'everyday':
          _repeatDays = <int>{1, 2, 3, 4, 5, 6, 7};
          break;
      }
    });
  }

  String _currentRepeatSummary(DateTime nowLocal) {
    final previewAlarm = Alarm(
      id: 'preview',
      label: _label.text,
      hour: _hour,
      minute: _minute,
      repeatDays: _repeatDays,
      createdAtUtc: nowLocal.toUtc(),
    );
    return previewAlarm.repeatSummary(nowLocal);
  }

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final nowLocal = ref.read(clockProvider).nowUtc().toLocal();
    final timeLabel =
        '${_hour.toString().padLeft(2, '0')}:${_minute.toString().padLeft(2, '0')}';

    final alarmDateLocal = DateTime(
      nowLocal.year,
      nowLocal.month,
      nowLocal.day,
      _hour,
      _minute,
    );
    final resolvedAlarmLocal = alarmDateLocal.isAfter(nowLocal)
        ? alarmDateLocal
        : alarmDateLocal.add(const Duration(days: 1));
    final bedtimes = Alarm.suggestedBedtimes(resolvedAlarmLocal);
    final selectedSuggestion = _selectedCycle == null
        ? null
        : bedtimes.where((b) => b.cycles == _selectedCycle).firstOrNull;

    return PopScope(
      canPop: !_dirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final navigator = Navigator.of(context);
        if (await _confirmDiscardIfDirty()) {
          _dirty = false;
          navigator.pop();
        }
      },
      child: KairosScaffold(
        title: _editing ? 'Edit alarm' : 'New alarm',
        showBackButton: true,
        padding: EdgeInsets.zero,
        body: Stack(
          children: <Widget>[
            ListView(
              padding: const EdgeInsets.fromLTRB(
                Space.xl,
                Space.md,
                Space.xl,
                120,
              ),
              children: <Widget>[
                // 1. Large Inline 3D Wheel Time Picker
                RaisedCard(
                  padding: const EdgeInsets.all(Space.md),
                  child: Column(
                    children: <Widget>[
                      InsetWell(
                        height: 176,
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.md,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: <Widget>[
                            Expanded(
                              child: _TimeWheel(
                                controller: _hourCtrl,
                                count: 24,
                                selected: _hour,
                                onChanged: (val) {
                                  setState(() {
                                    _hour = val;
                                    _markDirty();
                                  });
                                },
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(
                                horizontal: Space.sm,
                              ),
                              child: Text(
                                ':',
                                style: kairos.typeScale.display.copyWith(
                                  fontSize: 44,
                                  fontWeight: FontWeight.w600,
                                  color: colours.accent,
                                ),
                              ),
                            ),
                            Expanded(
                              child: _TimeWheel(
                                controller: _minCtrl,
                                count: 60,
                                selected: _minute,
                                onChanged: (val) {
                                  setState(() {
                                    _minute = val;
                                    _markDirty();
                                  });
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: Space.sm),
                      Text(
                        _currentRepeatSummary(nowLocal),
                        style: kairos.typeScale.caption.copyWith(
                          color: colours.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: Space.lg),

                // 2. Label Input
                Text(
                  'LABEL',
                  style: kairos.typeScale.label.copyWith(
                    color: colours.textTertiary,
                  ),
                ),
                const SizedBox(height: Space.sm),
                InsetWell(
                  borderRadius: BorderRadius.circular(RadiusTokens.input),
                  padding: const EdgeInsets.symmetric(
                    horizontal: Space.md,
                    vertical: 4,
                  ),
                  child: TextField(
                    controller: _label,
                    maxLength: 40,
                    textCapitalization: TextCapitalization.sentences,
                    style: kairos.typeScale.body.copyWith(
                      fontWeight: FontWeight.w500,
                      color: colours.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Alarm label (e.g. Morning Run)',
                      hintStyle: TextStyle(color: colours.textTertiary),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      counterText: '',
                    ),
                  ),
                ),

                const SizedBox(height: Space.lg),

                // 3. Repeat Days + Quick Presets
                Text(
                  'REPEAT',
                  style: kairos.typeScale.label.copyWith(
                    color: colours.textTertiary,
                  ),
                ),
                const SizedBox(height: Space.sm),
                Wrap(
                  spacing: Space.xs,
                  runSpacing: Space.xs,
                  children: <Widget>[
                    _PresetChip(
                      label: 'Once',
                      selected: _repeatDays.isEmpty,
                      onTap: () => _applyPreset('once'),
                    ),
                    _PresetChip(
                      label: 'Weekdays',
                      selected:
                          _repeatDays.length == 5 &&
                          _repeatDays.containsAll(const <int>{1, 2, 3, 4, 5}),
                      onTap: () => _applyPreset('weekdays'),
                    ),
                    _PresetChip(
                      label: 'Weekends',
                      selected:
                          _repeatDays.length == 2 &&
                          _repeatDays.containsAll(const <int>{6, 7}),
                      onTap: () => _applyPreset('weekends'),
                    ),
                    _PresetChip(
                      label: 'Every day',
                      selected: _repeatDays.length == 7,
                      onTap: () => _applyPreset('everyday'),
                    ),
                  ],
                ),
                const SizedBox(height: Space.sm),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: List<Widget>.generate(7, (i) {
                    final dayNum = i + 1;
                    return KairosDayChip(
                      dayNumber: dayNum,
                      selected: _repeatDays.contains(dayNum),
                      onToggle: () {
                        setState(() {
                          _markDirty();
                          if (_repeatDays.contains(dayNum)) {
                            _repeatDays.remove(dayNum);
                          } else {
                            _repeatDays.add(dayNum);
                          }
                        });
                      },
                    );
                  }),
                ),

                const SizedBox(height: Space.lg),

                // 4. Collapsible Sections
                _CollapsibleSection(
                  iconName: KairosIconName.sound,
                  title: 'Sound & Vibration',
                  summary: '$_soundName · ${_vibrate ? 'Vibrate' : 'Silent'}',
                  initiallyExpanded: true,
                  child: Column(
                    children: <Widget>[
                      InsetWell(
                        padding: const EdgeInsets.symmetric(
                          horizontal: Space.md,
                          vertical: Space.xs,
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: GestureDetector(
                                behavior: HitTestBehavior.opaque,
                                onTap: _pickSound,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: <Widget>[
                                    Text(
                                      _soundName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: kairos.typeScale.body.copyWith(
                                        color: colours.textPrimary,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    Text(
                                      'Tap to choose ringtone or audio file',
                                      style: kairos.typeScale.caption.copyWith(
                                        color: colours.textSecondary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                            DepthButton(
                              onPressed: _toggleSoundPreview,
                              variant: DepthButtonVariant.icon,
                              semanticsLabel: _previewingSound
                                  ? 'Stop preview'
                                  : 'Preview sound',
                              icon: Icon(
                                _previewingSound
                                    ? Icons.stop_rounded
                                    : Icons.play_arrow_rounded,
                                size: 20,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: Space.sm),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: <Widget>[
                          Text(
                            'Vibrate while ringing',
                            style: kairos.typeScale.body.copyWith(
                              color: colours.textPrimary,
                            ),
                          ),
                          DepthSwitch(
                            value: _vibrate,
                            semanticsLabel: 'Vibrate while ringing',
                            onChanged: (v) => setState(() {
                              _vibrate = v;
                              _markDirty();
                            }),
                          ),
                        ],
                      ),
                      const SizedBox(height: Space.sm),
                      DepthButton(
                        onPressed: () => _platform.testVibration(),
                        label: 'Test vibration',
                        variant: DepthButtonVariant.secondary,
                        height: 44,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: Space.sm),

                _CollapsibleSection(
                  iconName: KairosIconName.bell,
                  title: 'Wake gently',
                  summary:
                      '${_wakeWindow == 0 ? 'Exact' : '${_wakeWindow}m window'} · ${_volumeRamp == 0 ? 'Instant vol' : '${_volumeRamp}m ramp'}',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'WAKE WINDOW',
                        style: kairos.typeScale.caption.copyWith(
                          color: colours.textTertiary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: Space.xs),
                      DepthSegmentedControl<int>(
                        items: const <int, String>{
                          0: 'Off',
                          15: '15 min',
                          30: '30 min',
                        },
                        selected: _wakeWindow,
                        onChanged: (val) => setState(() {
                          _wakeWindow = val;
                          _markDirty();
                        }),
                      ),
                      const SizedBox(height: Space.md),
                      Text(
                        'GRADUAL VOLUME RAMP',
                        style: kairos.typeScale.caption.copyWith(
                          color: colours.textTertiary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: Space.xs),
                      DepthSegmentedControl<int>(
                        items: const <int, String>{
                          0: 'Instant',
                          1: '1 min',
                          5: '5 min',
                          10: '10 min',
                        },
                        selected: _volumeRamp,
                        onChanged: (val) => setState(() {
                          _volumeRamp = val;
                          _markDirty();
                        }),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: Space.sm),

                _CollapsibleSection(
                  iconName: KairosIconName.check,
                  title: 'Dismiss challenge',
                  summary: switch (_dismissal) {
                    AlarmDismissal.tap => 'Slide to dismiss',
                    AlarmDismissal.math => 'Math Puzzle',
                    AlarmDismissal.shake => 'Shake Phone',
                    AlarmDismissal.phrase => 'Type Phrase',
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      DepthSegmentedControl<AlarmDismissal>(
                        items: const <AlarmDismissal, String>{
                          AlarmDismissal.tap: 'Slide',
                          AlarmDismissal.math: 'Math',
                          AlarmDismissal.shake: 'Shake',
                        },
                        selected: _dismissal == AlarmDismissal.phrase
                            ? AlarmDismissal.tap
                            : _dismissal,
                        onChanged: (val) => setState(() {
                          _dismissal = val;
                          _markDirty();
                        }),
                      ),
                      if (_dismissal == AlarmDismissal.math) ...<Widget>[
                        const SizedBox(height: Space.md),
                        Text(
                          'DIFFICULTY',
                          style: kairos.typeScale.caption.copyWith(
                            color: colours.textTertiary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: Space.xs),
                        DepthSegmentedControl<int>(
                          items: const <int, String>{
                            1: 'Easy',
                            2: 'Medium',
                            3: 'Hard',
                          },
                          selected: _mathDifficulty,
                          onChanged: (val) => setState(() {
                            _mathDifficulty = val;
                            _markDirty();
                          }),
                        ),
                      ],
                      if (_dismissal == AlarmDismissal.shake) ...<Widget>[
                        const SizedBox(height: Space.md),
                        Text(
                          'SHAKE SENSITIVITY',
                          style: kairos.typeScale.caption.copyWith(
                            color: colours.textTertiary,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: Space.xs),
                        DepthSegmentedControl<int>(
                          items: const <int, String>{
                            1: 'Gentle',
                            2: 'Normal',
                            3: 'Firm',
                          },
                          selected: _shakeSensitivity,
                          onChanged: (val) => setState(() {
                            _shakeSensitivity = val;
                            _markDirty();
                          }),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: Space.sm),

                _CollapsibleSection(
                  iconName: KairosIconName.timer,
                  title: 'Snooze',
                  summary: '${_snoozeMinutes}m · max $_maxSnoozes',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'SNOOZE LENGTH',
                        style: kairos.typeScale.caption.copyWith(
                          color: colours.textTertiary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: Space.xs),
                      DepthSegmentedControl<int>(
                        items: const <int, String>{
                          5: '5 min',
                          10: '10 min',
                          15: '15 min',
                        },
                        selected: _snoozeMinutes,
                        onChanged: (val) => setState(() {
                          _snoozeMinutes = val;
                          _markDirty();
                        }),
                      ),
                      const SizedBox(height: Space.md),
                      Text(
                        'MAX SNOOZES',
                        style: kairos.typeScale.caption.copyWith(
                          color: colours.textTertiary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: Space.xs),
                      DepthSegmentedControl<int>(
                        items: const <int, String>{1: '1x', 3: '3x', 5: '5x'},
                        selected: _maxSnoozes,
                        onChanged: (val) => setState(() {
                          _maxSnoozes = val;
                          _markDirty();
                        }),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: Space.sm),

                // 5. Fixed 90-Minute Sleep Cycles (T - N*90m - 15m)
                _CollapsibleSection(
                  iconName: KairosIconName.moon,
                  title: 'Sleep cycles',
                  summary: selectedSuggestion != null
                      ? 'Go to bed by ${selectedSuggestion.bedtimeLabel}'
                      : 'Suggested bedtimes for $timeLabel',
                  initiallyExpanded: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Counts backwards from $timeLabel (including 15m to fall asleep):',
                        style: kairos.typeScale.caption.copyWith(
                          color: colours.textSecondary,
                        ),
                      ),
                      const SizedBox(height: Space.sm),
                      Wrap(
                        spacing: Space.xs,
                        runSpacing: Space.xs,
                        children: bedtimes.map((s) {
                          final selected = _selectedCycle == s.cycles;
                          return GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _selectedCycle = s.cycles);
                            },
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 8,
                              ),
                              decoration: BoxDecoration(
                                color: selected
                                    ? colours.accent.withValues(alpha: 0.16)
                                    : colours.surfaceElevated,
                                borderRadius: BorderRadius.circular(
                                  RadiusTokens.pill,
                                ),
                                border: Border.all(
                                  color: selected
                                      ? colours.accent
                                      : colours.border,
                                  width: selected ? 1.5 : 1.0,
                                ),
                              ),
                              child: Text(
                                '${s.cycles} cycles (${s.durationLabel}h) → ${s.bedtimeLabel}',
                                style: kairos.typeScale.caption.copyWith(
                                  color: selected
                                      ? colours.accent
                                      : colours.textPrimary,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w500,
                                ),
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      if (selectedSuggestion != null) ...<Widget>[
                        const SizedBox(height: Space.sm),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: colours.accent.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(
                              RadiusTokens.md,
                            ),
                          ),
                          child: Text(
                            'Go to bed by ${selectedSuggestion.bedtimeLabel}',
                            style: kairos.typeScale.body.copyWith(
                              color: colours.accent,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: Space.lg),

                // Preview Ring Button
                DepthButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => AlarmRingPage(
                        label: _label.text.trim().isEmpty
                            ? 'Alarm'
                            : _label.text.trim(),
                        timeLabel: timeLabel,
                        volumeRampMinutes: _volumeRamp,
                        dismissal: _dismissal,
                        soundId: _soundId,
                        snoozeMinutes: _snoozeMinutes,
                        vibrate: _vibrate,
                        mathDifficulty: _mathDifficulty,
                        shakeSensitivity: _shakeSensitivity,
                      ),
                    ),
                  ),
                  label: 'Preview Alarm Ring',
                  icon: const Kairos3DIcon(name: KairosIconName.bell, size: 20),
                  variant: DepthButtonVariant.secondary,
                ),

                if (_editing) ...<Widget>[
                  const SizedBox(height: Space.md),
                  DepthButton(
                    onPressed: _deleteWithUndo,
                    label: 'Delete Alarm',
                    icon: const Kairos3DIcon(
                      name: KairosIconName.delete,
                      size: 20,
                      tint: Colors.white,
                    ),
                    variant: DepthButtonVariant.destructive,
                  ),
                ],
              ],
            ),

            // Sticky Bottom Save Bar with Gradient Fade
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                padding: EdgeInsets.fromLTRB(
                  Space.xl,
                  Space.lg,
                  Space.xl,
                  MediaQuery.of(context).padding.bottom + Space.md,
                ),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: <Color>[
                      colours.background.withValues(alpha: 0.0),
                      colours.background.withValues(alpha: 0.92),
                      colours.background,
                    ],
                    stops: const <double>[0.0, 0.35, 1.0],
                  ),
                ),
                child: DepthButton(
                  onPressed: _save,
                  label: 'Save Alarm',
                  icon: const Kairos3DIcon(
                    name: KairosIconName.check,
                    size: 20,
                    tint: Colors.white,
                  ),
                  variant: DepthButtonVariant.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TimeWheel extends StatelessWidget {
  const _TimeWheel({
    required this.controller,
    required this.count,
    required this.selected,
    required this.onChanged,
  });

  final FixedExtentScrollController controller;
  final int count;
  final int selected;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    return ListWheelScrollView.useDelegate(
      controller: controller,
      itemExtent: 56,
      perspective: 0.004,
      diameterRatio: 1.5,
      physics: const FixedExtentScrollPhysics(),
      onSelectedItemChanged: (idx) {
        HapticFeedback.selectionClick();
        onChanged(idx % count);
      },
      childDelegate: ListWheelChildLoopingListDelegate(
        children: List<Widget>.generate(count, (i) {
          final active = i == selected;
          return Center(
            child: Text(
              i.toString().padLeft(2, '0'),
              style: kairos.typeScale.display.copyWith(
                fontSize: active ? 46 : 30,
                fontWeight: active ? FontWeight.w600 : FontWeight.w300,
                color: active
                    ? colours.textPrimary
                    : colours.textTertiary.withValues(alpha: 0.55),
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
          );
        }),
      ),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected
              ? colours.accent.withValues(alpha: 0.16)
              : colours.surface,
          borderRadius: BorderRadius.circular(RadiusTokens.pill),
          border: Border.all(
            color: selected ? colours.accent : colours.border,
            width: selected ? 1.5 : 1.0,
          ),
        ),
        child: Text(
          label,
          style: kairos.typeScale.caption.copyWith(
            color: selected ? colours.accent : colours.textSecondary,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}

class _CollapsibleSection extends StatefulWidget {
  const _CollapsibleSection({
    required this.iconName,
    required this.title,
    required this.summary,
    required this.child,
    this.initiallyExpanded = false,
  });

  final KairosIconName iconName;
  final String title;
  final String summary;
  final Widget child;
  final bool initiallyExpanded;

  @override
  State<_CollapsibleSection> createState() => _CollapsibleSectionState();
}

class _CollapsibleSectionState extends State<_CollapsibleSection> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    return RaisedCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: <Widget>[
          InkWell(
            onTap: () => setState(() => _expanded = !_expanded),
            child: Padding(
              padding: const EdgeInsets.all(Space.md),
              child: Row(
                children: <Widget>[
                  Kairos3DIcon(
                    name: widget.iconName,
                    size: 20,
                    showTile: true,
                    tileSize: 40,
                  ),
                  const SizedBox(width: Space.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          widget.title,
                          style: kairos.typeScale.body.copyWith(
                            color: colours.textPrimary,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          widget.summary,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: kairos.typeScale.caption.copyWith(
                            color: colours.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    _expanded ? Icons.expand_less : Icons.expand_more,
                    color: colours.textSecondary,
                  ),
                ],
              ),
            ),
          ),
          if (_expanded)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Space.md,
                0,
                Space.md,
                Space.md,
              ),
              child: widget.child,
            ),
        ],
      ),
    );
  }
}

class _SoundPickerSheet extends StatefulWidget {
  const _SoundPickerSheet({
    required this.sounds,
    required this.selectedSoundId,
    required this.onPreview,
    required this.onPickCustomFile,
  });

  final List<AlarmSound> sounds;
  final String selectedSoundId;
  final Future<void> Function(String soundId) onPreview;
  final Future<AlarmSound?> Function() onPickCustomFile;

  @override
  State<_SoundPickerSheet> createState() => _SoundPickerSheetState();
}

class _SoundPickerSheetState extends State<_SoundPickerSheet> {
  late String _selectedId;
  late List<AlarmSound> _sounds;

  @override
  void initState() {
    super.initState();
    _selectedId = widget.selectedSoundId;
    _sounds = List<AlarmSound>.of(widget.sounds);
  }

  Future<void> _pickFile() async {
    final custom = await widget.onPickCustomFile();
    if (custom != null && mounted) {
      setState(() {
        if (!_sounds.any((s) => s.id == custom.id)) {
          _sounds.insert(1, custom);
        }
        _selectedId = custom.id;
      });
      await widget.onPreview(custom.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final selectedSound = _sounds.firstWhere(
      (s) => s.id == _selectedId,
      orElse: () => _sounds.first,
    );

    return Material(
      color: colours.surface,
      borderRadius: const BorderRadius.vertical(
        top: Radius.circular(RadiusTokens.card),
      ),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.72,
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const SizedBox(height: Space.sm),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: colours.border,
                  borderRadius: BorderRadius.circular(RadiusTokens.pill),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.lg,
                  Space.md,
                  Space.lg,
                  Space.sm,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    Text(
                      'Alarm Sound',
                      style: kairos.typeScale.title.copyWith(
                        color: colours.textPrimary,
                      ),
                    ),
                    TextButton(
                      onPressed: () => Navigator.of(context).pop(selectedSound),
                      child: Text(
                        'Done',
                        style: kairos.typeScale.body.copyWith(
                          color: colours.accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.lg,
                  0,
                  Space.lg,
                  Space.sm,
                ),
                child: DepthButton(
                  onPressed: _pickFile,
                  label: 'Choose custom audio file',
                  variant: DepthButtonVariant.secondary,
                  height: 46,
                ),
              ),
              Divider(color: colours.border, height: 1),
              Flexible(
                child: ListView.separated(
                  shrinkWrap: true,
                  padding: const EdgeInsets.symmetric(vertical: Space.xs),
                  itemCount: _sounds.length,
                  separatorBuilder: (_, __) =>
                      Divider(color: colours.border, height: 1, indent: 56),
                  itemBuilder: (context, index) {
                    final sound = _sounds[index];
                    final isSelected = sound.id == _selectedId;
                    return ListTile(
                      leading: Kairos3DIcon(
                        name: KairosIconName.sound,
                        size: 22,
                        state: sound.id == 'silent'
                            ? KairosIconState.muted
                            : KairosIconState.active,
                      ),
                      title: Text(
                        sound.name,
                        style: kairos.typeScale.body.copyWith(
                          color: colours.textPrimary,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                      trailing: isSelected
                          ? const Kairos3DIcon(
                              name: KairosIconName.check,
                              size: 20,
                            )
                          : null,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _selectedId = sound.id);
                        widget.onPreview(sound.id);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
