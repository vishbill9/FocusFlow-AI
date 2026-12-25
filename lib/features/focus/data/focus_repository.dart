import 'package:sqflite/sqflite.dart';

import '../../../core/database/app_database.dart';
import '../../biometrics/domain/biometric_models.dart';
import '../domain/focus_models.dart';

class FocusRepository {
  Future<void> saveSession(FocusSession session) async {
    final db = await AppDatabase.instance.database;
    await db.insert(
      'focus_sessions',
      session.toMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<List<FocusSession>> getAllSessions({int limit = 100}) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'focus_sessions',
      orderBy: 'start_time DESC',
      limit: limit,
    );
    return rows.map(FocusSession.fromMap).toList();
  }

  Future<List<FocusSession>> getSessionsSince(DateTime since) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'focus_sessions',
      where: 'start_time >= ?',
      whereArgs: [since.millisecondsSinceEpoch],
      orderBy: 'start_time DESC',
    );
    return rows.map(FocusSession.fromMap).toList();
  }

  Future<List<BiometricReading>> getReadingsForSession(String sessionId) async {
    final db = await AppDatabase.instance.database;
    final rows = await db.query(
      'biometric_readings',
      where: 'session_id = ?',
      whereArgs: [sessionId],
      orderBy: 'timestamp ASC',
    );
    return rows.map(BiometricReading.fromMap).toList();
  }
}
