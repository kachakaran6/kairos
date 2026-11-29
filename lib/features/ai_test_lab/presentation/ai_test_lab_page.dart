import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/design/radius_tokens.dart';
import '../../../core/design/spacing_tokens.dart';
import '../../../core/theme/theme_extension.dart';
import '../../../core/widgets/depth/depth_button.dart';
import '../../../core/widgets/depth/inset_well.dart';
import '../../../core/widgets/depth/raised_card.dart';
import '../../../core/widgets/kairos_3d_icon.dart';
import '../../../core/widgets/kairos_chips.dart';
import '../../../core/widgets/kairos_scaffold.dart';

/// Developer-only AI Test Lab console inside Kairos.
/// Keeps OpenRouter keys strictly in memory for local dev connectivity checks
/// and never bundles any shared API key in production builds.
class AiTestLabPage extends StatefulWidget {
  const AiTestLabPage({super.key});

  @override
  State<AiTestLabPage> createState() => _AiTestLabPageState();
}

class _AiTestLabPageState extends State<AiTestLabPage> {
  final TextEditingController _apiKeyCtrl = TextEditingController();
  String _selectedPersona = 'minimal_user';
  String _selectedScenario = 'smoke_navigation';
  String _selectedDevice = 'standard_phone';
  String _selectedModel = 'nvidia/nemotron-3-ultra-550b-a55b:free';
  int _maxSteps = 6;

  bool _checking = false;
  String? _healthSummary;

  @override
  void dispose() {
    _apiKeyCtrl.dispose();
    super.dispose();
  }

  Future<void> _testConnectivity() async {
    setState(() {
      _checking = true;
      _healthSummary = null;
    });
    try {
      final client = HttpClient();
      final req = await client.getUrl(
        Uri.parse('https://openrouter.ai/api/v1/models'),
      );
      final resp = await req.close();
      final body = await resp.transform(utf8.decoder).join();
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      final count = (decoded['data'] as List<dynamic>? ?? const []).length;
      if (mounted) {
        setState(
          () => _healthSummary =
              'Connected to OpenRouter ($count models available).',
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _healthSummary = 'Connection failed: $e');
      }
    } finally {
      if (mounted) setState(() => _checking = false);
    }
  }

  String get _cliCommand =>
      'python -m qa.ai_test_lab.engine.runner '
      '--persona $_selectedPersona '
      '--scenario $_selectedScenario '
      '--max-steps $_maxSteps';

  @override
  Widget build(BuildContext context) {
    final kairos = KairosTheme.of(context);
    final colours = kairos.colours;

    return KairosScaffold(
      title: 'AI Test Lab',
      subtitle: 'Developer QA · OpenRouter',
      showBackButton: true,
      body: ListView(
        padding: const EdgeInsets.symmetric(vertical: Space.md),
        children: <Widget>[
          // Overview Card
          RaisedCard(
            padding: const EdgeInsets.all(Space.lg),
            child: Row(
              children: <Widget>[
                const Kairos3DIcon(
                  name: KairosIconName.shield,
                  size: 28,
                  showTile: true,
                  tileSize: 52,
                ),
                const SizedBox(width: Space.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        'Kairos AI Test Lab',
                        style: kairos.typeScale.section.copyWith(
                          color: colours.textPrimary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Autonomous exploratory, visual, and accessibility testing via OpenRouter.',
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

          // New Testing Run Configuration
          Text(
            'NEW TESTING RUN',
            style: kairos.typeScale.label.copyWith(color: colours.textTertiary),
          ),
          const SizedBox(height: Space.sm),
          RaisedCard(
            padding: const EdgeInsets.all(Space.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Persona',
                  style: kairos.typeScale.caption.copyWith(
                    color: colours.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: Space.xs),
                Wrap(
                  spacing: Space.xs,
                  runSpacing: Space.xs,
                  children:
                      const <String>[
                        'minimal_user',
                        'power_user',
                        'accessibility_user',
                        'dark_mode_user',
                        'traveler',
                        'edge_case_tester',
                      ].map((p) {
                        return KairosChoiceChip(
                          label: p,
                          selected: _selectedPersona == p,
                          onSelected: (_) =>
                              setState(() => _selectedPersona = p),
                        );
                      }).toList(),
                ),
                const SizedBox(height: Space.md),
                Text(
                  'Scenario',
                  style: kairos.typeScale.caption.copyWith(
                    color: colours.textSecondary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: Space.xs),
                Wrap(
                  spacing: Space.xs,
                  runSpacing: Space.xs,
                  children:
                      const <String>[
                        'smoke_navigation',
                        'alarm_lifecycle',
                        'moments_crud',
                        'instruments_timer_stopwatch_focus',
                        'world_clock_and_settings',
                      ].map((s) {
                        return KairosChoiceChip(
                          label: s,
                          selected: _selectedScenario == s,
                          onSelected: (_) =>
                              setState(() => _selectedScenario = s),
                        );
                      }).toList(),
                ),
                const SizedBox(height: Space.md),
                Text(
                  'Device Profile: $_selectedDevice · Steps: $_maxSteps',
                  style: kairos.typeScale.caption.copyWith(
                    color: colours.textSecondary,
                  ),
                ),
                const SizedBox(height: Space.sm),
                InsetWell(
                  padding: const EdgeInsets.all(Space.sm),
                  child: SelectableText(
                    _cliCommand,
                    style: kairos.typeScale.caption.copyWith(
                      fontFamily: 'monospace',
                      color: colours.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(height: Space.sm),
                DepthButton(
                  onPressed: () {
                    Clipboard.setData(ClipboardData(text: _cliCommand));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('CLI command copied')),
                    );
                  },
                  label: 'Copy Runner Command',
                  variant: DepthButtonVariant.primary,
                  height: 48,
                ),
              ],
            ),
          ),

          const SizedBox(height: Space.lg),

          // Model Settings
          Text(
            'MODEL SETTINGS',
            style: kairos.typeScale.label.copyWith(color: colours.textTertiary),
          ),
          const SizedBox(height: Space.sm),
          RaisedCard(
            padding: const EdgeInsets.all(Space.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Reasoning: $_selectedModel',
                  style: kairos.typeScale.caption.copyWith(
                    color: colours.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Vision: nvidia/nemotron-3.5-super-vl:free · Fallback: openrouter/free',
                  style: kairos.typeScale.caption.copyWith(
                    color: colours.textSecondary,
                  ),
                ),
                const SizedBox(height: Space.sm),
                InsetWell(
                  borderRadius: BorderRadius.circular(RadiusTokens.input),
                  padding: const EdgeInsets.symmetric(horizontal: Space.md),
                  child: TextField(
                    controller: _apiKeyCtrl,
                    obscureText: true,
                    decoration: const InputDecoration(
                      hintText: 'Local dev OPENROUTER_API_KEY (in-memory only)',
                      border: InputBorder.none,
                    ),
                  ),
                ),
                const SizedBox(height: Space.sm),
                DepthButton(
                  onPressed: _checking ? null : _testConnectivity,
                  isLoading: _checking,
                  label: 'Test OpenRouter Connectivity',
                  variant: DepthButtonVariant.secondary,
                  height: 48,
                ),
                if (_healthSummary != null) ...<Widget>[
                  const SizedBox(height: Space.sm),
                  Text(
                    _healthSummary!,
                    style: kairos.typeScale.caption.copyWith(
                      color: colours.accent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: Space.xl),
        ],
      ),
    );
  }
}
