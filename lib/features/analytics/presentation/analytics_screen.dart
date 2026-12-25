import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/widgets/focusflow_widgets.dart';
import '../../biometrics/domain/biometric_models.dart';
import '../data/analytics_repository.dart';

/// SCREEN 11 – Analytics (Insights)
class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(analyticsFilterDaysProvider);
    final summaryAsync = ref.watch(analyticsSummaryProvider);

    return Scaffold(
      appBar: AppBar(title: const Text('Insights')),
      body: SafeArea(
        child: summaryAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('Unable to load analytics: $e'),
            ),
          ),
          data: (summary) {
            final pulseSpots = _buildSpots(
              summary.validReadings,
              (r) => r.pulse,
            );
            final breathingSpots = _buildSpots(
              summary.validReadings,
              (r) => r.breathingRate,
            );
            final hrvSpots = _buildSpots(
              summary.validReadings,
              (r) => r.hrvRmssd,
            );

            return ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                // Date filter chips
                Row(
                  children: [
                    for (final d in [7, 14, 30]) ...[
                      ChoiceChip(
                        label: Text('Last ${d}d'),
                        selected: days == d,
                        onSelected: (_) => ref
                            .read(analyticsFilterDaysProvider.notifier)
                            .state = d,
                        selectedColor:
                            AppColors.accentPrimary.withValues(alpha: 0.25),
                      ),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
                const SizedBox(height: 16),
                // Daily & Weekly summary metrics
                Row(
                  children: [
                    Expanded(
                      child: MetricTile(
                        label: 'Today Focus',
                        value: Formatters.formatDurationMinutes(
                          summary.dailyFocusSec,
                        ),
                        unit: '',
                        icon: Icons.today_rounded,
                        accentColor: AppColors.accentPrimary,
                        subtitle: '${summary.dailySessionsCompleted} completed',
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: MetricTile(
                        label: 'Period Total',
                        value: Formatters.formatDurationMinutes(
                          summary.weeklyFocusSec,
                        ),
                        unit: '',
                        icon: Icons.bar_chart_rounded,
                        accentColor: AppColors.accentSecondary,
                        subtitle: '${summary.weeklySessions} session(s)',
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: MetricTile(
                        label: 'Avg Session',
                        value: summary.avgSessionMinutes.toStringAsFixed(0),
                        unit: 'min',
                        icon: Icons.timelapse_rounded,
                        accentColor: AppColors.warning,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: MetricTile(
                        label: 'Completion',
                        value: summary.weeklySessions == 0
                            ? '--'
                            : summary.completionRate.toStringAsFixed(0),
                        unit: summary.weeklySessions == 0 ? '' : '%',
                        icon: Icons.check_circle_outline_rounded,
                        accentColor: AppColors.success,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                _TrendChartCard(
                  title: 'Pulse Trend (BPM)',
                  spots: pulseSpots,
                  lineColor: AppColors.danger,
                  emptyMessage:
                      'No valid SmartSpectra pulse readings recorded in this period.',
                ),
                const SizedBox(height: 14),
                _TrendChartCard(
                  title: 'Breathing Trend (breaths/min)',
                  spots: breathingSpots,
                  lineColor: AppColors.accentSecondary,
                  emptyMessage:
                      'No valid SmartSpectra breathing readings recorded in this period.',
                ),
                const SizedBox(height: 14),
                _TrendChartCard(
                  title: 'HRV Trend (RMSSD ms)',
                  spots: hrvSpots,
                  lineColor: AppColors.accentPrimary,
                  emptyMessage:
                      'HRV appears once the SDK reports a stable measurement window.',
                ),
                const SizedBox(height: 14),
                if (summary.excludedLowConfidenceCount > 0)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      '${summary.excludedLowConfidenceCount} low-confidence reading(s) were excluded so averages are not misleading.',
                      style: const TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                const NonMedicalDisclaimer(),
              ],
            );
          },
        ),
      ),
    );
  }

  List<FlSpot> _buildSpots(
    List<BiometricReading> readings,
    double? Function(BiometricReading) selector,
  ) {
    final spots = <FlSpot>[];
    var idx = 0.0;
    for (final r in readings) {
      final v = selector(r);
      if (v != null && v.isFinite) {
        spots.add(FlSpot(idx, v));
        idx += 1.0;
      }
    }
    return spots;
  }
}

class _TrendChartCard extends StatelessWidget {
  const _TrendChartCard({
    required this.title,
    required this.spots,
    required this.lineColor,
    required this.emptyMessage,
  });

  final String title;
  final List<FlSpot> spots;
  final Color lineColor;
  final String emptyMessage;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 14),
          if (spots.length < 2)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Text(
                emptyMessage,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
            )
          else
            SizedBox(
              height: 145,
              child: LineChart(
                LineChartData(
                  gridData: FlGridData(
                    show: true,
                    drawVerticalLine: false,
                    getDrawingHorizontalLine: (_) => const FlLine(
                      color: AppColors.borderSubtle,
                      strokeWidth: 1,
                    ),
                  ),
                  borderData: FlBorderData(show: false),
                  titlesData: const FlTitlesData(
                    topTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: spots,
                      isCurved: true,
                      color: lineColor,
                      barWidth: 2.5,
                      dotData: const FlDotData(show: false),
                      belowBarData: BarAreaData(
                        show: true,
                        color: lineColor.withValues(alpha: 0.14),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
