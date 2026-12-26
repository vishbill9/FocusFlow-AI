import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../biometrics/domain/biometric_models.dart';
import '../../focus/domain/focus_models.dart';
import '../../focus/presentation/focus_controller.dart';
import '../../settings/presentation/settings_controller.dart';
import '../../../core/api/session_aggregate.dart';
import '../../auth/auth_controller.dart';
import '../data/focusflow_ai_service.dart';
import '../domain/ai_models.dart';

final aiServiceProvider = Provider<FocusFlowAiService>(
  (ref) => FocusFlowAiService(ref.watch(apiClientProvider)),
);

class AiCoachState {
  const AiCoachState({
    this.messages = const [],
    this.insights = const [],
    this.isLoading = false,
  });

  final List<CoachMessage> messages;
  final List<AiInsight> insights;
  final bool isLoading;

  AiCoachState copyWith({
    List<CoachMessage>? messages,
    List<AiInsight>? insights,
    bool? isLoading,
  }) {
    return AiCoachState(
      messages: messages ?? this.messages,
      insights: insights ?? this.insights,
      isLoading: isLoading ?? this.isLoading,
    );
  }
}

final aiCoachProvider =
    StateNotifierProvider<AiCoachController, AiCoachState>(
  (ref) => AiCoachController(ref),
);

class AiCoachController extends StateNotifier<AiCoachState> {
  AiCoachController(this._ref) : super(const AiCoachState());

  final Ref _ref;
  final _uuid = const Uuid();

  Future<AiInsight?> generateSummaryForSession({
    required FocusSession session,
    required List<BiometricReading> readings,
  }) async {
    final settings = _ref.read(settingsProvider);
    if (!settings.aiDataSharingEnabled) {
      return AiInsight(
        id: _uuid.v4(),
        sessionId: session.id,
        summary:
            'AI data sharing is off. Turn on "AI Data-Sharing Consent" in Settings to get AI summaries.',
        patterns: const ['No session data was sent to any external AI provider.'],
        recommendations: const [
          'Review privacy disclosures in Settings anytime.',
        ],
        createdAt: DateTime.now(),
      );
    }

    state = state.copyWith(isLoading: true);
    final insight = await _ref.read(aiServiceProvider).generateSessionSummary(
          session: session,
          readings: readings,
        );
    state = state.copyWith(
      isLoading: false,
      insights: [insight, ...state.insights],
    );
    return insight;
  }

  Future<void> askCoach(String question) async {
    final trimmed = question.trim();
    if (trimmed.isEmpty) return;

    final settings = _ref.read(settingsProvider);
    final userMsg = CoachMessage(
      id: _uuid.v4(),
      role: 'user',
      content: trimmed,
      createdAt: DateTime.now(),
    );

    if (!settings.aiDataSharingEnabled) {
      final notice = CoachMessage(
        id: _uuid.v4(),
        role: 'assistant',
        content:
            'AI data sharing is off in Settings. Turn on AI Data-Sharing Consent to send session totals (never video) to the FocusFlow AI coach.',
        createdAt: DateTime.now(),
      );
      state = state.copyWith(messages: [...state.messages, userMsg, notice]);
      return;
    }

    state = state.copyWith(
      messages: [...state.messages, userMsg],
      isLoading: true,
    );

    final history = _ref.read(focusHistoryProvider).valueOrNull ?? const [];
    final context = history.isEmpty
        ? null
        : buildSessionAggregate(history.first, const []);

    final reply = await _ref.read(aiServiceProvider).sendCoachQuestion(
          question: trimmed,
          context: context,
        );
    final assistantMsg = CoachMessage(
      id: _uuid.v4(),
      role: 'assistant',
      content: reply.text,
      aiMade: reply.aiMade,
      createdAt: DateTime.now(),
    );

    state = state.copyWith(
      messages: [...state.messages, assistantMsg],
      isLoading: false,
    );
  }

  void clearHistory() {
    state = const AiCoachState();
  }
}
