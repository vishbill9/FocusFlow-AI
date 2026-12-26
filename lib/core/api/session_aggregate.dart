import '../../features/biometrics/domain/biometric_models.dart';
import '../../features/focus/domain/focus_models.dart';

/// Builds the per-session aggregate the API stores and the AI sees
/// (docs/API_SPECIFICATION.md `SessionAggregate`). Never includes per-reading
/// values, images or video. Only usable, non-demo readings count, unless the
/// whole session ran in Demo Mode.
Map<String, dynamic> buildSessionAggregate(
  FocusSession session,
  List<BiometricReading> readings, {
  int cuesShown = 0,
  int cuesAccepted = 0,
}) {
  final usable = readings
      .where((r) => r.signalQuality.isUsable && (session.usedDemoMode || !r.isDemo))
      .toList();
  final pulses = usable
      .map((r) => r.pulse)
      .whereType<double>()
      .where((v) => v >= 30 && v <= 220)
      .toList();
  final breaths = usable
      .map((r) => r.breathingRate)
      .whereType<double>()
      .where((v) => v >= 4 && v <= 60)
      .toList();
  final hrvs = usable
      .where((r) => r.isStable)
      .map((r) => r.hrvRmssd)
      .whereType<double>()
      .where((v) => v >= 0 && v <= 500)
      .toList();

  final end = session.endTime ??
      session.startTime.add(Duration(seconds: session.actualDurationSec));
  final target = session.targetDurationMin.clamp(1, 180);
  final accepted = cuesAccepted > cuesShown ? cuesShown : cuesAccepted;

  return {
    'started_at': session.startTime.toUtc().toIso8601String(),
    'ended_at': (end.isBefore(session.startTime) ? session.startTime : end)
        .toUtc()
        .toIso8601String(),
    'target_min': target,
    'focus_sec': session.actualDurationSec.clamp(0, 180 * 60 + 3600),
    'breaks_taken': session.breaksTaken.clamp(0, 1000),
    'cues_shown': cuesShown.clamp(0, 1000),
    'cues_accepted': accepted.clamp(0, 1000),
    'valid_readings': usable.length,
    ..._stats('pulse', pulses),
    ..._stats('breath', breaths),
    'hrv_rmssd_mean': hrvs.isEmpty ? null : _round(_mean(hrvs)),
    'used_demo_mode': session.usedDemoMode,
  };
}

Map<String, double?> _stats(String name, List<double> values) {
  if (values.isEmpty) {
    return {'${name}_mean': null, '${name}_min': null, '${name}_max': null};
  }
  final sorted = [...values]..sort();
  return {
    '${name}_mean': _round(_mean(values)),
    '${name}_min': _round(sorted.first),
    '${name}_max': _round(sorted.last),
  };
}

double _mean(List<double> v) => v.reduce((a, b) => a + b) / v.length;

double _round(double v) => double.parse(v.toStringAsFixed(1));
