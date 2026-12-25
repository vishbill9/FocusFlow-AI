import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/focusflow_widgets.dart';
import '../../analytics/data/analytics_repository.dart';
import '../../biometrics/domain/biometric_models.dart';
import '../../biometrics/presentation/biometric_controller.dart';
import '../../focus/presentation/focus_controller.dart';

/// SCREEN 04 – Home Dashboard
class HomeDashboardScreen extends ConsumerWidget {
  const HomeDashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bio = ref.watch(biometricControllerProvider);
    final analyticsAsync = ref.watch(analyticsSummaryProvider);
    final historyAsync = ref.watch(focusHistoryProvider);
    final analytics =
        analyticsAsync.valueOrNull ?? const AnalyticsSummary.empty();
    final sessions = historyAsync.valueOrNull ?? const [];

    final focusScore = _computeFocusScore(
      dailyFocusSec: analytics.dailyFocusSec,
      completedToday: analytics.dailySessionsCompleted,
    );
    final streak = _computeStreak(sessions);
    final reading = bio.latestReading;

    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
          children: [
            Row(
              children: [
                const FocusFlowLogo(size: 38),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'FocusFlow AI',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        Formatters.formatGreeting(DateTime.now()),
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                    ],
                  ),
                ),
                InkWell(
                  onTap: () => context.push('/settings'),
                  borderRadius: BorderRadius.circular(999),
                  child: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceElevated,
                      shape: BoxShape.circle,
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: const Icon(
                      Icons.person_outline_rounded,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            if (bio.demoModeActive)
              DemoModeBanner(
                onDisable: () =>
                    ref.read(biometricControllerProvider.notifier).setDemoMode(false),
              ),
            // Today's Focus Score hero card
            GlassCard(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [Color(0xFF211C4A), Color(0xFF141B2D)],
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 92,
                    height: 92,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        CircularProgressIndicator(
                          value: focusScore / 100.0,
                          strokeWidth: 8,
                          backgroundColor: AppColors.borderSubtle,
                          valueColor: const AlwaysStoppedAnimation<Color>(
                            AppColors.accentSecondary,
                          ),
                          strokeCap: StrokeCap.round,
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              focusScore > 0 ? '$focusScore' : '--',
                              style: const TextStyle(
                                color: AppColors.textPrimary,
                                fontSize: 24,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Text(
                              'Score',
                              style: TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 18),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          "Today's Focus Score",
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 14,
                          runSpacing: 8,
                          children: [
                            _MiniStat(
                              label: 'Focus Time',
                              value: Formatters.formatDurationMinutes(
                                analytics.dailyFocusSec,
                              ),
                            ),
                            _MiniStat(
                              label: 'Sessions',
                              value: '${analytics.dailySessionsCompleted}',
                            ),
                            _MiniStat(
                              label: 'Streak',
                              value: '$streak d',
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            GradientButton(
              label: 'START FOCUS SESSION',
              icon: Icons.play_arrow_rounded,
              onPressed: () => context.go('/focus'),
            ),
            const SizedBox(height: 18),
            // Biometric overview card (HONEST EMPTY STATE when no SDK reading exists)
            GlassCard(
              onTap: () => context.go('/monitor'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Biometric Overview',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      StatusPill(
                        label: bio.userFacingStateLabel,
                        color: bio.demoModeActive
                            ? AppColors.warning
                            : bio.signalQuality.isUsable
                                ? AppColors.success
                                : AppColors.textSecondary,
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  if (reading == null || !reading.hasAnyMetric)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'No live SmartSpectra measurement yet.',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Open Live Monitor to capture genuine pulse, breathing, and HRV readings (when supported by your device).',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    )
                  else ...[
                    Row(
                      children: [
                        Expanded(
                          child: MetricTile(
                            label: 'Pulse',
                            value: Formatters.formatMetric(reading.pulse),
                            unit: 'BPM',
                            icon: Icons.favorite_rounded,
                            accentColor: AppColors.danger,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: MetricTile(
                            label: 'Breathing',
                            value: Formatters.formatMetric(
                              reading.breathingRate,
                              decimals: 1,
                            ),
                            unit: 'br/m',
                            icon: Icons.air_rounded,
                            accentColor: AppColors.accentSecondary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          reading.hrvRmssd != null
                              ? 'HRV (RMSSD): ${reading.hrvRmssd!.toStringAsFixed(0)} ms'
                              : 'HRV: Pending stable window',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          'Quality: ${reading.signalQuality.label} · '
                          '${Formatters.formatRelativeTime(bio.lastUpdated)}',
                          style: const TextStyle(
                            color: AppColors.textMuted,
                            fontSize: 11.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 16),
            // Weekly focus summary mini bar chart
            GlassCard(
              onTap: () => context.go('/analytics'),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Weekly Focus Summary',
                        style: TextStyle(
                          color: AppColors.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        Formatters.formatDurationMinutes(
                          analytics.weeklyFocusSec,
                        ),
                        style: const TextStyle(
                          color: AppColors.accentSecondary,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  SizedBox(
                    height: 110,
                    child: BarChart(
                      BarChartData(
                        borderData: FlBorderData(show: false),
                        gridData: const FlGridData(show: false),
                        titlesData: FlTitlesData(
                          topTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          rightTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          leftTitles: const AxisTitles(
                            sideTitles: SideTitles(showTitles: false),
                          ),
                          bottomTitles: AxisTitles(
                            sideTitles: SideTitles(
                              showTitles: true,
                              getTitlesWidget: (value, meta) {
                                final labels = [
                                  'D-6',
                                  'D-5',
                                  'D-4',
                                  'D-3',
                                  'D-2',
                                  'Yest',
                                  'Today',
                                ];
                                final idx = value.toInt();
                                if (idx < 0 || idx >= labels.length) {
                                  return const SizedBox.shrink();
                                }
                                return Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Text(
                                    labels[idx],
                                    style: const TextStyle(
                                      color: AppColors.textMuted,
                                      fontSize: 10,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                        barGroups: List.generate(7, (i) {
                          final minutes =
                              analytics.dailyTotalsLast7Days[i];
                          return BarChartGroupData(
                            x: i,
                            barRods: [
                              BarChartRodData(
                                toY: minutes <= 0 ? 1.5 : minutes,
                                width: 16,
                                borderRadius: BorderRadius.circular(6),
                                color: minutes <= 0
                                    ? AppColors.borderSubtle
                                    : (i == 6
                                        ? AppColors.accentSecondary
                                        : AppColors.accentPrimary),
                              ),
                            ],
                          );
                        }),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            // AI recommendation card
            GlassCard(
              onTap: () => context.go('/coach'),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: AppColors.accentPrimary.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.auto_awesome_rounded,
                      color: AppColors.accentPrimary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'AI Coach Suggestion',
                          style: TextStyle(
                            color: AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 14.5,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          sessions.isEmpty
                              ? 'Complete your first focus session to receive personalized, non-medical coaching insights.'
                              : 'Ask AI Coach about patterns from your recent ${sessions.length} session(s) and plan your next block.',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.textSecondary,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  int _computeFocusScore({
    required int dailyFocusSec,
    required int completedToday,
  }) {
    if (dailyFocusSec == 0 && completedToday == 0) return 0;
    final minutes = dailyFocusSec / 60.0;
    final timeScore = (minutes / 100.0 * 70.0).clamp(0.0, 70.0);
    final sessionScore = (completedToday * 10.0).clamp(0.0, 30.0);
    return (timeScore + sessionScore).round().clamp(0, 100);
  }

  int _computeStreak(List<dynamic> sessions) {
    if (sessions.isEmpty) return 0;
    final days = <String>{};
    for (final s in sessions) {
      final dt = s.startTime as DateTime;
      days.add('${dt.year}-${dt.month}-${dt.day}');
    }
    var streak = 0;
    var cursor = DateTime.now();
    while (days.contains('${cursor.year}-${cursor.month}-${cursor.day}')) {
      streak++;
      cursor = cursor.subtract(const Duration(days: 1));
    }
    return streak;
  }
}

class _MiniStat extends StatelessWidget {
  const _MiniStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: const TextStyle(
            color: AppColors.textPrimary,
            fontSize: 16,
            fontWeight: FontWeight.w700,
          ),
        ),
        Text(
          label,
          style: const TextStyle(
            color: AppColors.textSecondary,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}
