import 'package:flutter_test/flutter_test.dart';
import 'package:focusflow_ai/features/ai_coach/data/openrouter_proxy_service.dart';
import 'package:focusflow_ai/features/biometrics/domain/biometric_models.dart';
import 'package:focusflow_ai/features/focus/domain/focus_models.dart';

void main() {
  test('builds PRD structured payload excluding demo readings in production sessions', () {
    final session = FocusSession(
      id: 's1',
      sessionName: 'Deep Work',
      startTime: DateTime(2026, 12, 25, 9, 0),
      targetDurationMin: 25,
      actualDurationSec: 1500,
      shortBreakMin: 5,
      longBreakMin: 15,
      completed: true,
      breaksTaken: 1,
      biometricAdaptationEnabled: true,
      aiRecommendationsEnabled: true,
      usedDemoMode: false,
    );

    final readings = [
      BiometricReading(
        id: 'd1',
        sessionId: 's1',
        timestamp: DateTime(2026, 12, 25, 9, 5),
        pulse: 80,
        breathingRate: 16,
        signalQuality: SignalQuality.good,
        isDemo: true,
      ),
      BiometricReading(
        id: 'r1',
        sessionId: 's1',
        timestamp: DateTime(2026, 12, 25, 9, 6),
        pulse: 72,
        breathingRate: 14,
        signalQuality: SignalQuality.good,
        isDemo: false,
      ),
    ];

    final payload = OpenRouterProxyService.buildPayload(session, readings);
    final json = payload.toJson();

    expect(json['session_duration_minutes'], 25);
    expect(json['completed'], true);
    expect(json['breaks_taken'], 1);
    expect(json['signal_quality'], 'good');
    expect(json['available_measurements'], {
      'pulse': true,
      'breathing': true,
      'hrv': false,
    });
    expect(json['avg_pulse'], 72.0);
    expect(json.containsKey('avg_hrv_rmssd'), false);
    expect(json.containsKey('image'), false);
    expect(json.containsKey('video'), false);
  });
}
