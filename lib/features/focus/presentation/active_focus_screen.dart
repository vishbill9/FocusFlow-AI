import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/focusflow_widgets.dart';
import '../../adaptive_engine/domain/adaptive_models.dart';
import '../../biometrics/domain/biometric_models.dart';
import '../../biometrics/presentation/biometric_controller.dart';
import '../domain/focus_models.dart';
import 'focus_controller.dart';

/// SCREEN 07 – Active Focus Session (Primary Product Experience)
class ActiveFocusScreen extends ConsumerWidget {
  const ActiveFocusScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final focus = ref.watch(activeFocusProvider);
    final controller = ref.read(activeFocusProvider.notifier);
    final bio = ref.watch(biometricControllerProvider);
    final reading = bio.latestReading;
    final rec = focus.recommendation;

    ref.listen<ActiveFocusState>(activeFocusProvider, (prev, next) {
      if (prev?.phase != SessionPhase.completed &&
          next.phase == SessionPhase.completed &&
          context.mounted) {
        context.pushReplacement('/focus/summary');
      }
    });

    final ringColor = focus.phase == SessionPhase.shortBreak ||
            focus.phase == SessionPhase.longBreak
        ? AppColors.accentSecondary
        : focus.phase == SessionPhase.paused
            ? AppColors.warning
            : AppColors.accentPrimary;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              focus.config.sessionName,
              style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
            ),
            Text(
              '${focus.phase.label} · Elapsed ${Formatters.formatTimer(focus.elapsedFocusSeconds)}',
              style: const TextStyle(
                fontSize: 11.5,
                color: AppColors.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Guided Breathing',
            icon: const Icon(Icons.self_improvement_rounded),
            onPressed: () => context.push('/focus/breathing'),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 24),
          children: [
            if (bio.demoModeActive)
              DemoModeBanner(
                onDisable: () =>
                    ref.read(biometricControllerProvider.notifier).setDemoMode(false),
              ),
            // Large circular countdown timer
            Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: SizedBox(
                  width: 248,
                  height: 248,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      SizedBox(
                        width: 248,
                        height: 248,
                        child: CircularProgressIndicator(
                          value: 1.0,
                          strokeWidth: 14,
                          color: AppColors.backgroundSecondary,
                        ),
                      ),
                      SizedBox(
                        width: 248,
                        height: 248,
                        child: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0, end: focus.progress),
                          duration: const Duration(milliseconds: 500),
                          builder: (context, value, _) {
                            return CircularProgressIndicator(
                              value: value,
                              strokeWidth: 14,
                              backgroundColor: AppColors.borderSubtle,
                              valueColor: AlwaysStoppedAnimation<Color>(ringColor),
                              strokeCap: StrokeCap.round,
                            );
                          },
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          StatusPill(
                            label: focus.phase.label,
                            color: ringColor,
                          ),
                          const SizedBox(height: 14),
                          Text(
                            Formatters.formatTimer(focus.remainingSeconds),
                            style: const TextStyle(
                              color: AppColors.textPrimary,
                              fontSize: 48,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1.5,
                              fontFeatures: [FontFeature.tabularFigures()],
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Target ${focus.config.focusDurationMin} min',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            // Live biometric monitoring strip
            GlassCard(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Expanded(
                    child: _LiveStripStat(
                      icon: Icons.favorite_rounded,
                      color: AppColors.danger,
                      label: 'Pulse',
                      value: reading?.pulse != null
                          ? '${reading!.pulse!.toStringAsFixed(0)} BPM'
                          : '--',
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 34,
                    color: AppColors.borderSubtle,
                  ),
                  Expanded(
                    child: _LiveStripStat(
                      icon: Icons.air_rounded,
                      color: AppColors.accentSecondary,
                      label: 'Breathing',
                      value: reading?.breathingRate != null
                          ? '${reading!.breathingRate!.toStringAsFixed(1)} /m'
                          : '--',
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 34,
                    color: AppColors.borderSubtle,
                  ),
                  Expanded(
                    child: _LiveStripStat(
                      icon: Icons.signal_cellular_alt_rounded,
                      color: bio.signalQuality.isUsable
                          ? AppColors.success
                          : AppColors.warning,
                      label: 'Signal',
                      value: bio.signalQuality.label,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            // Adaptive recommendation card (NEVER auto-interrupts user)
            if (rec != null) _AdaptiveRecommendationCard(
              recommendation: rec,
              onTakeBreak: controller.startShortBreak,
              onOpenBreathing: () => context.push('/focus/breathing'),
              onCheckCamera: () => context.go('/monitor'),
              onDismiss: controller.dismissRecommendation,
            ),
            const SizedBox(height: 20),
            // Controls
            Row(
              children: [
                Expanded(
                  child: GradientButton(
                    label: focus.phase == SessionPhase.paused
                        ? 'Resume'
                        : 'Pause',
                    icon: focus.phase == SessionPhase.paused
                        ? Icons.play_arrow_rounded
                        : Icons.pause_rounded,
                    onPressed: () {
                      if (focus.phase == SessionPhase.paused) {
                        controller.resumeSession();
                      } else {
                        controller.pauseSession();
                      }
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () async {
                      await controller.finishSession(
                        completed: focus.elapsedFocusSeconds >=
                            focus.config.focusDurationMin * 60,
                      );
                    },
                    icon: const Icon(Icons.stop_circle_outlined, size: 20),
                    label: const Text('End Session'),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: const BorderSide(color: AppColors.danger),
                      foregroundColor: AppColors.danger,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const NonMedicalDisclaimer(
              text:
                  'Adaptive cues are optional wellbeing prompts and never medical advice. FocusFlow never automatically stops your work.',
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveStripStat extends StatelessWidget {
  const _LiveStripStat({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color color;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(
                color: AppColors.textMuted,
                fontSize: 11,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 14,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}

class _AdaptiveRecommendationCard extends StatelessWidget {
  const _AdaptiveRecommendationCard({
    required this.recommendation,
    required this.onTakeBreak,
    required this.onOpenBreathing,
    required this.onCheckCamera,
    required this.onDismiss,
  });

  final AdaptiveRecommendation recommendation;
  final VoidCallback onTakeBreak;
  final VoidCallback onOpenBreathing;
  final VoidCallback onCheckCamera;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final (IconData icon, Color accent) = switch (recommendation.type) {
      AdaptiveActionType.continueSession => (
          Icons.check_circle_outline_rounded,
          AppColors.success,
        ),
      AdaptiveActionType.suggestBreak => (
          Icons.coffee_outlined,
          AppColors.warning,
        ),
      AdaptiveActionType.offerBreathing => (
          Icons.air_rounded,
          AppColors.accentSecondary,
        ),
      AdaptiveActionType.adjustCamera => (
          Icons.camera_front_outlined,
          AppColors.warning,
        ),
      AdaptiveActionType.insufficientData => (
          Icons.hourglass_top_rounded,
          AppColors.textSecondary,
        ),
    };

    return GlassCard(
      borderColor: accent.withValues(alpha: 0.45),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: accent, size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  recommendation.title,
                  style: TextStyle(
                    color: AppColors.textPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (recommendation.isDemoBased)
                const StatusPill(
                  label: 'Demo',
                  color: AppColors.warning,
                  showDot: false,
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            recommendation.message,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          if (recommendation.isActionable) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (recommendation.type == AdaptiveActionType.suggestBreak)
                  ElevatedButton(
                    onPressed: onTakeBreak,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                    ),
                    child: const Text('Take Short Break'),
                  ),
                if (recommendation.type == AdaptiveActionType.offerBreathing)
                  ElevatedButton(
                    onPressed: onOpenBreathing,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accentSecondary,
                      foregroundColor: AppColors.backgroundPrimary,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                    ),
                    child: const Text('Start Breathing'),
                  ),
                if (recommendation.type == AdaptiveActionType.adjustCamera)
                  OutlinedButton(
                    onPressed: onCheckCamera,
                    child: const Text('Check Camera'),
                  ),
                TextButton(
                  onPressed: onDismiss,
                  child: const Text('Keep Focusing'),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
