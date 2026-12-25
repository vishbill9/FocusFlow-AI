import '../../biometrics/domain/biometric_models.dart';
import 'adaptive_models.dart';

/// Computes robust personal median baselines from valid, non-poor readings.
class BaselineCalculator {
  const BaselineCalculator({this.minSamples = 6});

  final int minSamples;

  PersonalBaseline? compute(List<BiometricReading> readings) {
    final valid = readings
        .where((r) => r.signalQuality.isUsable && r.hasAnyMetric)
        .toList();

    if (valid.length < minSamples) return null;

    final pulses = valid
        .map((r) => r.pulse)
        .whereType<double>()
        .where((v) => v >= 35 && v <= 200)
        .toList();
    final breathings = valid
        .map((r) => r.breathingRate)
        .whereType<double>()
        .where((v) => v >= 4 && v <= 45)
        .toList();
    final hrvs = valid
        .map((r) => r.hrvRmssd)
        .whereType<double>()
        .where((v) => v > 0 && v <= 250)
        .toList();

    final medianPulse = pulses.length >= minSamples ? _median(pulses) : null;
    final medianBreathing =
        breathings.length >= minSamples ? _median(breathings) : null;
    final medianHrv = hrvs.length >= 3 ? _median(hrvs) : null;

    if (medianPulse == null && medianBreathing == null) return null;

    return PersonalBaseline(
      medianPulse: medianPulse,
      medianBreathingRate: medianBreathing,
      medianHrvRmssd: medianHrv,
      sampleCount: valid.length,
      establishedAt: valid.last.timestamp,
    );
  }

  double _median(List<double> values) {
    final sorted = List<double>.from(values)..sort();
    final mid = sorted.length ~/ 2;
    if (sorted.length.isOdd) return sorted[mid];
    return (sorted[mid - 1] + sorted[mid]) / 2.0;
  }
}
