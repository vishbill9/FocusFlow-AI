import 'package:flutter_test/flutter_test.dart';
import 'package:focusflow_ai/core/api/session_aggregate.dart';
import 'package:focusflow_ai/features/biometrics/domain/biometric_models.dart';
import 'package:focusflow_ai/features/focus/domain/focus_models.dart';

FocusSession _session({bool demo = false}) => FocusSession(
      id: 's1',
      sessionName: 'Deep Work',
      startTime: DateTime.utc(2026, 12, 25, 9, 0),
      endTime: DateTime.utc(2026, 12, 25, 9, 25),
      targetDurationMin: 25,
      actualDurationSec: 1500,
      shortBreakMin: 5,
      longBreakMin: 15,
      completed: true,
      breaksTaken: 1,
      biometricAdaptationEnabled: true,
      aiRecommendationsEnabled: true,
      usedDemoMode: demo,
    );

BiometricReading _r(String id, double pulse,
        {bool demo = false, SignalQuality q = SignalQuality.good}) =>
    BiometricReading(
      id: id,
      sessionId: 's1',
      timestamp: DateTime.utc(2026, 12, 25, 9, 5),
      pulse: pulse,
      breathingRate: 14,
      signalQuality: q,
      isDemo: demo,
    );

void main() {
  test('totals only: no readings, images or video, demo readings left out', () {
    final agg = buildSessionAggregate(_session(), [
      _r('d1', 90, demo: true),
      _r('r1', 70),
      _r('r2', 74),
      _r('bad', 300),
    ]);
    expect(agg['target_min'], 25);
    expect(agg['focus_sec'], 1500);
    expect(agg['breaks_taken'], 1);
    expect(agg['pulse_mean'], 72.0);
    expect(agg['pulse_min'], 70.0);
    expect(agg['pulse_max'], 74.0);
    expect(agg['breath_mean'], 14.0);
    expect(agg['hrv_rmssd_mean'], isNull);
    expect(agg['used_demo_mode'], false);
    expect(agg['started_at'], '2026-12-25T09:00:00.000Z');
    for (final k in ['image', 'video', 'readings', 'frames']) {
      expect(agg.containsKey(k), false);
    }
  });

  test('no usable readings gives empty stats, never zeros', () {
    final agg = buildSessionAggregate(
        _session(), [_r('p', 70, q: SignalQuality.poor)]);
    expect(agg['valid_readings'], 0);
    expect(agg['pulse_mean'], isNull);
    expect(agg['pulse_min'], isNull);
  });

  test('a demo session counts its demo readings and says so', () {
    final agg =
        buildSessionAggregate(_session(demo: true), [_r('d1', 80, demo: true)]);
    expect(agg['pulse_mean'], 80.0);
    expect(agg['used_demo_mode'], true);
  });

  test('cues accepted never exceeds cues shown', () {
    final agg = buildSessionAggregate(_session(), const [],
        cuesShown: 2, cuesAccepted: 5);
    expect(agg['cues_accepted'], 2);
  });
}
