import 'package:uuid/uuid.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/session_aggregate.dart';
import '../../biometrics/domain/biometric_models.dart';
import '../../focus/domain/focus_models.dart';
import '../domain/ai_models.dart';

/// AI summary and coach chat through the FocusFlow backend (Ollama Cloud behind it).
/// The phone never holds an AI key. Only session aggregates and the person's own
/// message leave the phone; never readings, images or video.
class FocusFlowAiService {
  FocusFlowAiService(this._api);

  final ApiClient _api;
  final _uuid = const Uuid();

  Future<AiInsight> generateSessionSummary({
    required FocusSession session,
    required List<BiometricReading> readings,
  }) async {
    final aggregate = buildSessionAggregate(session, readings);
    try {
      final j = await _api.sessionSummary(aggregate, sessionId: session.id);
      return AiInsight(
        id: _uuid.v4(),
        sessionId: session.id,
        summary: j['headline'] as String? ?? 'Session complete',
        patterns: _strings(j['observations']),
        recommendations: _strings(j['suggestions']),
        createdAt: DateTime.now(),
        aiMade: j['ai_made'] == true,
        model: j['model'] as String?,
        disclaimer: j['disclaimer'] as String? ??
            'Wellness guidance only, not medical advice.',
      );
    } on ApiException catch (e) {
      return offlineInsight(session, aggregate, reason: reasonFor(e));
    }
  }

  Future<CoachReply> sendCoachQuestion({
    required String question,
    Map<String, dynamic>? context,
  }) async {
    try {
      final j = await _api.coachChat(question, context: context);
      return CoachReply(
        text: (j['reply'] as String? ?? '').trim(),
        aiMade: j['ai_made'] == true,
      );
    } on ApiException catch (e) {
      return CoachReply(text: reasonFor(e), aiMade: false);
    }
  }

  /// A summary made on the phone from the numbers alone.
  AiInsight offlineInsight(
    FocusSession session,
    Map<String, dynamic> aggregate, {
    required String reason,
  }) {
    final minutes = (session.actualDurationSec / 60).round();
    final pulse = aggregate['pulse_mean'] as double?;
    return AiInsight(
      id: _uuid.v4(),
      sessionId: session.id,
      summary:
          'You focused for $minutes of ${session.targetDurationMin} minutes.',
      patterns: [
        reason,
        if (pulse != null)
          'Average camera pulse estimate: ${pulse.round()} bpm.',
      ],
      recommendations: const [
        'Try one round of 4-4 breathing before your next session.',
        'A short stretch or a glass of water is a good reset.',
      ],
      createdAt: DateTime.now(),
    );
  }

  /// Plain words for why the AI didn't answer.
  static String reasonFor(ApiException e) {
    switch (e.code) {
      case 'not_signed_in':
        return 'Sign in under Settings > Account to get AI summaries and coaching.';
      case 'consent_required':
        return 'Turn on AI Data-Sharing Consent in Settings to use the AI coach.';
      case 'ai_disabled':
        return 'The AI coach is switched off right now.';
      case 'daily_ai_limit':
      case 'monthly_ai_limit':
      case 'rate_limited':
        return 'You\'ve reached today\'s AI limit. Your timer and history still work.';
      case 'network_error':
        return 'Can\'t reach the FocusFlow server, so this summary was made on your phone.';
      default:
        return 'The AI coach couldn\'t answer (${e.code}).';
    }
  }

  static List<String> _strings(Object? v) =>
      (v as List<dynamic>? ?? const []).map((e) => e.toString()).toList();
}

/// One coach answer and whether a model wrote it.
class CoachReply {
  const CoachReply({required this.text, required this.aiMade});

  final String text;
  final bool aiMade;
}
