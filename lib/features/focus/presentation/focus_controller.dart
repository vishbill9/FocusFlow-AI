import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/session_aggregate.dart';
import '../../adaptive_engine/domain/adaptive_focus_engine.dart';
import '../../adaptive_engine/domain/adaptive_models.dart';
import '../../biometrics/domain/biometric_models.dart';
import '../../biometrics/presentation/biometric_controller.dart';
import '../../auth/auth_controller.dart';
import '../data/focus_repository.dart';
import '../domain/focus_models.dart';

final focusRepositoryProvider = Provider<FocusRepository>(
  (ref) => FocusRepository(),
);

final focusHistoryProvider = FutureProvider<List<FocusSession>>((ref) async {
  return ref.read(focusRepositoryProvider).getAllSessions();
});

class ActiveFocusState {
  const ActiveFocusState({
    this.config = const FocusSessionConfig(),
    this.sessionId,
    this.phase = SessionPhase.idle,
    this.previousActivePhase = SessionPhase.focus,
    this.startTime,
    this.remainingSeconds = 25 * 60,
    this.elapsedFocusSeconds = 0,
    this.breaksTaken = 0,
    this.recommendation,
    this.lastActionableAt,
    this.timeline = const [],
    this.lastCompletedSession,
    this.lastCompletedReadings = const [],
  });

  final FocusSessionConfig config;
  final String? sessionId;
  final SessionPhase phase;
  final SessionPhase previousActivePhase;
  final DateTime? startTime;
  final int remainingSeconds;
  final int elapsedFocusSeconds;
  final int breaksTaken;
  final AdaptiveRecommendation? recommendation;
  final DateTime? lastActionableAt;
  final List<SessionTimelineEvent> timeline;
  final FocusSession? lastCompletedSession;
  final List<BiometricReading> lastCompletedReadings;

  int get totalPhaseSeconds =>
      (phase == SessionPhase.shortBreak
          ? config.shortBreakMin
          : phase == SessionPhase.longBreak
              ? config.longBreakMin
              : config.focusDurationMin) *
      60;

  double get progress {
    final total = totalPhaseSeconds;
    if (total <= 0) return 0;
    return ((total - remainingSeconds) / total).clamp(0.0, 1.0);
  }

  bool get isRunning =>
      phase == SessionPhase.focus ||
      phase == SessionPhase.shortBreak ||
      phase == SessionPhase.longBreak;

  ActiveFocusState copyWith({
    FocusSessionConfig? config,
    String? sessionId,
    SessionPhase? phase,
    SessionPhase? previousActivePhase,
    DateTime? startTime,
    int? remainingSeconds,
    int? elapsedFocusSeconds,
    int? breaksTaken,
    AdaptiveRecommendation? recommendation,
    DateTime? lastActionableAt,
    List<SessionTimelineEvent>? timeline,
    FocusSession? lastCompletedSession,
    List<BiometricReading>? lastCompletedReadings,
  }) {
    return ActiveFocusState(
      config: config ?? this.config,
      sessionId: sessionId ?? this.sessionId,
      phase: phase ?? this.phase,
      previousActivePhase: previousActivePhase ?? this.previousActivePhase,
      startTime: startTime ?? this.startTime,
      remainingSeconds: remainingSeconds ?? this.remainingSeconds,
      elapsedFocusSeconds: elapsedFocusSeconds ?? this.elapsedFocusSeconds,
      breaksTaken: breaksTaken ?? this.breaksTaken,
      recommendation: recommendation ?? this.recommendation,
      lastActionableAt: lastActionableAt ?? this.lastActionableAt,
      timeline: timeline ?? this.timeline,
      lastCompletedSession: lastCompletedSession ?? this.lastCompletedSession,
      lastCompletedReadings:
          lastCompletedReadings ?? this.lastCompletedReadings,
    );
  }
}

final activeFocusProvider =
    StateNotifierProvider<FocusSessionController, ActiveFocusState>(
  (ref) => FocusSessionController(ref),
);

/// Manages the focus timer independently of SmartSpectra availability.
/// Never auto-stops or interrupts a user's focus work based on biometrics.
class FocusSessionController extends StateNotifier<ActiveFocusState> {
  FocusSessionController(this._ref) : super(const ActiveFocusState());

  final Ref _ref;
  final AdaptiveFocusEngine _adaptiveEngine = AdaptiveFocusEngine();
  final _uuid = const Uuid();
  Timer? _timer;
  List<BiometricReading> _sessionReadings = [];

  void updateConfig(FocusSessionConfig config) {
    state = state.copyWith(
      config: config,
      remainingSeconds: config.focusDurationMin * 60,
    );
  }

  void startSession(FocusSessionConfig config) {
    _timer?.cancel();
    _sessionReadings = [];
    final id = _uuid.v4();
    final now = DateTime.now();

    _ref.read(biometricControllerProvider.notifier).setActiveSessionId(id);

    state = ActiveFocusState(
      config: config,
      sessionId: id,
      phase: SessionPhase.focus,
      previousActivePhase: SessionPhase.focus,
      startTime: now,
      remainingSeconds: config.focusDurationMin * 60,
      elapsedFocusSeconds: 0,
      breaksTaken: 0,
      timeline: [
        SessionTimelineEvent(
          timestamp: now,
          label: 'Session Started',
          detail: '${config.focusDurationMin} min target',
        ),
      ],
    );

    _evaluateAdaptation();
    _startTicker();
  }

  void pauseSession() {
    if (!state.isRunning) return;
    _timer?.cancel();
    final now = DateTime.now();
    state = state.copyWith(
      previousActivePhase: state.phase,
      phase: SessionPhase.paused,
      timeline: [
        ...state.timeline,
        SessionTimelineEvent(
          timestamp: now,
          label: 'Paused',
          detail: 'Paused by user',
        ),
      ],
    );
  }

  void resumeSession() {
    if (state.phase != SessionPhase.paused) return;
    final now = DateTime.now();
    state = state.copyWith(
      phase: state.previousActivePhase,
      timeline: [
        ...state.timeline,
        SessionTimelineEvent(
          timestamp: now,
          label: 'Resumed',
          detail: state.previousActivePhase.label,
        ),
      ],
    );
    _startTicker();
  }

  void startShortBreak() {
    _timer?.cancel();
    final now = DateTime.now();
    state = state.copyWith(
      phase: SessionPhase.shortBreak,
      previousActivePhase: SessionPhase.shortBreak,
      remainingSeconds: state.config.shortBreakMin * 60,
      breaksTaken: state.breaksTaken + 1,
      timeline: [
        ...state.timeline,
        SessionTimelineEvent(
          timestamp: now,
          label: 'Short Break',
          detail: '${state.config.shortBreakMin} min optional break',
        ),
      ],
    );
    _startTicker();
  }

  void dismissRecommendation() {
    final now = DateTime.now();
    state = state.copyWith(
      lastActionableAt: now,
      recommendation: AdaptiveRecommendation(
        type: AdaptiveActionType.continueSession,
        title: 'Continue Focusing',
        message: 'Suggestion dismissed. Focus at your own pace.',
        reason: 'User chose to continue.',
        generatedAt: now,
      ),
    );
  }

  /// Uploads the session totals (never readings or video) when the person is
  /// signed in and has turned on cloud sync. A failure leaves it on the phone.
  Future<void> _syncToCloud(
      FocusSession session, List<BiometricReading> readings) async {
    if (_ref.read(authProvider).user?.cloudSyncEnabled != true) return;
    try {
      await _ref
          .read(apiClientProvider)
          .putSession(session.id, buildSessionAggregate(session, readings));
    } on ApiException {
      // Kept locally; the session list on the phone is the source of truth.
    }
  }

  Future<FocusSession> finishSession({bool completed = false}) async {
    _timer?.cancel();
    final now = DateTime.now();
    final bioSnapshot = _ref.read(biometricControllerProvider);
    final session = FocusSession(
      id: state.sessionId ?? _uuid.v4(),
      sessionName: state.config.sessionName,
      startTime: state.startTime ?? now,
      endTime: now,
      targetDurationMin: state.config.focusDurationMin,
      actualDurationSec: state.elapsedFocusSeconds,
      shortBreakMin: state.config.shortBreakMin,
      longBreakMin: state.config.longBreakMin,
      completed: completed,
      breaksTaken: state.breaksTaken,
      biometricAdaptationEnabled: state.config.biometricAdaptationEnabled,
      aiRecommendationsEnabled: state.config.aiRecommendationsEnabled,
      usedDemoMode: bioSnapshot.demoModeActive,
    );

    try {
      await _ref.read(focusRepositoryProvider).saveSession(session);
      _ref.invalidate(focusHistoryProvider);
    } catch (_) {
      // Allow completion screen to render even if local storage is unavailable.
    }
    unawaited(_syncToCloud(session, List.of(_sessionReadings)));

    _ref.read(biometricControllerProvider.notifier).setActiveSessionId(null);

    state = state.copyWith(
      phase: SessionPhase.completed,
      lastCompletedSession: session,
      lastCompletedReadings: List.unmodifiable(_sessionReadings),
      timeline: [
        ...state.timeline,
        SessionTimelineEvent(
          timestamp: now,
          label: completed ? 'Completed' : 'Ended Early',
          detail: '${(session.actualDurationSec / 60).round()} min recorded',
        ),
      ],
    );
    return session;
  }

  void _startTicker() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final remaining = state.remainingSeconds - 1;
      final elapsed = state.phase == SessionPhase.focus
          ? state.elapsedFocusSeconds + 1
          : state.elapsedFocusSeconds;

      // Collect latest live reading if fresh.
      final latest = _ref.read(biometricControllerProvider).latestReading;
      if (latest != null &&
          (_sessionReadings.isEmpty ||
              _sessionReadings.last.id != latest.id)) {
        _sessionReadings.add(latest);
      }

      if (remaining <= 0) {
        if (state.phase == SessionPhase.focus) {
          unawaited(finishSession(completed: true));
        } else {
          // Break finished -> return to focus phase gently.
          _timer?.cancel();
          state = state.copyWith(
            phase: SessionPhase.paused,
            previousActivePhase: SessionPhase.focus,
            remainingSeconds: state.config.focusDurationMin * 60,
          );
        }
        return;
      }

      state = state.copyWith(
        remainingSeconds: remaining,
        elapsedFocusSeconds: elapsed,
      );

      // Re-evaluate adaptive engine every 5 seconds while focusing.
      if (elapsed > 0 && elapsed % 5 == 0 && state.phase == SessionPhase.focus) {
        _evaluateAdaptation();
      }
    });
  }

  void _evaluateAdaptation() {
    final rec = _adaptiveEngine.evaluate(
      recentReadings: _sessionReadings,
      biometricAdaptationEnabled: state.config.biometricAdaptationEnabled,
      isSessionActive: state.phase == SessionPhase.focus,
      lastActionableRecommendationAt: state.lastActionableAt,
    );

    DateTime? updatedActionableAt = state.lastActionableAt;
    if (rec.isActionable && state.recommendation?.type != rec.type) {
      updatedActionableAt = rec.generatedAt;
    }

    state = state.copyWith(
      recommendation: rec,
      lastActionableAt: updatedActionableAt,
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
