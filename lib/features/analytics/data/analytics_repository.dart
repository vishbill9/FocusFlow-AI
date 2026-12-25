import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../biometrics/domain/biometric_models.dart';
import '../../focus/domain/focus_models.dart';

class AnalyticsSummary {
  const AnalyticsSummary({
    required this.dailyFocusSec,
    required this.dailySessionsCompleted,
    required this.weeklyFocusSec,
    required this.weeklySessions,
    required this.avgSessionMinutes,
    required this.completionRate,
    required this.dailyTotalsLast7Days,
    required this.validReadings,
    required this.excludedLowConfidenceCount,
  });

  final int dailyFocusSec;
  final int dailySessionsCompleted;
  final int weeklyFocusSec;
  final int weeklySessions;
  final double avgSessionMinutes;
  final double completionRate; // 0..100
  final List<double> dailyTotalsLast7Days; // minutes per day (oldest -> newest)
  final List<BiometricReading> validReadings;
  final int excludedLowConfidenceCount;

  const AnalyticsSummary.empty()
      : dailyFocusSec = 0,
        dailySessionsCompleted = 0,
        weeklyFocusSec = 0,
        weeklySessions = 0,
        avgSessionMinutes = 0,
        completionRate = 0,
        dailyTotalsLast7Days = const [0, 0, 0, 0, 0, 0, 0],
        validReadings = const [],
        excludedLowConfidenceCount = 0;
}

final analyticsFilterDaysProvider = StateProvider<int>((ref) => 7);

final analyticsSummaryProvider = FutureProvider<AnalyticsSummary>((ref) async {
  final days = ref.watch(analyticsFilterDaysProvider);
  final now = DateTime.now();
  final since = DateTime(now.year, now.month, now.day)
      .subtract(Duration(days: days - 1));

  try {
    final db = await AppDatabase.instance.database;
    final sessionRows = await db.query(
      'focus_sessions',
      where: 'start_time >= ?',
      whereArgs: [since.millisecondsSinceEpoch],
      orderBy: 'start_time ASC',
    );
    final sessions = sessionRows.map(FocusSession.fromMap).toList();

    final readingRows = await db.query(
      'biometric_readings',
      where: 'timestamp >= ? AND is_demo = 0',
      whereArgs: [since.millisecondsSinceEpoch],
      orderBy: 'timestamp ASC',
    );
    final allReadings = readingRows.map(BiometricReading.fromMap).toList();
    final validReadings =
        allReadings.where((r) => r.signalQuality.isUsable).toList();
    final excluded = allReadings.length - validReadings.length;

    final todayStart = DateTime(now.year, now.month, now.day);
    int dailyFocusSec = 0;
    int dailyCompleted = 0;
    int weeklyFocusSec = 0;
    int completedCount = 0;
    final buckets = List<double>.filled(7, 0);

    for (final s in sessions) {
      weeklyFocusSec += s.actualDurationSec;
      if (s.completed) completedCount++;
      if (!s.startTime.isBefore(todayStart)) {
        dailyFocusSec += s.actualDurationSec;
        if (s.completed) dailyCompleted++;
      }
      final daysAgo = todayStart
          .difference(
            DateTime(s.startTime.year, s.startTime.month, s.startTime.day),
          )
          .inDays;
      if (daysAgo >= 0 && daysAgo < 7) {
        buckets[6 - daysAgo] += s.actualDurationSec / 60.0;
      }
    }

    final avgMinutes = sessions.isEmpty
        ? 0.0
        : (weeklyFocusSec / 60.0) / sessions.length;
    final completionRate =
        sessions.isEmpty ? 0.0 : (completedCount / sessions.length) * 100.0;

    return AnalyticsSummary(
      dailyFocusSec: dailyFocusSec,
      dailySessionsCompleted: dailyCompleted,
      weeklyFocusSec: weeklyFocusSec,
      weeklySessions: sessions.length,
      avgSessionMinutes: avgMinutes,
      completionRate: completionRate,
      dailyTotalsLast7Days: buckets,
      validReadings: validReadings,
      excludedLowConfidenceCount: excluded,
    );
  } catch (_) {
    return const AnalyticsSummary.empty();
  }
});
