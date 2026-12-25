import 'package:flutter/foundation.dart';

/// Focus session entity persisted in SQLite (`focus_sessions`).
class FocusSession {
  const FocusSession({
    required this.id,
    required this.sessionName,
    required this.startTime,
    this.endTime,
    required this.targetDurationMin,
    required this.actualDurationSec,
    required this.shortBreakMin,
    required this.longBreakMin,
    required this.completed,
    required this.breaksTaken,
    required this.biometricAdaptationEnabled,
    required this.aiRecommendationsEnabled,
    this.usedDemoMode = false,
  });

  final String id;
  final String sessionName;
  final DateTime startTime;
  final DateTime? endTime;
  final int targetDurationMin;
  final int actualDurationSec;
  final int shortBreakMin;
  final int longBreakMin;
  final bool completed;
  final int breaksTaken;
  final bool biometricAdaptationEnabled;
  final bool aiRecommendationsEnabled;
  final bool usedDemoMode;

  Map<String, Object?> toMap() {
    return {
      'id': id,
      'session_name': sessionName,
      'start_time': startTime.millisecondsSinceEpoch,
      'end_time': endTime?.millisecondsSinceEpoch,
      'target_duration_min': targetDurationMin,
      'actual_duration_sec': actualDurationSec,
      'short_break_min': shortBreakMin,
      'long_break_min': longBreakMin,
      'completed': completed ? 1 : 0,
      'breaks_taken': breaksTaken,
      'biometric_adaptation_enabled': biometricAdaptationEnabled ? 1 : 0,
      'ai_recommendations_enabled': aiRecommendationsEnabled ? 1 : 0,
      'used_demo_mode': usedDemoMode ? 1 : 0,
    };
  }

  factory FocusSession.fromMap(Map<String, Object?> map) {
    final endMs = map['end_time'] as int?;
    return FocusSession(
      id: map['id'] as String,
      sessionName: map['session_name'] as String,
      startTime: DateTime.fromMillisecondsSinceEpoch(map['start_time'] as int),
      endTime: endMs != null ? DateTime.fromMillisecondsSinceEpoch(endMs) : null,
      targetDurationMin: map['target_duration_min'] as int,
      actualDurationSec: map['actual_duration_sec'] as int,
      shortBreakMin: map['short_break_min'] as int,
      longBreakMin: map['long_break_min'] as int,
      completed: (map['completed'] as int? ?? 0) == 1,
      breaksTaken: map['breaks_taken'] as int? ?? 0,
      biometricAdaptationEnabled:
          (map['biometric_adaptation_enabled'] as int? ?? 0) == 1,
      aiRecommendationsEnabled:
          (map['ai_recommendations_enabled'] as int? ?? 0) == 1,
      usedDemoMode: (map['used_demo_mode'] as int? ?? 0) == 1,
    );
  }
}

enum SessionPhase {
  idle,
  focus,
  shortBreak,
  longBreak,
  paused,
  completed,
}

extension SessionPhaseX on SessionPhase {
  String get label {
    switch (this) {
      case SessionPhase.idle:
        return 'Ready';
      case SessionPhase.focus:
        return 'Deep Focus';
      case SessionPhase.shortBreak:
        return 'Short Break';
      case SessionPhase.longBreak:
        return 'Long Break';
      case SessionPhase.paused:
        return 'Paused';
      case SessionPhase.completed:
        return 'Completed';
    }
  }
}

@immutable
class FocusSessionConfig {
  const FocusSessionConfig({
    this.sessionName = 'Focus Session',
    this.focusDurationMin = 25,
    this.shortBreakMin = 5,
    this.longBreakMin = 15,
    this.biometricAdaptationEnabled = true,
    this.aiRecommendationsEnabled = true,
  });

  final String sessionName;
  final int focusDurationMin;
  final int shortBreakMin;
  final int longBreakMin;
  final bool biometricAdaptationEnabled;
  final bool aiRecommendationsEnabled;

  FocusSessionConfig copyWith({
    String? sessionName,
    int? focusDurationMin,
    int? shortBreakMin,
    int? longBreakMin,
    bool? biometricAdaptationEnabled,
    bool? aiRecommendationsEnabled,
  }) {
    return FocusSessionConfig(
      sessionName: sessionName ?? this.sessionName,
      focusDurationMin: focusDurationMin ?? this.focusDurationMin,
      shortBreakMin: shortBreakMin ?? this.shortBreakMin,
      longBreakMin: longBreakMin ?? this.longBreakMin,
      biometricAdaptationEnabled:
          biometricAdaptationEnabled ?? this.biometricAdaptationEnabled,
      aiRecommendationsEnabled:
          aiRecommendationsEnabled ?? this.aiRecommendationsEnabled,
    );
  }
}

class SessionTimelineEvent {
  const SessionTimelineEvent({
    required this.timestamp,
    required this.label,
    required this.detail,
  });

  final DateTime timestamp;
  final String label;
  final String detail;
}
