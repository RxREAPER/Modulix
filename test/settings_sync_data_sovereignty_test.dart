import 'dart:convert';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:modulix/config/app_metadata.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/models/time_log.dart';
import 'package:modulix/services/backup_service.dart';
import 'package:modulix/services/database_service.dart';
import 'package:modulix/services/storage_service.dart';
import 'package:modulix/services/sync_service.dart';
import 'package:modulix/screens/settings/about_screen.dart';

class TestWidgetRef implements WidgetRef {
  final ProviderContainer container;
  TestWidgetRef(this.container);

  @override
  T read<T>(ProviderListenable<T> provider) => container.read(provider);

  @override
  void invalidate(ProviderOrFamily provider) => container.invalidate(provider);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Database testDb;

  setUpAll(() {
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    testDb = await openDatabase(
      inMemoryDatabasePath,
      version: 5,
      onCreate: (db, version) async {
        await db.execute(
            'CREATE TABLE task_sync_dirty(kind TEXT NOT NULL, id TEXT NOT NULL, deleted INTEGER NOT NULL DEFAULT 0, revision INTEGER NOT NULL DEFAULT 1, allow_restore INTEGER NOT NULL DEFAULT 0, PRIMARY KEY(kind,id))');
        await db.execute('''
          CREATE TABLE time_logs (
            id TEXT PRIMARY KEY,
            subject_id TEXT NOT NULL,
            topic_id TEXT,
            project_id TEXT,
            topic_type TEXT NOT NULL,
            topic_title TEXT NOT NULL,
            chapter_name TEXT NOT NULL,
            duration_secs INTEGER NOT NULL,
            timestamp INTEGER NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE task_projects (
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
          CREATE TABLE task_items (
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
            updated_at TEXT NOT NULL
          )
        ''');

        await db.execute('''
          CREATE TABLE sync_outbox (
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
      },
    );
    DatabaseService.instance.setTestDatabase(testDb);
  });

  tearDown(() async {
    await testDb.close();
    DatabaseService.instance.setTestDatabase(null);
  });

  group('Cluster 6: Outbox Queue Lifecycle & Dead-Letter Queue (DLQ) Hardening',
      () {
    test('Enqueue mutation creates a pending outbox record with retry_count 0',
        () async {
      final db = DatabaseService.instance;

      await db.enqueueOutboxMutation(
        tableName: 'task_items',
        operation: 'insert',
        payload: {'id': 'item_001', 'title': 'Complete Surgery QBank'},
      );

      final count = await db.getPendingOutboxCount();
      expect(count, equals(1));

      final pending = await db.getPendingOutboxMutations();
      expect(pending.length, equals(1));
      expect(pending.first['table_name'], equals('task_items'));
      expect(pending.first['operation'], equals('insert'));
      expect(pending.first['status'], equals('pending'));
      expect(pending.first['retry_count'], equals(0));

      final hasPending = await db.hasPendingOutboxForTable('task_items');
      expect(hasPending, isTrue);

      final hasPendingOther = await db.hasPendingOutboxForTable('profiles');
      expect(hasPendingOther, isFalse);
    });

    test(
        'In-flight state transition masks records from pending queries but preserves table lock',
        () async {
      final db = DatabaseService.instance;

      await db.enqueueOutboxMutation(
        tableName: 'study_editions',
        operation: 'upsert',
        payload: {
          'edition_id': 'marrow_8',
          'completed_videos': ['vid_1']
        },
      );

      final pending = await db.getPendingOutboxMutations();
      final id = pending.first['id'] as String;

      await db.markOutboxInFlight([id]);

      // Querying pending now returns 0
      final activePending = await db.getPendingOutboxMutations();
      expect(activePending, isEmpty);

      // But table still reports pending/in-flight mutations
      final hasPending = await db.hasPendingOutboxForTable('study_editions');
      expect(hasPending, isTrue);
    });

    test(
        'Transient failures increment retry_count and transition back to pending until threshold',
        () async {
      final db = DatabaseService.instance;

      await db.enqueueOutboxMutation(
        tableName: 'daily_tasks',
        operation: 'upsert',
        payload: {'id': 'task_1', 'completed': true},
      );

      final pending = await db.getPendingOutboxMutations();
      final id = pending.first['id'] as String;

      // Fail 3 times
      for (int i = 1; i <= 3; i++) {
        await db.failOutboxMutation(id, 'Network socket timeout attempt $i');
        final currentPending = await db.getPendingOutboxMutations();
        expect(currentPending.length, equals(1));
        expect(currentPending.first['retry_count'], equals(i));
        expect(currentPending.first['status'], equals('pending'));
        expect(currentPending.first['last_error'], contains('attempt $i'));
      }
    });

    test(
        'Poison pills exceeding 5 retries automatically transition to DLQ (status = failed)',
        () async {
      final db = DatabaseService.instance;

      await db.enqueueOutboxMutation(
        tableName: 'task_projects',
        operation: 'delete',
        payload: {'id': 'proj_corrupt'},
      );

      final pending = await db.getPendingOutboxMutations();
      final id = pending.first['id'] as String;

      // Fail 5 times to trigger Dead Letter Queue
      for (int i = 0; i < 5; i++) {
        await db.failOutboxMutation(id, 'Fatal schema rejection error $i');
      }

      // Record should now be excluded from normal pending dispatch loops
      final pendingAfterDlq = await db.getPendingOutboxMutations();
      expect(pendingAfterDlq, isEmpty);

      final count = await db.getPendingOutboxCount();
      expect(count, equals(0));

      // Inspect direct table row to verify status is 'failed' and retry_count is 5
      final rawRows =
          await testDb.query('sync_outbox', where: 'id = ?', whereArgs: [id]);
      expect(rawRows.first['status'], equals('failed'));
      expect(rawRows.first['retry_count'], equals(5));
      expect(rawRows.first['last_error'],
          contains('Fatal schema rejection error 4'));

      // Purge DLQ removes the failed mutation
      await db.purgeCompletedOutbox();
      final rowsAfterPurge =
          await testDb.query('sync_outbox', where: 'id = ?', whereArgs: [id]);
      expect(rowsAfterPurge, isEmpty);
    });

    test('completeOutboxMutations removes processed items cleanly', () async {
      final db = DatabaseService.instance;

      await db.enqueueOutboxMutation(
        tableName: 'time_logs',
        operation: 'insert',
        payload: {'id': 'log_clean_1'},
      );

      final pending = await db.getPendingOutboxMutations();
      final id = pending.first['id'] as String;

      await db.completeOutboxMutations([id]);

      final remaining = await db.getPendingOutboxMutations();
      expect(remaining, isEmpty);
    });
  });

  group('Cluster 6: Single-Active-Device Lock & Standby Protection', () {
    test(
        'Default device lock states and ValueNotifiers initialize in active state',
        () {
      final sync = SyncService.instance;
      expect(sync.isCurrentDeviceActive, isTrue);
      expect(sync.isCurrentDeviceActiveNotifier.value, isTrue);
    });

    test(
        'Setting device to standby pauses push schedules and sets SyncStatus.pausedStandby',
        () {
      final sync = SyncService.instance;
      final container = ProviderContainer();
      final ref = TestWidgetRef(container);

      sync.isCurrentDeviceActive = false;
      sync.isCurrentDeviceActiveNotifier.value = false;
      sync.activeDeviceName = 'iPad Pro 12.9"';
      sync.activeDeviceNameNotifier.value = 'iPad Pro 12.9"';

      expect(sync.isCurrentDeviceActive, isFalse);
      expect(sync.activeDeviceNameNotifier.value, equals('iPad Pro 12.9"'));

      // schedulePush should immediately abort and set status to pausedStandby
      sync.schedulePush(ref);
      expect(sync.statusNotifier.value, equals(SyncStatus.pausedStandby));

      // Re-enable device active state
      sync.isCurrentDeviceActive = true;
      sync.isCurrentDeviceActiveNotifier.value = true;
      sync.activeDeviceName = null;
      sync.activeDeviceNameNotifier.value = null;
    });
  });

  group('Cluster 6: Cross-Account Storage Purge & Data Sovereignty', () {
    test(
        'resetAllDatabases atomically purges all time logs, tasks, projects, and outbox',
        () async {
      final db = DatabaseService.instance;

      // Seed dummy records
      await testDb.insert('time_logs', {
        'id': 'log_purge_1',
        'subject_id': 'anatomy',
        'topic_type': 'video',
        'topic_title': 'Heart Anatomy',
        'chapter_name': 'Thorax',
        'duration_secs': 600,
        'timestamp': 1700000000,
      });

      await testDb.insert('task_projects', {
        'id': 'proj_purge_1',
        'name': 'Cardiology Block',
        'color_hex': '#10B981',
        'created_at': DateTime.now().toIso8601String(),
      });

      await testDb.insert('task_items', {
        'id': 'task_purge_1',
        'title': 'Read Harrison chapter 10',
        'project_id': 'proj_purge_1',
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      });

      await db.enqueueOutboxMutation(
        tableName: 'profiles',
        operation: 'update',
        payload: {'doctor_name': 'Dr. Stranger'},
      );

      // Verify records exist
      expect((await testDb.query('time_logs')).length, equals(1));
      expect((await testDb.query('task_projects')).length, equals(1));
      expect((await testDb.query('task_items')).length, equals(1));
      expect((await testDb.query('sync_outbox')).length, equals(1));

      // Execute full purge
      await db.resetAllDatabases();

      // Verify all tables are completely empty
      expect(await testDb.query('time_logs'), isEmpty);
      expect(await testDb.query('task_projects'), isEmpty);
      expect(await testDb.query('task_items'), isEmpty);
      expect(await testDb.query('sync_outbox'), isEmpty);
    });

    test(
        'StorageService clear removes active app state from persistent preferences',
        () async {
      final storage = await StorageService.init();
      const testState =
          AppState(doctorName: 'Dr. John Doe', onboardingDone: true);

      await storage.save(testState);
      expect(storage.load().doctorName, equals('Dr. John Doe'));

      await storage.clear();
      expect(storage.load().doctorName, equals('Dr'));
      expect(storage.load().onboardingDone, isFalse);
    });
  });

  group('Cluster 6: Authoritative JSON Backup & Schema Validation', () {
    test(
        'createBackupPayload includes all required keys, identifiers, and tasks hub data',
        () async {
      final container = ProviderContainer();
      final ref = TestWidgetRef(container);

      // Seed a task item and project in SQLite
      await testDb.insert('task_projects', {
        'id': 'p_cardio',
        'name': 'Cardiology Review',
        'color_hex': '#EF4444',
        'created_at': DateTime.now().toIso8601String(),
      });

      await testDb.insert('task_items', {
        'id': 't_ecg',
        'title': 'Interpret 50 ECGs',
        'project_id': 'p_cardio',
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      });

      final jsonPayload =
          await BackupService.createBackupPayload(ref, formatted: false);
      expect(jsonPayload, isNotEmpty);

      final decoded = jsonDecode(jsonPayload) as Map<String, dynamic>;
      expect(decoded['app_identifier'], equals('Modulix'));
      expect(decoded['schema_version'],
          equals(BackupService.currentSchemaVersion));
      expect(decoded['exported_at'], isNotNull);
      expect(decoded['app_state'], isNotNull);
      expect(decoded['time_logs'], isList);
      expect(decoded['daily_tasks'], isMap);

      // Verify tasks_hub projects & items are captured
      expect(decoded['tasks_hub'], isNotNull);
      final hub = decoded['tasks_hub'] as Map<String, dynamic>;
      final projects = hub['projects'] as List;
      final items = hub['items'] as List;
      expect(projects.length, equals(1));
      expect(projects.first['name'], equals('Cardiology Review'));
      expect(items.length, equals(1));
      expect(items.first['title'], equals('Interpret 50 ECGs'));
    });

    test(
        'restoreFromPayload rejects payloads with future/unsupported schema versions',
        () async {
      final container = ProviderContainer();
      final ref = TestWidgetRef(container);

      final futurePayload = jsonEncode({
        'schema_version': 999,
        'app_identifier': 'Modulix',
        'exported_at': DateTime.now().toIso8601String(),
        'app_state': AppState.empty.toJson(),
      });

      final success =
          await BackupService.restoreFromPayload(ref, futurePayload);
      expect(success, isFalse);
    });

    test('restore rejects duplicate focus IDs before replacing local data',
        () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final ref = TestWidgetRef(container);
      final original = TimeLog(
          id: 'original-focus',
          subjectId: 'general',
          topicType: 'general',
          topicTitle: 'Original',
          durationSecs: 50,
          timestamp: DateTime(2026, 10, 1));
      await DatabaseService.instance.insertLocalTimeLog(original);
      final duplicated = TimeLog(
          id: 'duplicate-focus',
          subjectId: 'general',
          topicType: 'general',
          topicTitle: 'Duplicate',
          durationSecs: 25,
          timestamp: DateTime(2026, 10, 2));
      final payload = jsonEncode({
        'schema_version': 1,
        'app_identifier': 'Modulix',
        'app_state': AppState.empty.toJson(),
        'time_logs': [duplicated.toJson(), duplicated.toJson()],
      });
      expect(await BackupService.restoreFromPayload(ref, payload), isFalse);
      expect((await testDb.query('time_logs')).map((row) => row['id']),
          ['original-focus']);
      final pending = await testDb.query('sync_outbox',
          where: 'table_name = ? AND operation = ?',
          whereArgs: ['time_logs', 'UPSERT']);
      expect(pending.map((row) => row['client_mutation_id']),
          ['focus_log_original-focus']);
    });

    test(
        'restoreFromPayload atomically restores projects and items into SQLite',
        () async {
      final container = ProviderContainer();
      final ref = TestWidgetRef(container);

      await DatabaseService.instance.insertLocalTimeLog(TimeLog(
        id: 'old-focus-before-restore',
        subjectId: 'general',
        topicType: 'general',
        topicTitle: 'Old focus',
        durationSecs: 25,
        timestamp: DateTime.now(),
      ));
      final restoredFocus = TimeLog(
        id: 'restored-focus',
        subjectId: 'general',
        topicType: 'general',
        topicTitle: 'Restored focus',
        durationSecs: 45,
        timestamp: DateTime(2026, 10, 1),
      );
      final validPayload = jsonEncode({
        'schema_version': 1,
        'app_identifier': 'Modulix',
        'exported_at': DateTime.now().toIso8601String(),
        'app_state': const AppState(
                doctorName: 'Dr. Restored', activeEdition: 'marrow_8')
            .toJson(),
        'time_logs': [restoredFocus.toJson()],
        'daily_tasks': {'tasks': [], 'completed_ids': [], 'date_history': {}},
        'tasks_hub': {
          'projects': [
            {
              'id': 'restored_proj_1',
              'name': 'Pharmacology Revision',
              'color_hex': '#3B82F6',
              'icon_name': 'book',
              'sort_order': 0,
              'mode': 'module',
              'is_archived': 0,
              'created_at': DateTime.now().toIso8601String(),
            }
          ],
          'items': [
            {
              'id': 'restored_item_1',
              'title': 'Antimicrobials Chapter 1-5',
              'project_id': 'restored_proj_1',
              'priority': 2,
              'is_completed': 0,
              'sub_tasks': '[]',
              'tags': '[]',
              'created_at': DateTime.now().toIso8601String(),
              'updated_at': DateTime.now().toIso8601String(),
            }
          ]
        }
      });

      final success = await BackupService.restoreFromPayload(ref, validPayload);
      expect(success, isTrue);

      final pendingFocus = await testDb.query('sync_outbox',
          where: 'table_name = ? AND operation = ?',
          whereArgs: ['time_logs', 'UPSERT']);
      expect(pendingFocus.map((row) => row['client_mutation_id']),
          ['focus_log_restored-focus']);
      final restoredLogs = await testDb.query('time_logs');
      expect(restoredLogs.map((row) => row['id']), ['restored-focus']);

      final restoredProjects = await testDb.query('task_projects');
      expect(restoredProjects.length, equals(1));
      expect(restoredProjects.first['name'], equals('Pharmacology Revision'));

      final restoredItems = await testDb.query('task_items');
      expect(restoredItems.length, equals(1));
      expect(
          restoredItems.first['title'], equals('Antimicrobials Chapter 1-5'));
    });
  });

  group('Cluster 6: Ecosystem Invariants & Strict No In-App Downloads Policy',
      () {
    test(
        'AppMetadata websiteUrl points to official Cloudflare Pages landing page',
        () {
      expect(AppMetadata.websiteUrl, equals('https://modulix.pages.dev'));
      expect(AppMetadata.appName, equals('Modulix'));
      expect(AppMetadata.supportEmail, equals('modulix.support@gmail.com'));
      expect(AppMetadata.privacyEmail, equals('modulix.support@gmail.com'));
    });

    test(
        'AboutScreen consumes AppMetadata.websiteUrl and AppMetadata.fullVersionString',
        () {
      expect(AboutScreen.websiteUrl, equals(AppMetadata.websiteUrl));
      expect(AboutScreen.appVersion, equals(AppMetadata.fullVersionString));
    });
  });
}
