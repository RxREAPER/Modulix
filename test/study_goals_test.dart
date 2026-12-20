import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:modulix/models/study_goal.dart';
import 'package:modulix/models/time_log.dart';
import 'package:modulix/services/database_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
  });

  group('StudyGoal model', () {
    test('serializes and deserializes defensively with no end date', () {
      final now = DateTime.utc(2026, 12, 20, 9, 0);
      final goal = StudyGoal(
        id: 'goal_1',
        title: 'Revise Pathology',
        subjectId: 'pathology',
        targetMinutes: 120,
        isActive: true,
        createdAt: now,
        updatedAt: now,
      );
      final map = goal.toDbMap();
      expect(map.containsKey('deadline'), isFalse);
      expect(map.containsKey('end_date'), isFalse);
      expect(map.containsKey('activity_type'), isFalse);

      final parsed = StudyGoal.fromDbMap({
        ...map,
        'target_minutes': '90',
        'is_active': '1',
      });
      expect(parsed.id, 'goal_1');
      expect(parsed.title, 'Revise Pathology');
      expect(parsed.subjectId, 'pathology');
      expect(parsed.targetMinutes, 90);
      expect(parsed.isActive, isTrue);
    });

    test('TimeLog preserves goalId through JSON round-trip', () {
      final log = TimeLog(
        id: 'log_g1',
        subjectId: 'pathology',
        goalId: 'goal_1',
        topicType: 'standalone',
        topicTitle: 'Revise Pathology',
        durationSecs: 1800,
        timestamp: DateTime.utc(2026, 12, 20, 10, 0),
      );
      final decoded = TimeLog.fromJson(log.toJson());
      expect(decoded.goalId, 'goal_1');
      expect(decoded.taskId, isNull);
    });
  });

  group('SQLite v9 study_goals & goal_id persistence', () {
    test('creates study_goals, tracks dirty triggers, and sums real goal focus',
        () async {
      final db = await databaseFactoryFfi.openDatabase(
        inMemoryDatabasePath,
        options: OpenDatabaseOptions(
          version: 9,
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
                'CREATE TABLE metadata (key TEXT PRIMARY KEY, value TEXT NOT NULL)');
            await db.execute(
                'CREATE TABLE task_sync_dirty (kind TEXT NOT NULL, id TEXT NOT NULL, deleted INTEGER NOT NULL DEFAULT 0, revision INTEGER NOT NULL DEFAULT 1, allow_restore INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(kind,id))');
            await db.execute('''
              CREATE TABLE study_goals (
                id TEXT PRIMARY KEY,
                title TEXT NOT NULL,
                subject_id TEXT,
                target_minutes INTEGER,
                is_active INTEGER NOT NULL DEFAULT 1,
                created_at TEXT NOT NULL,
                updated_at TEXT NOT NULL
              )
            ''');
            for (final operation in ['INSERT', 'UPDATE', 'DELETE']) {
              final row = operation == 'DELETE' ? 'OLD' : 'NEW';
              final deleted = operation == 'DELETE' ? 1 : 0;
              await db.execute('''
                CREATE TRIGGER track_study_goals_${operation.toLowerCase()}
                AFTER $operation ON study_goals
                WHEN NOT EXISTS (SELECT 1 FROM metadata WHERE key = 'task_sync_applying' AND value = '1')
                BEGIN
                  INSERT INTO task_sync_dirty(kind,id,deleted,revision) VALUES('goal', $row.id, $deleted, 1)
                  ON CONFLICT(kind,id) DO UPDATE SET deleted=$deleted, revision=revision+1;
                END
              ''');
            }
          },
        ),
      );
      DatabaseService.instance.setTestDatabase(db);
      addTearDown(() async {
        DatabaseService.instance.setTestDatabase(null);
        await db.close();
      });

      final now = DateTime.now().toUtc();
      final goal = StudyGoal(
        id: 'goal_test_1',
        title: 'Focus on Pharma',
        subjectId: 'pharmacology',
        targetMinutes: 60,
        createdAt: now,
        updatedAt: now,
      );
      await DatabaseService.instance.upsertStudyGoal(goal);

      final loaded = await DatabaseService.instance.getStudyGoals(activeOnly: true);
      expect(loaded.length, 1);
      expect(loaded.first.title, 'Focus on Pharma');

      final dirtyRows = await db.query('task_sync_dirty',
          where: 'kind = ? AND id = ?', whereArgs: ['goal', 'goal_test_1']);
      expect(dirtyRows.length, 1);
      expect(dirtyRows.first['deleted'], 0);

      await DatabaseService.instance.insertTimeLog(TimeLog(
        id: 'tl_goal_1',
        subjectId: 'pharmacology',
        goalId: 'goal_test_1',
        topicType: 'standalone',
        topicTitle: 'Focus on Pharma',
        durationSecs: 1500,
        timestamp: now.subtract(const Duration(minutes: 5)),
      ));
      await DatabaseService.instance.insertTimeLog(TimeLog(
        id: 'tl_goal_2',
        subjectId: 'pharmacology',
        goalId: 'goal_test_1',
        topicType: 'standalone',
        topicTitle: 'Focus on Pharma',
        durationSecs: 900,
        timestamp: now.subtract(const Duration(minutes: 2)),
      ));

      final totals = await DatabaseService.instance.getGoalFocusSeconds(now);
      expect(totals['goal_test_1'], 2400);

      await DatabaseService.instance.deleteStudyGoal('goal_test_1');
      final deletedDirty = await db.query('task_sync_dirty',
          where: 'kind = ? AND id = ?', whereArgs: ['goal', 'goal_test_1']);
      expect(deletedDirty.first['deleted'], 1);
    });
  });
}
