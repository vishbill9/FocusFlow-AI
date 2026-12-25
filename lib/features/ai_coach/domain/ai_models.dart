/// Structured, privacy-safe models for AI Coach & session summaries.
class StructuredSessionPayload {
  const StructuredSessionPayload({
    required this.sessionDurationMinutes,
    required this.completed,
    required this.breaksTaken,
    required this.signalQuality,
    required this.pulseAvailable,
    required this.breathingAvailable,
    required this.hrvAvailable,
    this.avgPulse,
    this.avgBreathingRate,
    this.avgHrvRmssd,
  });

  final int sessionDurationMinutes;
  final bool completed;
  final int breaksTaken;
  final String signalQuality; // good | fair | poor | none
  final bool pulseAvailable;
  final bool breathingAvailable;
  final bool hrvAvailable;
  final double? avgPulse;
  final double? avgBreathingRate;
  final double? avgHrvRmssd;

  /// Produces the exact anonymized JSON schema required by PRD Section 10.
  /// Never includes raw video, images, or facial data.
  Map<String, dynamic> toJson() {
    return {
      'session_duration_minutes': sessionDurationMinutes,
      'completed': completed,
      'breaks_taken': breaksTaken,
      'signal_quality': signalQuality,
      'available_measurements': {
        'pulse': pulseAvailable,
        'breathing': breathingAvailable,
        'hrv': hrvAvailable,
      },
      if (pulseAvailable && avgPulse != null) 'avg_pulse': avgPulse,
      if (breathingAvailable && avgBreathingRate != null)
        'avg_breathing_rate': avgBreathingRate,
      if (hrvAvailable && avgHrvRmssd != null) 'avg_hrv_rmssd': avgHrvRmssd,
    };
  }
}

class AiInsight {
  const AiInsight({
    required this.id,
    this.sessionId,
    required this.summary,
    required this.patterns,
    required this.recommendations,
    required this.createdAt,
  });

  final String id;
  final String? sessionId;
  final String summary;
  final List<String> patterns;
  final List<String> recommendations;
  final DateTime createdAt;
}

class CoachMessage {
  const CoachMessage({
    required this.id,
    required this.role, // 'user' | 'assistant'
    required this.content,
    this.sessionId,
    required this.createdAt,
  });

  final String id;
  final String role;
  final String content;
  final String? sessionId;
  final DateTime createdAt;

  bool get isUser => role == 'user';
}
