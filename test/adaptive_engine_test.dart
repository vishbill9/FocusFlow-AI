import 'package:flutter_test/flutter_test.dart';
import 'package:focusflow_ai/features/adaptive_engine/domain/adaptive_focus_engine.dart';
import 'package:focusflow_ai/features/adaptive_engine/domain/adaptive_models.dart';
import 'package:focusflow_ai/features/biometrics/domain/biometric_models.dart';

void main() {
  final engine = AdaptiveFocusEngine(
    minBaselineSamples: 4,
    consecutiveThreshold: 3,
    staleAfter: const Duration(seconds: 15),
    cooldown: const Duration(minutes: 5),
  );

  final baseTime = DateTime(2026, 12, 25, 11, 0, 0);

  BiometricReading sample(
    int secOffset, {
    double pulse = 70,
    double breathing = 14,
    SignalQuality quality = SignalQuality.good,
  }) {
    return BiometricReading(
      id: 'id-$secOffset',
      timestamp: baseTime.add(Duration(seconds: secOffset)),
      pulse: pulse,
      breathingRate: breathing,
      signalQuality: quality,
      confidence: quality == SignalQuality.good ? 0.9 : 0.2,
      isStable: quality == SignalQuality.good,
    );
  }

  test('reports timer mode when biometric adaptation disabled', () {
    final rec = engine.evaluate(
      recentReadings: [sample(0)],
      biometricAdaptationEnabled: false,
      isSessionActive: true,
      now: baseTime,
    );
    expect(rec.type, AdaptiveActionType.insufficientData);
    expect(rec.title, 'Timer Mode Active');
  });

  test('requests camera adjustment when reading is stale', () {
    final rec = engine.evaluate(
      recentReadings: [sample(0)],
      biometricAdaptationEnabled: true,
      isSessionActive: true,
      now: baseTime.add(const Duration(seconds: 30)),
    );
    expect(rec.type, AdaptiveActionType.adjustCamera);
  });

  test('does NOT react to a single spike', () {
    final readings = [
      sample(0, pulse: 70, breathing: 14),
      sample(2, pulse: 70, breathing: 14),
      sample(4, pulse: 71, breathing: 14),
      sample(6, pulse: 69, breathing: 14),
      sample(8, pulse: 70, breathing: 14),
      sample(10, pulse: 70, breathing: 14),
      sample(12, pulse: 95, breathing: 22), // single spike
    ];
    final rec = engine.evaluate(
      recentReadings: readings,
      biometricAdaptationEnabled: true,
      isSessionActive: true,
      now: baseTime.add(const Duration(seconds: 13)),
    );
    expect(rec.type, AdaptiveActionType.continueSession);
  });

  test('suggests break on sustained pulse elevation only', () {
    final readings = [
      sample(0, pulse: 70, breathing: 14),
      sample(2, pulse: 70, breathing: 14),
      sample(4, pulse: 71, breathing: 14),
      sample(6, pulse: 69, breathing: 14),
      sample(8, pulse: 84, breathing: 14),
      sample(10, pulse: 86, breathing: 14.5),
      sample(12, pulse: 85, breathing: 14.2),
    ];
    final rec = engine.evaluate(
      recentReadings: readings,
      biometricAdaptationEnabled: true,
      isSessionActive: true,
      now: baseTime.add(const Duration(seconds: 13)),
    );
    expect(rec.type, AdaptiveActionType.suggestBreak);
  });

  test('offers guided breathing on sustained pulse AND breathing elevation', () {
    final readings = [
      sample(0, pulse: 70, breathing: 13),
      sample(2, pulse: 70, breathing: 13),
      sample(4, pulse: 71, breathing: 13),
      sample(6, pulse: 69, breathing: 13),
      sample(8, pulse: 85, breathing: 18),
      sample(10, pulse: 86, breathing: 19),
      sample(12, pulse: 84, breathing: 18.5),
    ];
    final rec = engine.evaluate(
      recentReadings: readings,
      biometricAdaptationEnabled: true,
      isSessionActive: true,
      now: baseTime.add(const Duration(seconds: 13)),
    );
    expect(rec.type, AdaptiveActionType.offerBreathing);
  });

  test('respects cooldown window after recent actionable recommendation', () {
    final readings = [
      sample(0, pulse: 70, breathing: 13),
      sample(2, pulse: 70, breathing: 13),
      sample(4, pulse: 71, breathing: 13),
      sample(6, pulse: 69, breathing: 13),
      sample(8, pulse: 85, breathing: 18),
      sample(10, pulse: 86, breathing: 19),
      sample(12, pulse: 84, breathing: 18.5),
    ];
    final rec = engine.evaluate(
      recentReadings: readings,
      biometricAdaptationEnabled: true,
      isSessionActive: true,
      now: baseTime.add(const Duration(seconds: 13)),
      lastActionableRecommendationAt: baseTime.add(const Duration(seconds: 10)),
    );
    expect(rec.type, AdaptiveActionType.continueSession);
  });
}
