import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Local SQLite database storing minimal structured metadata.
/// Raw video and facial imagery are NEVER stored.
class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  static const String _dbName = 'focusflow_ai.db';
  static const int _dbVersion = 1;

  Database? _database;

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _init();
    return _database!;
  }

  Future<Database> _init() async {
    final dir = await getDatabasesPath();
    final path = p.join(dir, _dbName);
    return openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
      onConfigure: (db) async {
        await db.execute('PRAGMA foreign_keys = ON');
      },
    );
  }

  Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE user_profiles (
        id TEXT PRIMARY KEY,
        display_name TEXT NOT NULL,
        email TEXT,
        created_at INTEGER NOT NULL,
        preferences_json TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE focus_sessions (
        id TEXT PRIMARY KEY,
        session_name TEXT NOT NULL,
        start_time INTEGER NOT NULL,
        end_time INTEGER,
        target_duration_min INTEGER NOT NULL,
        actual_duration_sec INTEGER NOT NULL,
        short_break_min INTEGER NOT NULL,
        long_break_min INTEGER NOT NULL,
        completed INTEGER NOT NULL DEFAULT 0,
        breaks_taken INTEGER NOT NULL DEFAULT 0,
        biometric_adaptation_enabled INTEGER NOT NULL DEFAULT 0,
        ai_recommendations_enabled INTEGER NOT NULL DEFAULT 0,
        used_demo_mode INTEGER NOT NULL DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE biometric_readings (
        id TEXT PRIMARY KEY,
        session_id TEXT,
        timestamp INTEGER NOT NULL,
        pulse REAL,
        breathing_rate REAL,
        hrv_rmssd REAL,
        hrv_sdnn REAL,
        signal_quality TEXT NOT NULL,
        confidence REAL,
        is_stable INTEGER NOT NULL DEFAULT 0,
        is_demo INTEGER NOT NULL DEFAULT 0,
        FOREIGN KEY (session_id) REFERENCES focus_sessions (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE INDEX idx_biometric_readings_timestamp
      ON biometric_readings (timestamp)
    ''');

    await db.execute('''
      CREATE INDEX idx_biometric_readings_session
      ON biometric_readings (session_id)
    ''');

    await db.execute('''
      CREATE TABLE ai_insights (
        id TEXT PRIMARY KEY,
        session_id TEXT,
        summary TEXT NOT NULL,
        recommendations_json TEXT NOT NULL,
        patterns_json TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        FOREIGN KEY (session_id) REFERENCES focus_sessions (id) ON DELETE CASCADE
      )
    ''');

    await db.execute('''
      CREATE TABLE consent_records (
        id TEXT PRIMARY KEY,
        consent_type TEXT NOT NULL,
        consent_version TEXT NOT NULL,
        granted INTEGER NOT NULL,
        timestamp INTEGER NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE coach_messages (
        id TEXT PRIMARY KEY,
        role TEXT NOT NULL,
        content TEXT NOT NULL,
        session_id TEXT,
        created_at INTEGER NOT NULL
      )
    ''');
  }

  /// Deletes all user session history, readings, AI insights, and chat logs.
  Future<void> deleteAllHistory() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('biometric_readings');
      await txn.delete('ai_insights');
      await txn.delete('focus_sessions');
      await txn.delete('coach_messages');
    });
  }

  /// Deletes readings older than the configured retention period in days.
  Future<int> pruneOldReadings(int retentionDays) async {
    final db = await database;
    final cutoff = DateTime.now()
        .subtract(Duration(days: retentionDays))
        .millisecondsSinceEpoch;
    return db.delete(
      'biometric_readings',
      where: 'timestamp < ?',
      whereArgs: [cutoff],
    );
  }
}
