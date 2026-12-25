import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:uuid/uuid.dart';

import '../../../core/constants/app_constants.dart';
import '../../biometrics/domain/biometric_models.dart';
import '../../focus/domain/focus_models.dart';
import '../domain/ai_models.dart';

/// Communicates with the FocusFlow backend proxy so OpenRouter API keys never
/// ship inside the Flutter APK.
class OpenRouterProxyService {
  OpenRouterProxyService({
    String? baseUrl,
    http.Client? client,
  })  : _baseUrl = baseUrl ?? AppConstants.aiProxyUrl,
        _client = client ?? http.Client();

  final String _baseUrl;
  final http.Client _client;
  final _uuid = const Uuid();

  /// Builds strictly anonymized summary payload matching PRD Section 10.
  static StructuredSessionPayload buildPayload(
    FocusSession session,
    List<BiometricReading> readings,
  ) {
    final usable = readings
        .where((r) => r.signalQuality.isUsable && !r.isDemo)
        .toList();
    // If the session ran in explicit Demo Mode, use demo readings only for payload label consistency.
    final source = usable.isNotEmpty
        ? usable
        : (session.usedDemoMode
            ? readings.where((r) => r.signalQuality.isUsable).toList()
            : <BiometricReading>[]);

    final pulses = source.map((r) => r.pulse).whereType<double>().toList();
    final breathings =
        source.map((r) => r.breathingRate).whereType<double>().toList();
    final hrvs = source.map((r) => r.hrvRmssd).whereType<double>().toList();

    final quality = source.isEmpty
        ? 'none'
        : source.any((r) => r.signalQuality == SignalQuality.good)
            ? 'good'
            : 'fair';

    double? avg(List<double> values) {
      if (values.isEmpty) return null;
      final sum = values.reduce((a, b) => a + b);
      return double.parse((sum / values.length).toStringAsFixed(1));
    }

    return StructuredSessionPayload(
      sessionDurationMinutes: (session.actualDurationSec / 60).round(),
      completed: session.completed,
      breaksTaken: session.breaksTaken,
      signalQuality: quality,
      pulseAvailable: pulses.isNotEmpty,
      breathingAvailable: breathings.isNotEmpty,
      hrvAvailable: hrvs.isNotEmpty,
      avgPulse: avg(pulses),
      avgBreathingRate: avg(breathings),
      avgHrvRmssd: avg(hrvs),
    );
  }

  Future<AiInsight> generateSessionSummary({
    required FocusSession session,
    required List<BiometricReading> readings,
  }) async {
    final payload = buildPayload(session, readings);
    final uri = Uri.parse('$_baseUrl/api/v1/session-summary');

    try {
      final response = await _client
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(payload.toJson()),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode != 200) {
        return _buildLocalFallbackInsight(session, payload, response.statusCode);
      }

      final json = jsonDecode(response.body) as Map<String, dynamic>;
      return AiInsight(
        id: _uuid.v4(),
        sessionId: session.id,
        summary: (json['summary'] as String?) ?? 'Session summary unavailable.',
        patterns: (json['patterns'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        recommendations:
            (json['recommendations'] as List<dynamic>? ?? const [])
                .map((e) => e.toString())
                .toList(),
        createdAt: DateTime.now(),
      );
    } catch (_) {
      return _buildLocalFallbackInsight(session, payload, null);
    }
  }

  Future<String> sendCoachQuestion({
    required String question,
    required List<StructuredSessionPayload> recentSessions,
  }) async {
    final uri = Uri.parse('$_baseUrl/api/v1/coach-chat');
    try {
      final response = await _client
          .post(
            uri,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'question': question,
              'recent_sessions': recentSessions.map((s) => s.toJson()).toList(),
            }),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final json = jsonDecode(response.body) as Map<String, dynamic>;
        final reply = json['reply'] as String?;
        if (reply != null && reply.trim().isNotEmpty) return reply.trim();
      }
      return 'AI Coach proxy returned an unexpected response (${response.statusCode}). '
          'Verify that backend_proxy is running with OPENROUTER_API_KEY configured.';
    } catch (_) {
      return 'Unable to reach the FocusFlow AI backend proxy right now. '
          'Start backend_proxy locally or configure --dart-define=AI_PROXY_URL=... for live OpenRouter responses. '
          'In the meantime, your local focus timer and session history remain fully available offline.';
    }
  }

  AiInsight _buildLocalFallbackInsight(
    FocusSession session,
    StructuredSessionPayload payload,
    int? statusCode,
  ) {
    final minutes = payload.sessionDurationMinutes;
    final availableList = <String>[
      if (payload.pulseAvailable) 'pulse',
      if (payload.breathingAvailable) 'breathing',
      if (payload.hrvAvailable) 'HRV',
    ];
    final signalNote = availableList.isEmpty
        ? 'No valid biometric readings were available for this session.'
        : 'Usable readings included: ${availableList.join(', ')} (signal quality: ${payload.signalQuality}).';

    final proxyHint = statusCode == null
        ? 'Offline summary shown because the OpenRouter backend proxy is unreachable.'
        : 'Offline summary shown (AI proxy returned HTTP $statusCode).';

    return AiInsight(
      id: _uuid.v4(),
      sessionId: session.id,
      summary:
          'You logged $minutes min in "${session.sessionName}" with ${payload.breaksTaken} break(s). $signalNote',
      patterns: [
        proxyHint,
        payload.completed
            ? 'You reached your planned target duration.'
            : 'Session ended before target duration — adjusting duration can help build consistency.',
      ],
      recommendations: const [
        'Consider a short stretch or water break before your next session.',
        'If using biometric monitoring, sit facing even front lighting for cleaner signal quality.',
        'Start with 25–45 minute blocks and adjust based on comfort.',
      ],
      createdAt: DateTime.now(),
    );
  }
}
