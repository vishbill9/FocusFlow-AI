import 'dart:async';
import 'dart:math';

import 'package:uuid/uuid.dart';

import '../domain/biometric_models.dart';

/// STRICTLY ISOLATED demonstration datasource.
///
/// Only active when the user explicitly toggles Demo Mode ON in Settings or
/// Live Monitoring for UI preview without a physical camera/SDK device.
/// Every emitted reading is stamped `isDemo: true` and displayed under a
/// persistent warning banner. NEVER used in production mode.
class DemoBiometricDatasource {
  final _uuid = const Uuid();
  final _rng = Random(42);
  Timer? _timer;
  int _tick = 0;

  Stream<BiometricReading> start({String? sessionId}) {
    final controller = StreamController<BiometricReading>(
      onCancel: stop,
    );

    _tick = 0;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 2), (_) {
      _tick++;
      // After 14 samples, gently elevate pulse/breathing to illustrate adaptive recommendations.
      final elevated = _tick >= 14 && _tick <= 26;
      final pulse = (elevated ? 84.0 : 69.0) + (_rng.nextDouble() * 3.0 - 1.5);
      final breathing = (elevated ? 19.5 : 13.5) + (_rng.nextDouble() * 1.4 - 0.7);
      final hrv = _tick >= 6 ? (52.0 + (_rng.nextDouble() * 6 - 3)) : null;

      controller.add(
        BiometricReading(
          id: _uuid.v4(),
          sessionId: sessionId,
          timestamp: DateTime.now(),
          pulse: double.parse(pulse.toStringAsFixed(1)),
          breathingRate: double.parse(breathing.toStringAsFixed(1)),
          hrvRmssd: hrv == null ? null : double.parse(hrv.toStringAsFixed(1)),
          signalQuality: SignalQuality.good,
          confidence: 0.88,
          isStable: true,
          isDemo: true,
        ),
      );
    });

    return controller.stream;
  }

  void stop() {
    _timer?.cancel();
    _timer = null;
  }
}
