import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/focusflow_widgets.dart';
import '../../settings/presentation/settings_controller.dart';
import '../domain/focus_models.dart';
import 'focus_controller.dart';

/// SCREEN 06 – Focus Session Setup
class FocusSetupScreen extends ConsumerStatefulWidget {
  const FocusSetupScreen({super.key});

  @override
  ConsumerState<FocusSetupScreen> createState() => _FocusSetupScreenState();
}

class _FocusSetupScreenState extends ConsumerState<FocusSetupScreen> {
  final _nameController = TextEditingController(text: 'Deep Work Block');
  final _customDurationController = TextEditingController(text: '35');

  int _focusMinutes = 25;
  int _shortBreakMinutes = 5;
  int _longBreakMinutes = 15;
  bool _biometricAdaptation = true;
  bool _aiRecommendations = true;
  bool _usingCustom = false;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _focusMinutes = settings.defaultFocusMinutes;
    _shortBreakMinutes = settings.defaultShortBreakMinutes;
    _longBreakMinutes = settings.defaultLongBreakMinutes;
    _aiRecommendations = settings.aiDataSharingEnabled;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _customDurationController.dispose();
    super.dispose();
  }

  void _start() {
    final parsedCustom = int.tryParse(_customDurationController.text.trim());
    final duration = _usingCustom
        ? (parsedCustom != null && parsedCustom >= 1 && parsedCustom <= 180
            ? parsedCustom
            : 25)
        : _focusMinutes;

    final config = FocusSessionConfig(
      sessionName: _nameController.text.trim().isEmpty
          ? 'Focus Session'
          : _nameController.text.trim(),
      focusDurationMin: duration,
      shortBreakMin: _shortBreakMinutes,
      longBreakMin: _longBreakMinutes,
      biometricAdaptationEnabled: _biometricAdaptation,
      aiRecommendationsEnabled: _aiRecommendations,
    );

    ref.read(activeFocusProvider.notifier).startSession(config);
    context.push('/focus/active');
  }

  @override
  Widget build(BuildContext context) {
    const presets = AppConstants.focusDurationPresetsMin;
    return Scaffold(
      appBar: AppBar(title: const Text('Focus Setup')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            Text(
              'Configure your session',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'Your timer always runs independently — even offline or without camera monitoring.',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
            const SizedBox(height: 20),
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Session Name',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(
                      hintText: 'e.g., Exam Prep, Feature Build',
                    ),
                  ),
                  const SizedBox(height: 20),
                  const Text(
                    'Focus Duration',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final min in presets)
                        ChoiceChip(
                          label: Text('$min min'),
                          selected: !_usingCustom && _focusMinutes == min,
                          onSelected: (_) => setState(() {
                            _usingCustom = false;
                            _focusMinutes = min;
                          }),
                          selectedColor:
                              AppColors.accentPrimary.withValues(alpha: 0.25),
                          side: BorderSide(
                            color: !_usingCustom && _focusMinutes == min
                                ? AppColors.accentPrimary
                                : AppColors.borderSubtle,
                          ),
                        ),
                      ChoiceChip(
                        label: const Text('Custom'),
                        selected: _usingCustom,
                        onSelected: (_) => setState(() => _usingCustom = true),
                        selectedColor:
                            AppColors.accentSecondary.withValues(alpha: 0.22),
                        side: BorderSide(
                          color: _usingCustom
                              ? AppColors.accentSecondary
                              : AppColors.borderSubtle,
                        ),
                      ),
                    ],
                  ),
                  if (_usingCustom) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _customDurationController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Custom minutes (1–180)',
                        suffixText: 'min',
                      ),
                    ),
                  ],
                  const SizedBox(height: 20),
                  _SliderRow(
                    label: 'Short Break',
                    value: _shortBreakMinutes,
                    min: 1,
                    max: 15,
                    onChanged: (v) => setState(() => _shortBreakMinutes = v),
                  ),
                  const SizedBox(height: 12),
                  _SliderRow(
                    label: 'Long Break',
                    value: _longBreakMinutes,
                    min: 10,
                    max: 30,
                    onChanged: (v) => setState(() => _longBreakMinutes = v),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            GlassCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              child: Column(
                children: [
                  SwitchListTile(
                    value: _biometricAdaptation,
                    onChanged: (v) => setState(() => _biometricAdaptation = v),
                    title: const Text(
                      'Enable Biometric Adaptation',
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Suggest optional breaks using valid SmartSpectra readings.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ),
                  const Divider(height: 1, color: AppColors.borderSubtle),
                  SwitchListTile(
                    value: _aiRecommendations,
                    onChanged: (v) => setState(() => _aiRecommendations = v),
                    title: const Text(
                      'Enable AI Recommendations',
                      style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600),
                    ),
                    subtitle: const Text(
                      'Generate post-session summaries when AI consent is active.',
                      style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 22),
            GradientButton(
              label: 'START SESSION',
              icon: Icons.play_arrow_rounded,
              onPressed: _start,
            ),
          ],
        ),
      ),
    );
  }
}

class _SliderRow extends StatelessWidget {
  const _SliderRow({
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              '$value min',
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        Slider(
          value: value.toDouble(),
          min: min.toDouble(),
          max: max.toDouble(),
          divisions: max - min,
          activeColor: AppColors.accentSecondary,
          onChanged: (v) => onChanged(v.round()),
        ),
      ],
    );
  }
}
