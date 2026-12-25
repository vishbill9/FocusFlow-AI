/// Domain models for the rule-based Adaptive Focus Engine.
enum AdaptiveActionType {
  continueSession,
  suggestBreak,
  offerBreathing,
  adjustCamera,
  insufficientData,
}

class PersonalBaseline {
  const PersonalBaseline({
    this.medianPulse,
    this.medianBreathingRate,
    this.medianHrvRmssd,
    required this.sampleCount,
    required this.establishedAt,
  });

  final double? medianPulse;
  final double? medianBreathingRate;
  final double? medianHrvRmssd;
  final int sampleCount;
  final DateTime establishedAt;

  bool get isReady =>
      sampleCount > 0 && (medianPulse != null || medianBreathingRate != null);
}

class AdaptiveRecommendation {
  const AdaptiveRecommendation({
    required this.type,
    required this.title,
    required this.message,
    required this.reason,
    required this.generatedAt,
    this.isDemoBased = false,
  });

  final AdaptiveActionType type;
  final String title;
  final String message;
  final String reason;
  final DateTime generatedAt;
  final bool isDemoBased;

  bool get isActionable =>
      type == AdaptiveActionType.suggestBreak ||
      type == AdaptiveActionType.offerBreathing ||
      type == AdaptiveActionType.adjustCamera;
}
