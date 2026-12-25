import 'package:flutter_test/flutter_test.dart';
import 'package:focusflow_ai/features/adaptive_engine/domain/baseline_calculator.dart';
import 'package:focusflow_ai/features/biometrics/domain/biometric_models.dart';

void main() {
  final calc = BaselineCalculator(minSamples: 4);

  BiometricReading reading({
    required int sec,
    double? pulse,
    double? breathing,
    double? hrv,
    SignalQuality quality = SignalQuality.good,
  }) {
    return BiometricReading(
      id: 'r-$sec',
      timestamp: DateTime(2026, 12, 25, 10, 0, sec),
      pulse: pulse,
      breathingRate: breathing,
      hrvRmssd: hrv,
      signalQuality: quality,
      isStable: quality == SignalQuality.good,
    );
  }

  test('returns null when fewer than minSamples usable readings exist', () {
    final readings = [
      reading(sec: 0, pulse: 70),
      reading(sec: 2, pulse: 72),
      reading(sec: 4, pulse: 68, quality: SignalQuality.poor),
      reading(sec: 6, pulse: 71),
    ];
    expect(calc.compute(readings), isNull);
  });

  test('computes median pulse and breathing while ignoring poor readings', () {
    final readings = [
      reading(sec: 0, pulse: 68, breathing: 13),
      reading(sec: 2, pulse: 70, breathing: 14),
      reading(sec: 4, pulse: 199, breathing: 40, quality: SignalQuality.poor),
      reading(sec: 6, pulse: 72, breathing: 14),
      reading(sec: 8, pulse: 74, breathing: 15),
    ];
    final baseline = calc.compute(readings);
    expect(baseline, isNotNull);
    expect(baseline!.medianPulse, 71.0);
    expect(baseline.medianBreathingRate, 14.0);
    expect(baseline.sampleCount, 4);
  });
}
