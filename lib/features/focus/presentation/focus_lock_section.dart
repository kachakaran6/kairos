import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/radius_tokens.dart';
import '../../../core/design/spacing_tokens.dart';
import '../../../core/theme/theme_extension.dart';
import '../../../core/widgets/depth/raised_card.dart';
import 'focus_lock_controller.dart';

class _KnownDistractionApp {
  const _KnownDistractionApp(this.packageName, this.label);
  final String packageName;
  final String label;
}

const List<_KnownDistractionApp> _kDistractionApps = <_KnownDistractionApp>[
  _KnownDistractionApp('com.whatsapp', 'WhatsApp'),
  _KnownDistractionApp('com.instagram.android', 'Instagram'),
  _KnownDistractionApp('com.google.android.youtube', 'YouTube'),
  _KnownDistractionApp('com.twitter.android', 'X / Twitter'),
  _KnownDistractionApp('com.facebook.katana', 'Facebook'),
  _KnownDistractionApp('com.reddit.frontpage', 'Reddit'),
];

class FocusLockSection extends ConsumerStatefulWidget {
  const FocusLockSection({super.key});

  @override
  ConsumerState<FocusLockSection> createState() => _FocusLockSectionState();
}

class _FocusLockSectionState extends ConsumerState<FocusLockSection>
    with WidgetsBindingObserver {
  final TextEditingController _vipController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _vipController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      ref.read(focusLockProvider.notifier).refreshPermissions();
    }
  }

  Future<void> _showAccessibilityDisclosure(FocusLockNotifier notifier) async {
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('Accessibility Service Disclosure'),
        content: const Text(
          'Kairos Focus Lock uses the Android AccessibilityService API only to detect when you open an app you chose to block during an active Focus Lock session, so it can display the Focus Lock screen.\n\n'
          '• No personal or sensitive data is collected or shared.\n'
          '• Screen content and keystrokes are never read.\n'
          '• All checks stay 100% local on your device.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Decline'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Accept & Continue'),
          ),
        ],
      ),
    );
    if (accepted == true) {
      await notifier.openAccessibilitySettings();
    }
  }

  String _formatMinutes(int totalMin) {
    final h = (totalMin ~/ 60).toString().padLeft(2, '0');
    final m = (totalMin % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  Future<void> _pickTime({required bool isStart}) async {
    final lock = ref.read(focusLockProvider);
    final currentMin = isStart
        ? lock.scheduleStartMinutes
        : lock.scheduleEndMinutes;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: currentMin ~/ 60, minute: currentMin % 60),
    );
    if (picked == null) return;
    final mins = picked.hour * 60 + picked.minute;
    await ref
        .read(focusLockProvider.notifier)
        .setSchedule(
          enabled: lock.scheduleEnabled,
          startMinutes: isStart ? mins : null,
          endMinutes: isStart ? null : mins,
        );
  }

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    final lock = ref.watch(focusLockProvider);
    final notifier = ref.read(focusLockProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const SizedBox(height: Space.lg),
        RaisedCard(
          padding: const EdgeInsets.all(Space.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Icon(
                    lock.lockActive ? Icons.lock : Icons.lock_open,
                    color: lock.lockActive
                        ? colours.accent
                        : colours.textSecondary,
                  ),
                  const SizedBox(width: Space.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Deep Focus Lock',
                          style: kairos.typeScale.title.copyWith(
                            color: colours.textPrimary,
                          ),
                        ),
                        Text(
                          lock.lockActive
                              ? 'Active — distractions blocked'
                              : 'Lock distracting apps & silence notifications',
                          style: kairos.typeScale.caption.copyWith(
                            color: colours.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: lock.lockActive,
                    onChanged: (_) => notifier.toggleLock(),
                  ),
                ],
              ),
              const SizedBox(height: Space.md),
              Text(
                'ALLOW THROUGH',
                style: kairos.typeScale.label.copyWith(
                  color: colours.textSecondary,
                ),
              ),
              const SizedBox(height: Space.xs),
              Wrap(
                spacing: Space.xs,
                runSpacing: Space.xs,
                children: FocusLockMode.values.map((m) {
                  final selected = lock.mode == m;
                  return ChoiceChip(
                    label: Text(m.label),
                    selected: selected,
                    onSelected: (_) => notifier.setMode(m),
                  );
                }).toList(),
              ),
              const SizedBox(height: Space.xs),
              Text(
                lock.mode.subtitle,
                style: kairos.typeScale.caption.copyWith(
                  color: colours.textSecondary,
                ),
              ),
              const SizedBox(height: Space.md),
              Text(
                'BLOCKED APPS',
                style: kairos.typeScale.label.copyWith(
                  color: colours.textSecondary,
                ),
              ),
              const SizedBox(height: Space.xs),
              Wrap(
                spacing: Space.xs,
                runSpacing: Space.xs,
                children: _kDistractionApps.map((app) {
                  final blocked = lock.blockedPackages.contains(
                    app.packageName,
                  );
                  return FilterChip(
                    label: Text(app.label),
                    selected: blocked,
                    onSelected: (_) =>
                        notifier.toggleBlockedPackage(app.packageName),
                  );
                }).toList(),
              ),
              const SizedBox(height: Space.md),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Selected WhatsApp Contacts Only',
                  style: kairos.typeScale.body.copyWith(
                    color: colours.textPrimary,
                  ),
                ),
                subtitle: Text(
                  'Suppress all WhatsApp notifications except VIPs',
                  style: kairos.typeScale.caption.copyWith(
                    color: colours.textSecondary,
                  ),
                ),
                value: lock.whatsappVipOnly,
                onChanged: (v) => notifier.setWhatsappVipOnly(v),
              ),
              if (lock.whatsappVipOnly) ...<Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _vipController,
                        decoration: const InputDecoration(
                          hintText: 'VIP contact name (e.g. Mom, Boss)',
                          isDense: true,
                        ),
                        onSubmitted: (v) {
                          notifier.addVipContact(v);
                          _vipController.clear();
                        },
                      ),
                    ),
                    const SizedBox(width: Space.xs),
                    FilledButton(
                      onPressed: () {
                        notifier.addVipContact(_vipController.text);
                        _vipController.clear();
                      },
                      child: const Text('Add'),
                    ),
                  ],
                ),
                const SizedBox(height: Space.xs),
                Wrap(
                  spacing: Space.xs,
                  children: lock.vipContacts.map((c) {
                    return InputChip(
                      label: Text(c),
                      onDeleted: () => notifier.removeVipContact(c),
                    );
                  }).toList(),
                ),
                const SizedBox(height: Space.xs),
                Text(
                  'Note: WhatsApp must show sender names in notifications (hidden-sender / locked-chat previews are muted).',
                  style: kairos.typeScale.caption.copyWith(
                    color: colours.textSecondary,
                  ),
                ),
              ],
              const SizedBox(height: Space.md),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(
                  'Office Hours Schedule',
                  style: kairos.typeScale.body.copyWith(
                    color: colours.textPrimary,
                  ),
                ),
                subtitle: Text(
                  '${_formatMinutes(lock.scheduleStartMinutes)} – ${_formatMinutes(lock.scheduleEndMinutes)}',
                  style: kairos.typeScale.caption.copyWith(
                    color: colours.textSecondary,
                  ),
                ),
                value: lock.scheduleEnabled,
                onChanged: (v) => notifier.setSchedule(enabled: v),
              ),
              if (lock.scheduleEnabled)
                Row(
                  children: <Widget>[
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _pickTime(isStart: true),
                        child: Text(
                          'Start: ${_formatMinutes(lock.scheduleStartMinutes)}',
                        ),
                      ),
                    ),
                    const SizedBox(width: Space.sm),
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => _pickTime(isStart: false),
                        child: Text(
                          'End: ${_formatMinutes(lock.scheduleEndMinutes)}',
                        ),
                      ),
                    ),
                  ],
                ),
              const SizedBox(height: Space.md),
              Text(
                'UNLOCK FRICTION CHALLENGE',
                style: kairos.typeScale.label.copyWith(
                  color: colours.textSecondary,
                ),
              ),
              const SizedBox(height: Space.xs),
              Wrap(
                spacing: Space.xs,
                runSpacing: Space.xs,
                children: FocusChallengeType.values.map((c) {
                  return ChoiceChip(
                    label: Text(c.label),
                    selected: lock.challengeType == c,
                    onSelected: (_) => notifier.setChallengeType(c),
                  );
                }).toList(),
              ),
              const SizedBox(height: Space.md),
              Container(
                padding: const EdgeInsets.all(Space.sm),
                decoration: BoxDecoration(
                  color: colours.surface.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(RadiusTokens.md),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'ANDROID PERMISSIONS',
                      style: kairos.typeScale.label.copyWith(
                        color: colours.textSecondary,
                      ),
                    ),
                    const SizedBox(height: Space.xs),
                    _PermissionRow(
                      label: 'Do Not Disturb (Calls/SMS)',
                      granted: lock.dndGranted,
                      onGrant: notifier.openDndSettings,
                    ),
                    _PermissionRow(
                      label: 'App Blocker (Accessibility)',
                      granted: lock.accessibilityGranted,
                      onGrant: () => _showAccessibilityDisclosure(notifier),
                    ),
                    _PermissionRow(
                      label: 'WhatsApp VIP Filter',
                      granted: lock.notificationListenerGranted,
                      onGrant: notifier.openNotificationListenerSettings,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _PermissionRow extends StatelessWidget {
  const _PermissionRow({
    required this.label,
    required this.granted,
    required this.onGrant,
  });

  final String label;
  final bool granted;
  final VoidCallback onGrant;

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;
    return Row(
      children: <Widget>[
        Icon(
          granted ? Icons.check_circle : Icons.radio_button_unchecked,
          size: 18,
          color: granted ? colours.accent : colours.textSecondary,
        ),
        const SizedBox(width: Space.xs),
        Expanded(
          child: Text(
            label,
            style: kairos.typeScale.caption.copyWith(
              color: colours.textPrimary,
            ),
          ),
        ),
        if (!granted)
          TextButton(onPressed: onGrant, child: const Text('Grant')),
      ],
    );
  }
}
