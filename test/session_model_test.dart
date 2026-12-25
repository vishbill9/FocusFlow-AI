import 'package:flutter_test/flutter_test.dart';
import 'package:focusflow_ai/features/focus/domain/focus_models.dart';

void main() {
  test('FocusSession round-trips cleanly through SQLite map', () {
    final start = DateTime(2026, 12, 25, 8, 30);
    final end = DateTime(2026, 12, 25, 8, 55);
    final session = FocusSession(
      id: 'sess-123',
      sessionName: 'Exam Prep',
      startTime: start,
      endTime: end,
      targetDurationMin: 25,
      actualDurationSec: 1500,
      shortBreakMin: 5,
      longBreakMin: 15,
      completed: true,
      breaksTaken: 1,
      biometricAdaptationEnabled: true,
      aiRecommendationsEnabled: false,
      usedDemoMode: false,
    );

    final restored = FocusSession.fromMap(session.toMap());
    expect(restored.id, 'sess-123');
    expect(restored.sessionName, 'Exam Prep');
    expect(restored.startTime, start);
    expect(restored.endTime, end);
    expect(restored.completed, true);
    expect(restored.usedDemoMode, false);
  });
}
