/// Privacy-safe AI Coach and session-summary models.
class AiInsight {
  const AiInsight({
    required this.id,
    this.sessionId,
    required this.summary,
    required this.patterns,
    required this.recommendations,
    required this.createdAt,
    this.aiMade = false,
    this.model,
    this.disclaimer = 'Wellness guidance only, not medical advice.',
  });

  final String id;
  final String? sessionId;
  final String summary;
  final List<String> patterns;
  final List<String> recommendations;
  final DateTime createdAt;

  /// True only when a model wrote it (H-AIX-2); false for template or offline text.
  final bool aiMade;
  final String? model;
  final String disclaimer;
}

class CoachMessage {
  const CoachMessage({
    required this.id,
    required this.role, // 'user' | 'assistant'
    required this.content,
    this.sessionId,
    required this.createdAt,
    this.aiMade = false,
  });

  final String id;
  final String role;
  final String content;
  final String? sessionId;
  final DateTime createdAt;

  /// True when a model wrote this reply (shown as "AI-made").
  final bool aiMade;

  bool get isUser => role == 'user';
}
