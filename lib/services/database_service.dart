import 'dart:async';
import 'dart:convert';
import 'package:collection/collection.dart';
import 'dart:io';

import 'dart:math' as math;
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite/sqflite.dart';
import '../models/time_log.dart';
import '../models/study_goal.dart';

const String _kDbName = 'modulix.db';
const String _kLegacyDbName = 'flowmd.db';
const int _kDbVersion = 10;
const String _kLegacyTimeLogsKey = 'flowmd_time_logs_v1';
const String _kMetaLegacyMigrated = 'migrated_legacy_time_logs';

class DatabaseService {
  static DatabaseService? _instance;
  static DatabaseService get instance => _instance ??= DatabaseService._();

  Database? _db;
  Completer<Database>? _initCompleter;
  Future<Database> Function()? _testInitializer;
  Database? _taskIdCheckedDb;
  bool _hasTaskIdCol = true;
  Database? _goalIdCheckedDb;
  bool _hasGoalIdCol = true;

  DatabaseService._();

  Future<Database> get database async {
    if (_db != null && _db!.isOpen) return _db!;
    if (_initCompleter != null) return _initCompleter!.future;
    final completer = Completer<Database>();
    _initCompleter = completer;
    try {
      _db = await (_testInitializer?.call() ?? _initDb());
      completer.complete(_db);
      return _db!;
    } catch (e, st) {
      completer.completeError(e, st);
      // The first caller must also observe the shared future. Otherwise the
      // completer's error is unhandled when no concurrent caller is waiting.
      return await completer.future;
    } finally {
      _initCompleter = null;
    }
  }

  @visibleForTesting
  void setTestDatabase(Database? testDb) {
    _db = testDb;
    _taskIdCheckedDb = null;
    _hasTaskIdCol = true;
    _goalIdCheckedDb = null;
    _hasGoalIdCol = true;
  }

  @visibleForTesting
  void setTestDatabaseInitializer(Future<Database> Function()? initializer) {
    _testInitializer = initializer;
    _taskIdCheckedDb = null;
    _hasTaskIdCol = true;
    _goalIdCheckedDb = null;
    _hasGoalIdCol = true;
  }

  Future<Database> _initDb([String? overridePath]) async {
    String dbPath = inMemoryDatabasePath;
    if (overridePath != null) {
      dbPath = overridePath;
    } else {
      try {
        final docsDir = await getApplicationDocumentsDirectory();
        final newDbFile = File(p.join(docsDir.path, _kDbName));
        final legacyDbFile = File(p.join(docsDir.path, _kLegacyDbName));

        // Zero-data-loss migration: If legacy flowmd.db exists and modulix.db does not,
        // copy legacy database to modulix.db so user records are preserved.
        if (!newDbFile.existsSync() && legacyDbFile.existsSync()) {
          try {
            await legacyDbFile.copy(newDbFile.path);
          } catch (_) {
            dbPath = legacyDbFile.path;
          }
        }
        if (dbPath != legacyDbFile.path) {
          dbPath = newDbFile.path;
        }

        // Clean up legacy database files once newDbFile exists to eliminate 30-40MB duplicate disk usage
        if (newDbFile.existsSync() && legacyDbFile.existsSync()) {
          try {
            await legacyDbFile.delete();
            final legacyWal = File('${legacyDbFile.path}-wal');
            if (legacyWal.existsSync()) await legacyWal.delete();
            final legacyShm = File('${legacyDbFile.path}-shm');
            if (legacyShm.existsSync()) await legacyShm.delete();
          } catch (_) {}
        }
      } catch (_) {
        dbPath = inMemoryDatabasePath;
      }
    }

    final db = await openDatabase(
      dbPath,
      version: _kDbVersion,
      onConfigure: (db) async {
        try {
          await db.execute('PRAGMA foreign_keys = ON;');
          await db.execute('PRAGMA journal_mode = WAL;');
          await db.execute('PRAGMA synchronous = NORMAL;');
          await db.execute(
              'PRAGMA cache_size = -2000;'); // Cap SQLite memory cache to ~2MB
          await db.execute('PRAGMA temp_store = MEMORY;');
          await db.execute(
              'PRAGMA wal_autocheckpoint = 100;'); // Checkpoint every ~400KB to prevent WAL ballooning
        } catch (_) {}
      },
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE time_logs (
            id TEXT PRIMARY KEY,
            subject_id TEXT NOT NULL,
            topic_id TEXT,
            task_id TEXT,
            goal_id TEXT,
            project_id TEXT,
            topic_type TEXT NOT NULL,
            topic_title TEXT NOT NULL,
            chapter_name TEXT NOT NULL,
            duration_secs INTEGER NOT NULL,
            timestamp INTEGER NOT NULL
          )
        ''');

        await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_time_logs_subject ON time_logs(subject_id)');
        await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_time_logs_timestamp ON time_logs(timestamp)');
        await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_time_logs_subject_timestamp ON time_logs(subject_id, timestamp ASC)');

        await db.execute('''
          CREATE TABLE metadata (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
        await _createTasksTables(db);
        await _createOutboxTable(db);
        await _createTaskSyncTracking(db);
        await _createStudyGoalsTableAndTriggers(db);
        await _createPersonalizationTables(db);
        await db.execute(
            'CREATE INDEX idx_time_logs_project_timestamp ON time_logs(project_id, timestamp)');
        await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_time_logs_task_timestamp ON time_logs(task_id, timestamp)');
        await db.execute(
            'CREATE INDEX IF NOT EXISTS idx_time_logs_goal_timestamp ON time_logs(goal_id, timestamp)');
      },
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 6) {
          await db.execute('ALTER TABLE time_logs ADD COLUMN project_id TEXT');
          await db.execute(
              'CREATE INDEX idx_time_logs_project_timestamp ON time_logs(project_id, timestamp)');
        }
        if (oldVersion < 2) {
          await db.execute(
              'CREATE INDEX IF NOT EXISTS idx_time_logs_subject_timestamp ON time_logs(subject_id, timestamp ASC)');
        }
        if (oldVersion < 3) {
          await _createTasksTables(db);
        }
        if (oldVersion < 4) {
          try {
            await db.execute(
                'ALTER TABLE task_projects ADD COLUMN mode TEXT NOT NULL DEFAULT "module"');
          } catch (_) {}
          try {
            await db.execute(
                'ALTER TABLE task_projects ADD COLUMN subject_id TEXT');
          } catch (_) {}
          try {
            await db.execute(
                'ALTER TABLE task_projects ADD COLUMN subject_name TEXT');
          } catch (_) {}
          try {
            await db
                .execute('ALTER TABLE task_projects ADD COLUMN unit_name TEXT');
          } catch (_) {}
          try {
            await db
                .execute('ALTER TABLE task_projects ADD COLUMN deadline TEXT');
          } catch (_) {}
          try {
            await db.execute(
                'ALTER TABLE task_projects ADD COLUMN per_day_modules INTEGER');
          } catch (_) {}
          try {
            await db.execute(
                'ALTER TABLE task_projects ADD COLUMN is_archived INTEGER NOT NULL DEFAULT 0');
          } catch (_) {}
          try {
            await db
                .execute('ALTER TABLE task_items ADD COLUMN module_id TEXT');
          } catch (_) {}
        }
        if (oldVersion < 5) {
          await _createOutboxTable(db);
        }
        if (oldVersion < 7) await _createTaskSyncTracking(db);
        if (oldVersion < 8) {
          try {
            await db.execute('ALTER TABLE time_logs ADD COLUMN task_id TEXT');
          } catch (_) {}
          try {
            await db.execute(
                'CREATE INDEX IF NOT EXISTS idx_time_logs_task_timestamp ON time_logs(task_id, timestamp)');
          } catch (_) {}
        }
        if (oldVersion < 9) {
          await _createStudyGoalsTableAndTriggers(db);
          try {
            await db.execute('ALTER TABLE time_logs ADD COLUMN goal_id TEXT');
          } catch (_) {}
          try {
            await db.execute(
                'CREATE INDEX IF NOT EXISTS idx_time_logs_goal_timestamp ON time_logs(goal_id, timestamp)');
          } catch (_) {}
        }
        if (oldVersion < 10) {
          await _createPersonalizationTables(db);
        }
      },
    );

    // Run legacy migration if needed
    await _migrateLegacyPreferences(db);
    // No dispatcher survives a process restart. Retry interrupted requests;
    // upserts and deletes are idempotent and preserve their retry budget.
    await db.rawUpdate(
        "UPDATE sync_outbox SET status = 'pending' WHERE status = 'in_flight'");

    return db;
  }

  static Future<void> _createPersonalizationTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS personalization_state (
        id TEXT PRIMARY KEY,
        payload_json TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        dirty INTEGER NOT NULL DEFAULT 0
      )
    ''');
    await db.execute('''
      CREATE TABLE IF NOT EXISTS personalization_snapshot (
        id TEXT PRIMARY KEY,
        payload_json TEXT NOT NULL,
        computed_at TEXT NOT NULL
      )
    ''');
  }

  Future<({Map<String, dynamic> payload, bool dirty, DateTime updatedAt})?>
      loadPersonalizationState() async {
    final db = await database;
    final rows = await db.query(
      'personalization_state',
      where: 'id = ?',
      whereArgs: ['local'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    try {
      final decoded = jsonDecode(rows.first['payload_json']?.toString() ?? '{}');
      if (decoded is! Map) return null;
      return (
        payload: Map<String, dynamic>.from(decoded),
        dirty: rows.first['dirty'] == 1,
        updatedAt: DateTime.tryParse(rows.first['updated_at']?.toString() ?? '') ??
            DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      );
    } catch (_) {
      return null;
    }
  }

  Future<void> savePersonalizationState({
    required Map<String, dynamic> payload,
    required DateTime updatedAt,
    required bool dirty,
  }) async {
    final db = await database;
    await db.insert(
      'personalization_state',
      {
        'id': 'local',
        'payload_json': jsonEncode(payload),
        'updated_at': updatedAt.toUtc().toIso8601String(),
        'dirty': dirty ? 1 : 0,
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<Map<String, dynamic>?> loadPersonalizationSnapshot() async {
    final db = await database;
    final rows = await db.query(
      'personalization_snapshot',
      where: 'id = ?',
      whereArgs: ['local'],
      limit: 1,
    );
    if (rows.isEmpty) return null;
    try {
      final decoded = jsonDecode(rows.first['payload_json']?.toString() ?? '{}');
      return decoded is Map ? Map<String, dynamic>.from(decoded) : null;
    } catch (_) {
      return null;
    }
  }

  Future<void> savePersonalizationSnapshot({
    required Map<String, dynamic> payload,
    required DateTime computedAt,
  }) async {
    final db = await database;
    await db.insert(
      'personalization_snapshot',
      {
        'id': 'local',
        'payload_json': jsonEncode(payload),
        'computed_at': computedAt.toUtc().toIso8601String(),
      },
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  static Future<void> _createStudyGoalsTableAndTriggers(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS study_goals (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        subject_id TEXT,
        target_minutes INTEGER,
        is_active INTEGER NOT NULL DEFAULT 1,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL
      )
    ''');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_study_goals_active ON study_goals(is_active, updated_at DESC)');
    for (final operation in ['INSERT', 'UPDATE', 'DELETE']) {
      final row = operation == 'DELETE' ? 'OLD' : 'NEW';
      final deleted = operation == 'DELETE' ? 1 : 0;
      await db.execute('''CREATE TRIGGER IF NOT EXISTS track_study_goals_${operation.toLowerCase()}
        AFTER $operation ON study_goals
        WHEN NOT EXISTS (SELECT 1 FROM metadata WHERE key = 'task_sync_applying' AND value = '1')
        BEGIN
          INSERT INTO task_sync_dirty(kind,id,deleted,revision) VALUES('goal', $row.id, $deleted, 1)
          ON CONFLICT(kind,id) DO UPDATE SET deleted=$deleted, revision=revision+1;
        END''');
    }
  }

  /// Creates the Tasks Hub tables (task_items + task_projects).
  static Future<void> _createTaskSyncTracking(Database db) async {
    await db.execute(
        'CREATE TABLE task_sync_dirty (kind TEXT NOT NULL, id TEXT NOT NULL, deleted INTEGER NOT NULL DEFAULT 0, revision INTEGER NOT NULL DEFAULT 1, allow_restore INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(kind,id))');
    for (final entry
        in {'project': 'task_projects', 'task': 'task_items'}.entries) {
      for (final operation in ['INSERT', 'UPDATE', 'DELETE']) {
        final row = operation == 'DELETE' ? 'OLD' : 'NEW';
        final deleted = operation == 'DELETE' ? 1 : 0;
        await db.execute(
            '''CREATE TRIGGER track_${entry.value}_${operation.toLowerCase()}
          AFTER $operation ON ${entry.value}
          WHEN NOT EXISTS (SELECT 1 FROM metadata WHERE key = 'task_sync_applying' AND value = '1')
          BEGIN
            INSERT INTO task_sync_dirty(kind,id,deleted,revision) VALUES('${entry.key}', $row.id, $deleted, 1)
            ON CONFLICT(kind,id) DO UPDATE SET deleted=$deleted, revision=revision+1;
          END''');
      }
      await db.execute(
          "INSERT INTO task_sync_dirty(kind,id) SELECT '${entry.key}',id FROM ${entry.value}");
    }
  }

  /// Called both in onCreate (fresh install) and onUpgrade v2→v3.
  static Future<void> _createTasksTables(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS task_projects (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        color_hex TEXT NOT NULL DEFAULT '#6B7280',
        icon_name TEXT NOT NULL DEFAULT 'list',
        sort_order INTEGER NOT NULL DEFAULT 0,
        mode TEXT NOT NULL DEFAULT 'module',
        subject_id TEXT,
        subject_name TEXT,
        unit_name TEXT,
        deadline TEXT,
        per_day_modules INTEGER,
        is_archived INTEGER NOT NULL DEFAULT 0,
        created_at TEXT NOT NULL
      )
    ''');

    await db.execute('''
      CREATE TABLE IF NOT EXISTS task_items (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        note TEXT,
        due_date TEXT,
        due_hour INTEGER,
        due_minute INTEGER,
        project_id TEXT,
        priority INTEGER NOT NULL DEFAULT 4,
        is_completed INTEGER NOT NULL DEFAULT 0,
        completed_at TEXT,
        sub_tasks TEXT NOT NULL DEFAULT '[]',
        tags TEXT NOT NULL DEFAULT '[]',
        estimated_minutes INTEGER,
        module_id TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        FOREIGN KEY (project_id) REFERENCES task_projects(id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_task_items_due_date ON task_items(due_date)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_task_items_project_id ON task_items(project_id)');
    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_task_items_is_completed ON task_items(is_completed)');
  }

  /// Creates the durable sync_outbox table for the Linear-style outbox pattern.
  /// Called both in onCreate (fresh install) and onUpgrade v4→v5.
  static Future<void> _createOutboxTable(Database db) async {
    await db.execute('''
      CREATE TABLE IF NOT EXISTS sync_outbox (
        id TEXT PRIMARY KEY,
        table_name TEXT NOT NULL,
        operation TEXT NOT NULL,
        payload TEXT NOT NULL,
        client_mutation_id TEXT UNIQUE,
        status TEXT NOT NULL DEFAULT 'pending',
        retry_count INTEGER NOT NULL DEFAULT 0,
        last_error TEXT,
        created_at INTEGER NOT NULL
      )
    ''');

    await db.execute(
        'CREATE INDEX IF NOT EXISTS idx_sync_outbox_status_created ON sync_outbox(status, created_at ASC)');
  }

  Future<void> _migrateLegacyPreferences(Database db) async {
    try {
      final metaCheck = await db.query(
        'metadata',
        where: 'key = ?',
        whereArgs: [_kMetaLegacyMigrated],
      );

      if (metaCheck.isNotEmpty && metaCheck.first['value'] == 'true') {
        return; // Already migrated
      }

      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_kLegacyTimeLogsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw) as List;
        final batch = db.batch();
        for (final item in decoded) {
          if (item is Map<String, dynamic>) {
            final log = TimeLog.fromJson(item);
            batch.insert(
              'time_logs',
              _logToMap(log),
              conflictAlgorithm: ConflictAlgorithm.replace,
            );
          }
        }
        await batch.commit(noResult: true);
        debugPrint(
            '[DatabaseService] Successfully migrated ${decoded.length} legacy time logs to SQLite.');
      }

      await db.insert(
        'metadata',
        {'key': _kMetaLegacyMigrated, 'value': 'true'},
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    } catch (e) {
      debugPrint('[DatabaseService] Migration notice: $e');
    }
  }

  Future<bool> _supportsTaskId(Database db) async {
    if (identical(_taskIdCheckedDb, db)) return _hasTaskIdCol;
    try {
      final info = await db.rawQuery('PRAGMA table_info(time_logs)');
      _hasTaskIdCol = info.any((col) => col['name']?.toString() == 'task_id');
    } catch (_) {
      _hasTaskIdCol = false;
    }
    _taskIdCheckedDb = db;
    return _hasTaskIdCol;
  }

  Future<bool> _supportsGoalId(Database db) async {
    if (identical(_goalIdCheckedDb, db)) return _hasGoalIdCol;
    try {
      final info = await db.rawQuery('PRAGMA table_info(time_logs)');
      _hasGoalIdCol = info.any((col) => col['name']?.toString() == 'goal_id');
    } catch (_) {
      _hasGoalIdCol = false;
    }
    _goalIdCheckedDb = db;
    return _hasGoalIdCol;
  }

  Map<String, dynamic> _logToMap(
    TimeLog log, {
    bool includeTaskId = true,
    bool includeGoalId = true,
  }) {
    return {
      'id': log.id,
      'subject_id': log.subjectId,
      'topic_id': log.topicId,
      if (includeTaskId) 'task_id': log.taskId,
      if (includeGoalId) 'goal_id': log.goalId,
      'project_id': log.projectId,
      'topic_type': log.topicType,
      'topic_title': log.topicTitle,
      'chapter_name': log.chapterName,
      'duration_secs': log.durationSecs,
      'timestamp': log.timestamp.millisecondsSinceEpoch,
    };
  }

  TimeLog _mapToLog(Map<String, dynamic> map) {
    final rawTaskId = map['task_id']?.toString().trim();
    final rawGoalId = map['goal_id']?.toString().trim();
    return TimeLog(
      id: map['id']?.toString() ?? '',
      subjectId: map['subject_id']?.toString() ?? '',
      topicId: map['topic_id']?.toString(),
      taskId: (rawTaskId == null || rawTaskId.isEmpty) ? null : rawTaskId,
      goalId: (rawGoalId == null || rawGoalId.isEmpty) ? null : rawGoalId,
      projectId: map['project_id']?.toString(),
      topicType: map['topic_type']?.toString() ?? 'standalone',
      topicTitle: map['topic_title']?.toString() ?? '',
      chapterName: map['chapter_name']?.toString() ?? '',
      durationSecs: (map['duration_secs'] as num?)?.toInt() ?? 0,
      timestamp: DateTime.fromMillisecondsSinceEpoch(
        (map['timestamp'] as num?)?.toInt() ??
            DateTime.now().millisecondsSinceEpoch,
      ),
    );
  }

  Future<void> insertTimeLog(TimeLog log) async {
    final db = await database;
    final hasTaskId = await _supportsTaskId(db);
    final hasGoalId = await _supportsGoalId(db);
    await db.insert(
      'time_logs',
      _logToMap(log, includeTaskId: hasTaskId, includeGoalId: hasGoalId),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  /// A newly recorded local log and its cloud upload must commit together.
  /// Its study timestamp can be older than the last sync when review is delayed,
  /// so timestamp-based incremental scans alone cannot discover this write.
  Future<void> insertLocalTimeLog(TimeLog log) async {
    final db = await database;
    final hasTaskId = await _supportsTaskId(db);
    final hasGoalId = await _supportsGoalId(db);
    await db.transaction((txn) => _writeLocalTimeLog(
          txn,
          log,
          includeTaskId: hasTaskId,
          includeGoalId: hasGoalId,
        ));
  }

  Future<void> _writeLocalTimeLog(
    DatabaseExecutor txn,
    TimeLog log, {
    bool includeTaskId = true,
    bool includeGoalId = true,
  }) async {
    final now = DateTime.now();
    final mutationId = 'focus_log_${log.id}';
    final payload = <String, dynamic>{
      'id': log.id,
      'subject_id': log.subjectId,
      'topic_id': log.topicId,
      if (log.taskId != null && log.taskId!.isNotEmpty) 'task_id': log.taskId,
      if (log.goalId != null && log.goalId!.isNotEmpty) 'goal_id': log.goalId,
      if (const bool.fromEnvironment('PROJECT_FOCUS_CLOUD_ENABLED'))
        'project_id': log.projectId,
      'topic_type': log.topicType,
      'topic_title': log.topicTitle,
      'chapter_name': log.chapterName,
      'duration_secs': log.durationSecs,
      'timestamp': log.timestamp.millisecondsSinceEpoch,
    };
    await txn.insert(
        'time_logs',
        _logToMap(log, includeTaskId: includeTaskId, includeGoalId: includeGoalId),
        conflictAlgorithm: ConflictAlgorithm.replace);
    await txn.insert(
        'sync_outbox',
        {
          'id': mutationId,
          'table_name': 'time_logs',
          'operation': 'UPSERT',
          'payload': jsonEncode(payload),
          'client_mutation_id': mutationId,
          'status': 'pending',
          'retry_count': 0,
          'last_error': null,
          'created_at': now.millisecondsSinceEpoch,
        },
        conflictAlgorithm: ConflictAlgorithm.ignore);
  }

  /// Restored logs replace local focus history and its pending uploads together.
  /// Requeue the restored snapshot so an offline restore cannot lose old logs
  /// merely because their study timestamps precede a previous sync cursor.
  Future<void> replaceLocalTimeLogsFromBackup(List<TimeLog> logs) async {
    final db = await database;
    final hasTaskId = await _supportsTaskId(db);
    final hasGoalId = await _supportsGoalId(db);
    await db.transaction((txn) async {
      await txn.delete('time_logs');
      await txn.delete('sync_outbox',
          where: 'table_name = ? AND operation = ?',
          whereArgs: ['time_logs', 'UPSERT']);
      for (final log in logs) {
        await _writeLocalTimeLog(
          txn,
          log,
          includeTaskId: hasTaskId,
          includeGoalId: hasGoalId,
        );
      }
    });
  }

  /// High-performance bulk insert using a single SQLite batch transaction
  Future<void> insertTimeLogsBatch(List<TimeLog> logs) async {
    if (logs.isEmpty) return;
    final db = await database;
    final hasTaskId = await _supportsTaskId(db);
    final hasGoalId = await _supportsGoalId(db);
    final batch = db.batch();
    for (final log in logs) {
      batch.insert(
        'time_logs',
        _logToMap(log, includeTaskId: hasTaskId, includeGoalId: hasGoalId),
        conflictAlgorithm: ConflictAlgorithm.replace,
      );
    }
    await batch.commit(noResult: true);
  }

  // ── Temporary Study Goals CRUD ──────────────────────────────────────────────

  Future<List<StudyGoal>> getStudyGoals({bool activeOnly = false}) async {
    final db = await database;
    final rows = await db.query(
      'study_goals',
      where: activeOnly ? 'is_active = 1' : null,
      orderBy: 'is_active DESC, updated_at DESC',
    );
    return rows.map(StudyGoal.fromDbMap).toList();
  }

  Future<void> upsertStudyGoal(StudyGoal goal) async {
    final db = await database;
    await db.insert(
      'study_goals',
      goal.toDbMap(),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> deleteStudyGoal(String id) async {
    final db = await database;
    await db.delete('study_goals', where: 'id = ?', whereArgs: [id]);
  }

  Future<Map<String, int>> getGoalFocusSeconds(DateTime now) async {
    final db = await database;
    if (!await _supportsGoalId(db)) return const {};
    final rows = await db.rawQuery('''
      SELECT goal_id, SUM(duration_secs) AS seconds
      FROM time_logs
      WHERE goal_id IS NOT NULL
        AND goal_id != ''
        AND duration_secs > 0
        AND timestamp <= ?
      GROUP BY goal_id
    ''', [now.millisecondsSinceEpoch]);
    return {
      for (final row in rows)
        if ((row['goal_id']?.toString() ?? '').isNotEmpty)
          row['goal_id'].toString(): (row['seconds'] as num?)?.toInt() ?? 0,
    };
  }

  /// Single SQL aggregate of recorded focus seconds & session counts per project.
  /// Prefers explicit `time_logs.project_id`; falls back to linked task's project
  /// only when `project_id` is absent, counting every session strictly once.
  Future<Map<String, ({int seconds, int sessions})>> getProjectFocusStats(
      DateTime now) async {
    final db = await database;
    final hasTaskId = await _supportsTaskId(db);
    final nowMs = now.millisecondsSinceEpoch;
    List<Map<String, Object?>> rows;
    try {
      final taskJoinExpr = hasTaskId
          ? "COALESCE(NULLIF(tl.task_id, ''), tl.topic_id)"
          : 'tl.topic_id';
      rows = await db.rawQuery('''
        SELECT COALESCE(NULLIF(tl.project_id, ''), ti.project_id) AS resolved_project_id,
               SUM(tl.duration_secs) AS seconds,
               COUNT(*) AS sessions
        FROM time_logs tl
        LEFT JOIN task_items ti
          ON ti.id = $taskJoinExpr
         AND (tl.project_id IS NULL OR tl.project_id = '')
        WHERE tl.duration_secs > 0
          AND tl.timestamp <= ?
          AND COALESCE(NULLIF(tl.project_id, ''), ti.project_id) IS NOT NULL
          AND COALESCE(NULLIF(tl.project_id, ''), ti.project_id) != ''
        GROUP BY resolved_project_id
      ''', [nowMs]);
    } catch (_) {
      rows = await db.rawQuery('''
        SELECT project_id AS resolved_project_id,
               SUM(duration_secs) AS seconds,
               COUNT(*) AS sessions
        FROM time_logs
        WHERE project_id IS NOT NULL
          AND project_id != ''
          AND duration_secs > 0
          AND timestamp <= ?
        GROUP BY project_id
      ''', [nowMs]);
    }
    return {
      for (final row in rows)
        if ((row['resolved_project_id']?.toString() ?? '').isNotEmpty)
          row['resolved_project_id'].toString(): (
            seconds: (row['seconds'] as num?)?.toInt() ?? 0,
            sessions: (row['sessions'] as num?)?.toInt() ?? 0,
          ),
    };
  }

  Future<List<TimeLog>> getAllTimeLogs() async {
    final db = await database;
    final results = await db.query(
      'time_logs',
      orderBy: 'timestamp ASC',
    );
    return results.map(_mapToLog).toList();
  }

  Future<List<TimeLog>> getTimeLogsForSubject(String subjectId) async {
    final db = await database;
    final results = await db.query(
      'time_logs',
      where: 'subject_id = ?',
      whereArgs: [subjectId],
      orderBy: 'timestamp ASC',
    );
    return results.map(_mapToLog).toList();
  }

  Future<List<TimeLog>> getTimeLogsBetween(DateTime start, DateTime end) async {
    final db = await database;
    final results = await db.query(
      'time_logs',
      where: 'timestamp >= ? AND timestamp <= ?',
      whereArgs: [
        start.millisecondsSinceEpoch,
        end.millisecondsSinceEpoch,
      ],
      orderBy: 'timestamp ASC',
    );
    return results.map(_mapToLog).toList();
  }

  /// High-performance incremental fetch: queries only logs on or after given timestamp
  /// utilizing SQLite index `idx_time_logs_timestamp`.
  Future<List<TimeLog>> getTimeLogsSince(int sinceTimestampMs) async {
    final db = await database;
    final results = await db.query(
      'time_logs',
      where: 'timestamp >= ?',
      whereArgs: [sinceTimestampMs],
      orderBy: 'timestamp ASC',
    );
    return results.map(_mapToLog).toList();
  }

  /// Fast ID check without instantiating full TimeLog model objects
  Future<Set<String>> getExistingLogIds(List<String> ids) async {
    if (ids.isEmpty) return <String>{};
    final db = await database;
    final existing = <String>{};
    const chunkSize = 500;
    for (var i = 0; i < ids.length; i += chunkSize) {
      final end = (i + chunkSize < ids.length) ? i + chunkSize : ids.length;
      final chunk = ids.sublist(i, end);
      final placeholders = List.filled(chunk.length, '?').join(',');
      final res = await db.rawQuery(
        'SELECT id FROM time_logs WHERE id IN ($placeholders)',
        chunk,
      );
      for (final row in res) {
        final id = row['id']?.toString();
        if (id != null) existing.add(id);
      }
    }
    return existing;
  }

  Future<void> deleteTimeLog(String id) async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('time_logs', where: 'id = ?', whereArgs: [id]);
      await txn.delete('sync_outbox',
          where: 'table_name = ? AND operation = ? AND client_mutation_id = ?',
          whereArgs: ['time_logs', 'UPSERT', 'focus_log_$id']);
    });
  }

  Future<void> clearAllTimeLogs() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('time_logs');
      await txn.delete('sync_outbox',
          where: 'table_name = ? AND operation = ?',
          whereArgs: ['time_logs', 'UPSERT']);
    });
  }

  /// Clears all tasks and project groupings from Tasks Hub SQLite tables
  Future<void> clearAllTasksData() async {
    try {
      final db = await database;
      await db.delete('task_items');
      await db.delete('task_projects');
    } catch (_) {}
  }

  /// Atomically purges all user data tables in SQLite (used on complete account purge)
  Future<void> resetAllDatabases() async {
    final db = await database;
    await db.transaction((txn) async {
      await txn.delete('time_logs');
      try {
        await txn.delete('task_items');
      } catch (_) {}
      try {
        await txn.delete('task_projects');
      } catch (_) {}
      try {
        await txn.delete('sync_outbox');
      } catch (_) {}
      await txn.delete('task_sync_dirty');
    });
  }

  Future<int> getDatabaseSizeBytes() async {
    try {
      final docsDir = await getApplicationDocumentsDirectory();
      final dbPath = p.join(docsDir.path, _kDbName);
      final file = File(dbPath);
      if (await file.exists()) {
        return await file.length();
      }
    } catch (_) {}
    return 0;
  }

  /// High-performance native SQLite aggregation across study time windows.
  /// Executes inside SQLite C-engine, avoiding allocating thousands of TimeLog instances in Dart heap.
  Future<Map<String, int>> getStudyTimeBreakdown({
    required int todayStartMs,
    required int weekStartMs,
    required int monthStartMs,
  }) async {
    final db = await database;
    final results = await db.rawQuery('''
      SELECT
        COALESCE(SUM(duration_secs), 0) AS total,
        COALESCE(SUM(CASE WHEN timestamp >= ? THEN duration_secs ELSE 0 END), 0) AS daily,
        COALESCE(SUM(CASE WHEN timestamp >= ? THEN duration_secs ELSE 0 END), 0) AS weekly,
        COALESCE(SUM(CASE WHEN timestamp >= ? THEN duration_secs ELSE 0 END), 0) AS monthly
      FROM time_logs
    ''', [todayStartMs, weekStartMs, monthStartMs]);

    if (results.isEmpty) {
      return {'total': 0, 'daily': 0, 'weekly': 0, 'monthly': 0};
    }

    final row = results.first;
    return {
      'total': (row['total'] as num?)?.toInt() ?? 0,
      'daily': (row['daily'] as num?)?.toInt() ?? 0,
      'weekly': (row['weekly'] as num?)?.toInt() ?? 0,
      'monthly': (row['monthly'] as num?)?.toInt() ?? 0,
    };
  }

  /// High-performance count of logs pending sync since given timestamp.
  /// Executes directly in SQLite without fetching rows.
  Future<int> getPendingTimeLogsCount(int sinceMs) async {
    final db = await database;
    if (sinceMs <= 0) {
      final res = await db.rawQuery('SELECT COUNT(*) as count FROM time_logs');
      return (res.first['count'] as num?)?.toInt() ?? 0;
    }
    final res = await db.rawQuery(
      'SELECT COUNT(*) as count FROM time_logs WHERE timestamp > ?',
      [sinceMs],
    );
    return (res.first['count'] as num?)?.toInt() ?? 0;
  }

  /// Enqueues an offline mutation into the durable SQLite outbox (Linear-style).
  Future<void> enqueueOutboxMutation({
    required String tableName,
    required String operation,
    required Map<String, dynamic> payload,
    String? clientMutationId,
  }) async {
    final db = await database;
    final now = DateTime.now().millisecondsSinceEpoch;
    final id = 'mut_${now}_${math.Random().nextInt(999999)}';
    final mutId = clientMutationId ?? id;

    await db.insert(
      'sync_outbox',
      {
        'id': id,
        'table_name': tableName,
        'operation': operation,
        'payload': jsonEncode(payload),
        'client_mutation_id': mutId,
        'status': 'pending',
        'retry_count': 0,
        'last_error': null,
        'created_at': now,
      },
      conflictAlgorithm: ConflictAlgorithm.ignore,
    );
  }

  /// Collapse identical full snapshots left by older clients. Keep the newest
  /// copy, every distinct value, and all in-flight/retried/failed operations.
  /// Keyset pages and a bounded comparison cache avoid loading a large backlog.
  Future<int> compactDuplicatePendingSnapshots() async {
    final db = await database;
    const equality = DeepCollectionEquality();
    return db.transaction((txn) async {
      final seen = <int, List<Map<String, dynamic>>>{};
      var cached = 0;
      var removed = 0;
      int? cursorTime;
      String? cursorId;
      while (true) {
        final rows = await txn.query('sync_outbox',
            columns: ['id', 'table_name', 'payload', 'created_at'],
            where:
                "status = 'pending' AND retry_count = 0 AND operation = 'UPSERT' "
                "AND table_name IN ('profiles','study_editions','daily_tasks')"
                '${cursorTime == null ? '' : ' AND (created_at < ? OR (created_at = ? AND id < ?))'}',
            whereArgs:
                cursorTime == null ? null : [cursorTime, cursorTime, cursorId],
            orderBy: 'created_at DESC, id DESC',
            limit: 500);
        if (rows.isEmpty) break;
        final duplicateIds = <String>[];
        for (final row in rows) {
          try {
            final decoded = jsonDecode(row['payload'].toString());
            if (decoded is! Map<String, dynamic>) continue;
            final content = Map<String, dynamic>.from(decoded)
              ..remove('updated_at');
            final snapshot = <String, dynamic>{
              'table': row['table_name'],
              'content': content,
            };
            final hash = equality.hash(snapshot);
            final bucket = seen[hash];
            if (bucket != null &&
                bucket.any((entry) => equality.equals(entry, snapshot))) {
              duplicateIds.add(row['id'].toString());
            } else if (cached < 500) {
              (seen[hash] ??= []).add(snapshot);
              cached++;
            }
          } catch (_) {
            // Malformed entries remain available to normal retry/DLQ handling.
          }
        }
        if (duplicateIds.isNotEmpty) {
          removed += await txn.delete('sync_outbox',
              where:
                  'id IN (${List.filled(duplicateIds.length, '?').join(',')})',
              whereArgs: duplicateIds);
        }
        cursorTime = (rows.last['created_at'] as num).toInt();
        cursorId = rows.last['id'].toString();
      }
      return removed;
    });
  }

  /// Retrieves pending outbox mutations ordered chronologically (FIFO).
  /// Excludes poison pills that have exceeded maximum retry attempts.
  Future<List<Map<String, dynamic>>> getPendingOutboxMutations(
      {int limit = 50}) async {
    final db = await database;
    final rows = await db.query(
      'sync_outbox',
      where: 'status = ? AND retry_count < ?',
      whereArgs: ['pending', 5],
      orderBy: 'created_at ASC, rowid ASC',
      limit: limit,
    );
    return rows;
  }

  /// Retrieves all outbox mutations (pending, in_flight, failed) for diagnostics inspection.
  Future<List<Map<String, dynamic>>> getAllOutboxEntries(
      {int limit = 100}) async {
    try {
      final db = await database;
      return await db.query(
        'sync_outbox',
        orderBy: 'created_at DESC',
        limit: limit,
      );
    } catch (_) {
      return [];
    }
  }

  /// Resets a dead-letter poison pill back to 'pending' with 0 retries.
  Future<void> retryFailedOutboxMutation(String id) async {
    final db = await database;
    await db.rawUpdate(
      "UPDATE sync_outbox SET status = 'pending', retry_count = 0, last_error = NULL WHERE id = ?",
      [id],
    );
  }

  /// Marks outbox items as in-flight during sync dispatch.
  Future<void> markOutboxInFlight(List<String> ids) async {
    if (ids.isEmpty) return;
    final db = await database;
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.rawUpdate(
      'UPDATE sync_outbox SET status = ? WHERE id IN ($placeholders)',
      ['in_flight', ...ids],
    );
  }

  /// Completes outbox mutations (purges processed items so the outbox remains lean).
  Future<void> completeOutboxMutations(List<String> ids) async {
    if (ids.isEmpty) return;
    final db = await database;
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.delete(
      'sync_outbox',
      where: 'id IN ($placeholders)',
      whereArgs: ids,
    );
  }

  /// Records mutation failure and marks poison pills as 'failed' (Dead Letter Queue) after 5 attempts.
  Future<void> failOutboxMutation(String id, String error) async {
    final db = await database;
    await db.rawUpdate(
      "UPDATE sync_outbox SET status = CASE WHEN retry_count + 1 >= 5 THEN 'failed' ELSE 'pending' END, retry_count = retry_count + 1, last_error = ? WHERE id = ?",
      [error, id],
    );
  }

  /// Clears all entries from the durable outbox (used on sign-out to prevent cross-account mutation leak).
  Future<void> clearOutbox() async {
    try {
      final db = await database;
      await db.delete('sync_outbox');
    } catch (_) {}
  }

  /// High-performance count of pending outbox mutations.
  Future<int> getPendingOutboxCount() async {
    try {
      final db = await database;
      final result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM sync_outbox WHERE status = ? AND retry_count < 5',
        ['pending'],
      );
      return Sqflite.firstIntValue(result) ?? 0;
    } catch (_) {
      return 0;
    }
  }

  /// Checks whether there are pending or in-flight mutations for a specific table.
  Future<bool> hasPendingOutboxForTable(String tableName) async {
    try {
      final db = await database;
      final result = await db.rawQuery(
        'SELECT COUNT(*) as count FROM sync_outbox WHERE table_name = ? AND status IN (?, ?) AND retry_count < 5',
        [tableName, 'pending', 'in_flight'],
      );
      final count = Sqflite.firstIntValue(result) ?? 0;
      return count > 0;
    } catch (_) {
      return false;
    }
  }

  /// Purges old completed and dead-letter outbox rows if any remain.
  Future<void> purgeCompletedOutbox() async {
    try {
      final db = await database;
      await db.delete('sync_outbox',
          where: 'status IN (?, ?)', whereArgs: ['completed', 'failed']);
    } catch (_) {}
  }

  /// Compresses database on disk, checkpoints WAL to 0 bytes, and runs incremental vacuum.
  Future<void> optimizeStorage() async {
    try {
      final db = await database;
      await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE);');
      await db.execute('PRAGMA incremental_vacuum;');
    } catch (_) {}
  }

  /// Closes database connection cleanly (useful for tests and teardown)
  Future<void> close() async {
    if (_db != null && _db!.isOpen) {
      await _db!.close();
      _db = null;
    }
  }
}
