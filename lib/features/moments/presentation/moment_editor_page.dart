import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/design/radius_tokens.dart';
import '../../../core/design/spacing_tokens.dart';
import '../../../core/theme/theme_extension.dart';
import '../../../core/time/countdown.dart';
import '../../../core/widgets/kairos_chips.dart';
import '../../../core/widgets/kairos_scaffold.dart';
import '../../../core/widgets/kairos_segmented_control.dart';
import '../../../core/widgets/pill_button.dart';
import '../../../core/widgets/surface_card.dart';
import '../domain/moment.dart';
import 'moment_controller.dart';

/// The seven stops on the counting-scale slider. Ordered from the smallest
/// human unit to the largest so the thumb reads like a zoom control.
const List<CountingMode> _scaleModes = <CountingMode>[
  CountingMode.minutes,
  CountingMode.hours,
  CountingMode.sleeps,
  CountingMode.days,
  CountingMode.weeks,
  CountingMode.months,
  CountingMode.years,
];

const List<String> _scaleNames = <String>[
  'Minutes',
  'Hours',
  'Sleeps',
  'Days',
  'Weeks',
  'Months',
  'Years',
];

const List<String> _scaleShort = <String>[
  'MIN',
  'HR',
  'SLEEP',
  'DAY',
  'WK',
  'MO',
  'YR',
];

class MomentEditorPage extends ConsumerStatefulWidget {
  const MomentEditorPage({super.key, this.moment});

  final Moment? moment;

  @override
  ConsumerState<MomentEditorPage> createState() => _MomentEditorPageState();
}

class _MomentEditorPageState extends ConsumerState<MomentEditorPage> {
  late final TextEditingController _title;
  late final TextEditingController _subtitle;
  late final TextEditingController _notes;

  late DateTime _date;
  DateTime? _endDate;
  late bool _allDay;
  late MomentDirection _direction;
  late MomentCategory _category;
  late CountingMode _countingMode;
  late int _scaleIndex;
  late MomentRecurrence _recurrence;
  late Set<int> _reminders;
  late final TextEditingController _countDone;
  late final TextEditingController _countTotal;
  bool _saving = false;
  String? _error;

  bool get _editing => widget.moment != null && widget.moment!.id.isNotEmpty;

  @override
  void initState() {
    super.initState();
    final moment = widget.moment;
    final local =
        moment?.targetUtc.toLocal() ??
        DateTime.now().add(const Duration(days: 7));
    _title = TextEditingController(text: moment?.title ?? '');
    _subtitle = TextEditingController(text: moment?.subtitle ?? '');
    _notes = TextEditingController(text: moment?.notes ?? '');
    _date = DateTime(
      local.year,
      local.month,
      local.day,
      local.hour,
      local.minute,
    );
    _endDate = moment?.endUtc?.toLocal();
    _allDay = moment?.isAllDay ?? true;
    _direction = moment?.direction ?? MomentDirection.down;
    _category = moment?.category ?? MomentCategory.custom;
    _countingMode = moment?.countingMode ?? CountingMode.days;
    final scaleIndex = _scaleModes.indexOf(_countingMode);
    _scaleIndex = scaleIndex >= 0
        ? scaleIndex
        : _scaleModes.indexOf(CountingMode.days);
    _recurrence = moment?.recurrence ?? MomentRecurrence.once;
    _reminders = Set<int>.of(
      moment?.reminderMinutesBefore ?? const <int>{0, 1440},
    );
    _countDone = TextEditingController(
      text: moment?.countDone?.toString() ?? '',
    );
    _countTotal = TextEditingController(
      text: moment?.countTotal?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _title.dispose();
    _subtitle.dispose();
    _notes.dispose();
    _countDone.dispose();
    _countTotal.dispose();
    super.dispose();
  }

  Future<void> _pickDate({bool end = false}) async {
    HapticFeedback.selectionClick();
    final initial = end
        ? (_endDate ?? _date.add(const Duration(days: 1)))
        : _date;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(1900),
      lastDate: DateTime(2200),
    );
    if (picked == null) return;
    setState(() {
      if (end) {
        _endDate = DateTime(picked.year, picked.month, picked.day, 23, 59);
      } else {
        _date = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _date.hour,
          _date.minute,
        );
      }
    });
  }

  Future<void> _pickTime() async {
    HapticFeedback.selectionClick();
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_date),
    );
    if (picked == null) return;
    setState(
      () => _date = DateTime(
        _date.year,
        _date.month,
        _date.day,
        picked.hour,
        picked.minute,
      ),
    );
  }

  Future<void> _save() async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      HapticFeedback.heavyImpact();
      setState(() => _error = 'Give this moment a title.');
      return;
    }
    if (_recurrence == MomentRecurrence.once &&
        _endDate != null &&
        !_endDate!.isAfter(_date)) {
      HapticFeedback.heavyImpact();
      setState(() => _error = 'The end must be after the start.');
      return;
    }
    if (_countingMode == CountingMode.percent &&
        (_endDate == null || _recurrence != MomentRecurrence.once)) {
      HapticFeedback.heavyImpact();
      setState(() => _error = 'Percentage needs an end date.');
      return;
    }

    final done = int.tryParse(_countDone.text.trim());
    final total = int.tryParse(_countTotal.text.trim());
    if (_countingMode == CountingMode.xOfY &&
        (done == null ||
            total == null ||
            total <= 0 ||
            done < 0 ||
            done > total)) {
      HapticFeedback.heavyImpact();
      setState(
        () => _error = 'The done count must sit between zero and the total.',
      );
      return;
    }

    HapticFeedback.lightImpact();
    setState(() {
      _saving = true;
      _error = null;
    });

    final targetUtc = _allDay
        ? DateTime.utc(_date.year, _date.month, _date.day).toUtc()
        : _date.toUtc();
    final endUtc = (_endDate == null || _recurrence != MomentRecurrence.once)
        ? null
        : DateTime(
            _endDate!.year,
            _endDate!.month,
            _endDate!.day,
            23,
            59,
            59,
          ).toUtc();
    final counts = _countingMode == CountingMode.xOfY;

    final notifier = ref.read(momentListProvider.notifier);
    if (_editing) {
      await notifier.replace(
        widget.moment!.copyWith(
          title: title,
          subtitle: _subtitle.text,
          targetUtc: targetUtc,
          endUtc: endUtc,
          clearEndUtc: endUtc == null,
          isAllDay: _allDay,
          direction: _direction,
          category: _category,
          countingMode: _countingMode,
          recurrence: _recurrence,
          reminderMinutesBefore: _reminders,
          countTotal: counts ? total : null,
          countDone: counts ? done : null,
          clearCounts: !counts,
          notes: _notes.text,
        ),
      );
    } else {
      await notifier.add(
        title: title,
        subtitle: _subtitle.text,
        targetUtc: targetUtc,
        endUtc: endUtc,
        isAllDay: _allDay,
        direction: _direction,
        category: _category,
        countingMode: _countingMode,
        recurrence: _recurrence,
        reminderMinutesBefore: _reminders,
        countTotal: counts ? total : null,
        countDone: counts ? done : null,
        notes: _notes.text,
      );
    }

    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;

    final dateStr =
        '${_date.day.toString().padLeft(2, '0')}/${_date.month.toString().padLeft(2, '0')}/${_date.year}';
    final timeStr =
        '${_date.hour.toString().padLeft(2, '0')}:${_date.minute.toString().padLeft(2, '0')}';

    final isPast =
        _direction == MomentDirection.up || _date.isBefore(DateTime.now());

    return KairosScaffold(
      title: _editing
          ? 'Edit Moment'
          : (isPast ? 'New Past Date' : 'New Moment'),
      showBackButton: true,
      body: Column(
        children: <Widget>[
          if (_error != null)
            Container(
              margin: const EdgeInsets.only(bottom: Space.sm),
              padding: const EdgeInsets.all(Space.md),
              decoration: BoxDecoration(
                color: colours.danger.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(RadiusTokens.md),
              ),
              child: Row(
                children: [
                  Icon(
                    LucideIcons.alertCircle,
                    size: 18,
                    color: colours.danger,
                  ),
                  const SizedBox(width: Space.sm),
                  Text(
                    _error!,
                    style: TextStyle(
                      color: colours.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),

          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: Space.md),
              children: <Widget>[
                // Title and Subtitle Card
                SurfaceCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: <Widget>[
                      TextField(
                        controller: _title,
                        maxLength: 60,
                        style: TextStyle(
                          fontSize: 17,
                          color: colours.textPrimary,
                        ),
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: 'What are you counting to?',
                          hintStyle: TextStyle(color: colours.textTertiary),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          fillColor: Colors.transparent,
                          counterText: '',
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                        ),
                      ),
                      Divider(height: 1, color: colours.border),
                      TextField(
                        controller: _subtitle,
                        maxLength: 80,
                        style: TextStyle(
                          fontSize: 14,
                          color: colours.textSecondary,
                        ),
                        textCapitalization: TextCapitalization.sentences,
                        decoration: InputDecoration(
                          hintText: 'Subtitle or description (optional)',
                          hintStyle: TextStyle(color: colours.textTertiary),
                          border: InputBorder.none,
                          enabledBorder: InputBorder.none,
                          focusedBorder: InputBorder.none,
                          filled: false,
                          fillColor: Colors.transparent,
                          counterText: '',
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 20,
                            vertical: 16,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: Space.lg),

                // Category Chips
                Text(
                  'CATEGORY',
                  style: kairos.typeScale.label.copyWith(
                    color: colours.textTertiary,
                  ),
                ),
                const SizedBox(height: Space.sm),
                Wrap(
                  spacing: Space.sm,
                  runSpacing: Space.sm,
                  children: MomentCategory.values.map((cat) {
                    final isSelected = _category == cat;
                    return KairosChoiceChip(
                      label: cat.name.toUpperCase(),
                      selected: isSelected,
                      onSelected: (_) => setState(() => _category = cat),
                    );
                  }).toList(),
                ),

                const SizedBox(height: Space.lg),

                // Target Date & Time
                Text(
                  'DATE & TIME',
                  style: kairos.typeScale.label.copyWith(
                    color: colours.textTertiary,
                  ),
                ),
                const SizedBox(height: Space.sm),
                SurfaceCard(
                  padding: EdgeInsets.zero,
                  child: Column(
                    children: <Widget>[
                      // All Day Toggle
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 6,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'All-day',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w500,
                                color: colours.textPrimary,
                              ),
                            ),
                            Switch.adaptive(
                              value: _allDay,
                              activeTrackColor: colours.accent,
                              activeThumbColor: colours.onAccent,
                              onChanged: (val) => setState(() => _allDay = val),
                            ),
                          ],
                        ),
                      ),
                      Divider(height: 1, color: colours.border),
                      // Target Date Row
                      Material(
                        type: MaterialType.transparency,
                        child: ListTile(
                          onTap: () => _pickDate(end: false),
                          title: Text(
                            'Date',
                            style: TextStyle(color: colours.textPrimary),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                dateStr,
                                style: TextStyle(color: colours.accent),
                              ),
                              const SizedBox(width: 4),
                              Icon(
                                LucideIcons.chevronRight,
                                size: 16,
                                color: colours.textTertiary,
                              ),
                            ],
                          ),
                        ),
                      ),
                      if (!_allDay) ...[
                        Divider(height: 1, color: colours.border),
                        Material(
                          type: MaterialType.transparency,
                          child: ListTile(
                            onTap: _pickTime,
                            title: Text(
                              'Time',
                              style: TextStyle(color: colours.textPrimary),
                            ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  timeStr,
                                  style: TextStyle(color: colours.accent),
                                ),
                                const SizedBox(width: 4),
                                Icon(
                                  LucideIcons.chevronRight,
                                  size: 16,
                                  color: colours.textTertiary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                      if (_recurrence == MomentRecurrence.once) ...[
                        Divider(height: 1, color: colours.border),
                        Material(
                          type: MaterialType.transparency,
                          child: ListTile(
                            onTap: () => _pickDate(end: true),
                            title: Text(
                              'Ends',
                              style: TextStyle(color: colours.textPrimary),
                            ),
                            subtitle: _endDate == null
                                ? null
                                : Text(
                                    'Ongoing moment',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: colours.textTertiary,
                                    ),
                                  ),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _endDate == null
                                      ? 'Optional'
                                      : _shortDate(_endDate!),
                                  style: TextStyle(
                                    color: _endDate == null
                                        ? colours.textTertiary
                                        : colours.accent,
                                  ),
                                ),
                                if (_endDate == null)
                                  Icon(
                                    LucideIcons.chevronRight,
                                    size: 16,
                                    color: colours.textTertiary,
                                  )
                                else
                                  IconButton(
                                    tooltip: 'Clear end date',
                                    visualDensity: VisualDensity.compact,
                                    onPressed: () =>
                                        setState(() => _endDate = null),
                                    icon: Icon(
                                      LucideIcons.x,
                                      size: 16,
                                      color: colours.textTertiary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: Space.lg),

                // Recurrence
                Text(
                  'REPEATS',
                  style: kairos.typeScale.label.copyWith(
                    color: colours.textTertiary,
                  ),
                ),
                const SizedBox(height: Space.sm),
                Wrap(
                  spacing: Space.sm,
                  runSpacing: Space.sm,
                  children: MomentRecurrence.values.map((option) {
                    return KairosChoiceChip(
                      label: option.label.toUpperCase(),
                      selected: _recurrence == option,
                      onSelected: (_) => setState(() {
                        _recurrence = option;
                        if (option != MomentRecurrence.once) {
                          _endDate = null;
                        }
                      }),
                    );
                  }).toList(),
                ),
                const SizedBox(height: Space.xs),
                Text(
                  _recurrence == MomentRecurrence.once
                      ? 'One date that moves from Next to Now to Then.'
                      : 'The date above is the first occurrence. The countdown '
                            'moves to the next one automatically.',
                  style: kairos.typeScale.caption.copyWith(
                    color: colours.textSecondary,
                  ),
                ),

                const SizedBox(height: Space.lg),

                // Reminder ladder
                Text(
                  'REMINDERS',
                  style: kairos.typeScale.label.copyWith(
                    color: colours.textTertiary,
                  ),
                ),
                const SizedBox(height: Space.sm),
                Wrap(
                  spacing: Space.sm,
                  runSpacing: Space.sm,
                  children:
                      const <(int, String)>[
                        (43200, '30 DAYS'),
                        (10080, '7 DAYS'),
                        (1440, '1 DAY'),
                        (60, '1 HOUR'),
                        (0, 'AT ZERO'),
                      ].map((entry) {
                        final (minutes, label) = entry;
                        return KairosChoiceChip(
                          label: label,
                          selected: _reminders.contains(minutes),
                          onSelected: (selected) => setState(() {
                            if (selected) {
                              _reminders.add(minutes);
                            } else {
                              _reminders.remove(minutes);
                            }
                          }),
                        );
                      }).toList(),
                ),
                const SizedBox(height: Space.xs),
                Text(
                  'One alert per moment per day, at most. Every rung is '
                  'individually switchable.',
                  style: kairos.typeScale.caption.copyWith(
                    color: colours.textSecondary,
                  ),
                ),

                const SizedBox(height: Space.lg),

                // Counting Direction
                Text(
                  'COUNTING DIRECTION',
                  style: kairos.typeScale.label.copyWith(
                    color: colours.textTertiary,
                  ),
                ),
                const SizedBox(height: Space.sm),
                KairosSegmentedControl<MomentDirection>(
                  items: const <MomentDirection, String>{
                    MomentDirection.down: 'Count Down',
                    MomentDirection.up: 'Count Up',
                    MomentDirection.both: 'Both',
                  },
                  selected: _direction,
                  onChanged: (val) => setState(() => _direction = val),
                ),

                const SizedBox(height: Space.lg),

                // Counter Unit / Format
                Text(
                  'COUNTING SCALE',
                  style: kairos.typeScale.label.copyWith(
                    color: colours.textTertiary,
                  ),
                ),
                const SizedBox(height: Space.xs),
                Text(
                  'Drag to read the same moment in any unit, from minutes to '
                  'years.',
                  style: kairos.typeScale.caption.copyWith(
                    color: colours.textSecondary,
                  ),
                ),
                const SizedBox(height: Space.sm),
                SurfaceCard(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                  child: Column(
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Text(
                            'SCALE',
                            style: kairos.typeScale.micro.copyWith(
                              color: colours.textTertiary,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.8,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            _countingModeLabel(_countingMode),
                            style: kairos.typeScale.section.copyWith(
                              color: colours.accent,
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                      SliderTheme(
                        data: SliderTheme.of(context).copyWith(
                          trackHeight: 2,
                          activeTrackColor: colours.accent,
                          inactiveTrackColor: colours.border,
                          thumbColor: colours.accent,
                          overlayColor: colours.accent.withValues(alpha: 0.12),
                          activeTickMarkColor: colours.onAccent,
                          inactiveTickMarkColor: colours.textTertiary,
                          tickMarkShape: const RoundSliderTickMarkShape(
                            tickMarkRadius: 1.5,
                          ),
                          valueIndicatorColor: colours.surfaceElevated,
                          valueIndicatorTextStyle: TextStyle(
                            color: colours.textPrimary,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        child: Slider(
                          value: _scaleIndex.toDouble(),
                          min: 0,
                          max: (_scaleModes.length - 1).toDouble(),
                          divisions: _scaleModes.length - 1,
                          label: _scaleNames[_scaleIndex],
                          onChanged: (value) {
                            final index = value.round();
                            HapticFeedback.selectionClick();
                            setState(() {
                              _scaleIndex = index;
                              _countingMode = _scaleModes[index];
                            });
                          },
                        ),
                      ),
                      Row(
                        children: <Widget>[
                          for (var i = 0; i < _scaleShort.length; i++)
                            Expanded(
                              child: Text(
                                _scaleShort[i],
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 9,
                                  letterSpacing: 0.3,
                                  fontWeight: i == _scaleIndex
                                      ? FontWeight.w800
                                      : FontWeight.w500,
                                  color: i == _scaleIndex
                                      ? colours.accent
                                      : colours.textTertiary,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Space.sm),
                Wrap(
                  spacing: Space.sm,
                  runSpacing: Space.sm,
                  children:
                      const <(CountingMode, String)>[
                        (CountingMode.weekdays, 'WEEKDAYS'),
                        (CountingMode.continuous, 'CONTINUOUS'),
                        (CountingMode.percent, 'PERCENT'),
                        (CountingMode.xOfY, 'X OF Y'),
                      ].map((entry) {
                        final (mode, label) = entry;
                        return KairosChoiceChip(
                          label: label,
                          selected: _countingMode == mode,
                          onSelected: (_) =>
                              setState(() => _countingMode = mode),
                        );
                      }).toList(),
                ),
                if (_countingMode == CountingMode.xOfY) ...[
                  const SizedBox(height: Space.md),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _CountField(
                          controller: _countDone,
                          label: 'Done',
                        ),
                      ),
                      const SizedBox(width: Space.sm),
                      Expanded(
                        child: _CountField(
                          controller: _countTotal,
                          label: 'Total',
                        ),
                      ),
                    ],
                  ),
                ],
                if (_countingMode == CountingMode.percent &&
                    _endDate == null) ...[
                  const SizedBox(height: Space.xs),
                  Text(
                    'Add an end date above to give the percentage a finish line.',
                    style: kairos.typeScale.caption.copyWith(
                      color: colours.warning,
                    ),
                  ),
                ],

                const SizedBox(height: Space.lg),

                // Notes Field
                Text(
                  'NOTES',
                  style: kairos.typeScale.label.copyWith(
                    color: colours.textTertiary,
                  ),
                ),
                const SizedBox(height: Space.sm),
                SurfaceCard(
                  borderRadius: BorderRadius.circular(RadiusTokens.input),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: TextField(
                    controller: _notes,
                    maxLines: 4,
                    style: TextStyle(fontSize: 15, color: colours.textPrimary),
                    decoration: InputDecoration(
                      hintText:
                          'Add private thoughts, tickets, or packing notes...',
                      hintStyle: TextStyle(color: colours.textTertiary),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      fillColor: Colors.transparent,
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ),

                const SizedBox(height: Space.md),
              ],
            ),
          ),

          // Sticky Save Button in Thumb Zone
          Padding(
            padding: const EdgeInsets.only(top: Space.sm, bottom: Space.xs),
            child: PillButton(
              onPressed: _saving ? null : _save,
              label: _editing ? 'Save Changes' : 'Create Moment',
              isLoading: _saving,
              variant: PillButtonVariant.primary,
            ),
          ),
        ],
      ),
    );
  }

  String _countingModeLabel(CountingMode mode) {
    final scaleIndex = _scaleModes.indexOf(mode);
    if (scaleIndex >= 0) return _scaleNames[scaleIndex];
    return switch (mode) {
      CountingMode.seconds => 'Seconds',
      CountingMode.weekdays => 'Weekdays',
      CountingMode.continuous => 'Continuous',
      CountingMode.percent => 'Percent complete',
      CountingMode.xOfY => 'X of Y',
      _ => 'Days',
    };
  }

  String _shortDate(DateTime date) =>
      '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
}

class _CountField extends StatelessWidget {
  const _CountField({required this.controller, required this.label});

  final TextEditingController controller;
  final String label;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    return TextField(
      controller: controller,
      keyboardType: TextInputType.number,
      style: TextStyle(fontSize: 16, color: colours.textPrimary),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: TextStyle(color: colours.textSecondary),
        filled: true,
        fillColor: colours.surface,
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(RadiusTokens.input),
          borderSide: BorderSide(color: colours.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(RadiusTokens.input),
          borderSide: BorderSide(color: colours.accent),
        ),
      ),
    );
  }
}
