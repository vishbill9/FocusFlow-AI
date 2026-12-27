import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/focusflow_widgets.dart';
import '../../ai_coach/domain/ai_models.dart';
import '../../ai_coach/presentation/ai_coach_controller.dart';
import '../../biometrics/domain/biometric_models.dart';
import 'focus_controller.dart';

/// SCREEN 09 – Session Completion
class SessionCompletionScreen extends ConsumerStatefulWidget {
  const SessionCompletionScreen({super.key});

  @override
  ConsumerState<SessionCompletionScreen> createState() =>
      _SessionCompletionScreenState();
}

class _SessionCompletionScreenState
    extends ConsumerState<SessionCompletionScreen> {
  AiInsight? _insight;
  bool _loadingInsight = false;

  Future<void> _requestSummary() async {
    final focus = ref.read(activeFocusProvider);
    final session = focus.lastCompletedSession;
    if (session == null) return;
    setState(() => _loadingInsight = true);
    final insight = await ref
        .read(aiCoachProvider.notifier)
        .generateSummaryForSession(
          session: session,
          readings: focus.lastCompletedReadings,
        );
    if (!mounted) return;
    setState(() {
      _insight = insight;
      _loadingInsight = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final focus = ref.watch(activeFocusProvider);
    final session = focus.lastCompletedSession;
    final readings = focus.lastCompletedReadings;
    final usable = readings.where((r) => r.signalQuality.isUsable).toList();
    final pulses = usable.map((r) => r.pulse).whereType<double>().toList();
    final breathings =
        usable.map((r) => r.breathingRate).whereType<double>().toList();
    final avgPulse = pulses.isEmpty
        ? null
        : pulses.reduce((a, b) => a + b) / pulses.length;
    final avgBreathing = breathings.isEmpty
        ? null
        : breathings.reduce((a, b) => a + b) / breathings.length;

    return Scaffold(
      appBar: AppBar(title: const Text('Session Summary')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: [
            GlassCard(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF192B3E), Color(0xFF141B2D)],
              ),
              child: Column(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      session?.completed == true
                          ? Icons.check_circle_rounded
                          : Icons.flag_rounded,
                      color: AppColors.success,
                      size: 32,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    session?.completed == true
                        ? 'Session Complete'
                        : 'Session Recorded',
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    session?.sessionName ?? 'Focus Session',
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 18),
                  Row(
                    children: [
                      Expanded(
                        child: MetricTile(
                          label: 'Target',
                          value: '${session?.targetDurationMin ?? 0}',
                          unit: 'min',
                          icon: Icons.timer_outlined,
                          accentColor: AppColors.accentPrimary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MetricTile(
                          label: 'Focused',
                          value: Formatters.formatDurationMinutes(
                            session?.actualDurationSec ?? 0,
                          ),
                          unit: '',
                          icon: Icons.bolt_rounded,
                          accentColor: AppColors.accentSecondary,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: MetricTile(
                          label: 'Breaks',
                          value: '${session?.breaksTaken ?? 0}',
                          unit: '',
                          icon: Icons.coffee_outlined,
                          accentColor: AppColors.warning,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Biometric summary (only genuine/usable readings; honest empty state)
            GlassCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Available Biometric Summary',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (session?.usedDemoMode == true)
                        const StatusPill(
                          label: 'Demo',
                          color: AppColors.warning,
                          showDot: false,
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  if (usable.isEmpty)
                    Text(
                      'No usable biometric readings were recorded during this session. Timer stats remain saved.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    )
                  else ...[
                    Row(
                      children: [
                        Expanded(
                          child: MetricTile(
                            label: 'Avg Pulse',
                            value: Formatters.formatMetric(avgPulse),
                            unit: 'BPM',
                            icon: Icons.favorite_rounded,
                            accentColor: AppColors.danger,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: MetricTile(
                            label: 'Avg Breathing',
                            value: Formatters.formatMetric(
                              avgBreathing,
                              decimals: 1,
                            ),
                            unit: 'br/m',
                            icon: Icons.air_rounded,
                            accentColor: AppColors.accentSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Calculated from ${usable.length} usable reading(s). Biometric changes do not prove improved or reduced concentration.',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 11.5,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            if (_insight != null)
              GlassCard(
                borderColor: AppColors.accentPrimary.withValues(alpha: 0.45),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          color: AppColors.accentPrimary,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _insight!.aiMade
                                ? 'AI Session Summary'
                                : 'Session Summary',
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        if (_insight!.aiMade)
                          TextButton(
                            onPressed: _loadingInsight ? null : _requestSummary,
                            child: const Text('Regenerate'),
                          ),
                      ],
                    ),
                    Text(
                      _insight!.aiMade
                          ? 'AI-made${_insight!.model != null ? ' (${_insight!.model})' : ''} from your session totals, never video. ${_insight!.disclaimer}'
                          : 'Made on your phone from your session numbers. ${_insight!.disclaimer}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 11.5,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _insight!.summary,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    if (_insight!.patterns.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      for (final p in _insight!.patterns)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '• $p',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                    ],
                    if (_insight!.recommendations.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      const Text(
                        'Practical Next Steps',
                        style: TextStyle(
                          color: AppColors.accentSecondary,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 4),
                      for (final r in _insight!.recommendations)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            '• $r',
                            style: Theme.of(context).textTheme.bodyMedium,
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 16),
            // Session timeline
            if (focus.timeline.isNotEmpty)
              GlassCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Session Timeline',
                      style: TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 15.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final event in focus.timeline)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppColors.accentSecondary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                '${event.label} — ${event.detail}',
                                style: const TextStyle(
                                  color: AppColors.textPrimary,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            Text(
                              Formatters.formatTimestamp(event.timestamp),
                              style: const TextStyle(
                                color: AppColors.textMuted,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            GradientButton(
              label: 'View AI Summary',
              icon: Icons.auto_awesome_rounded,
              isLoading: _loadingInsight,
              onPressed: _requestSummary,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => context.go('/focus'),
                    child: const Text('Start Another'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => context.go('/home'),
                    child: const Text('Return Home'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
