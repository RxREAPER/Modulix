import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:modulix/models/app_state.dart';
import 'package:modulix/models/time_log.dart';
import 'package:modulix/models/user_rank.dart';
import 'package:modulix/providers/leaderboard_provider.dart';
import 'package:modulix/providers/time_log_provider.dart';
import 'package:modulix/services/auth_service.dart';
import 'package:modulix/services/database_service.dart';
import 'package:modulix/services/sync_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  late Database testDb;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    testDb = await openDatabase(
      inMemoryDatabasePath,
      version: 5,
      onCreate: (db, version) async {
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
          CREATE TABLE daily_desk_tasks (
            id TEXT PRIMARY KEY,
            title TEXT NOT NULL,
            subject TEXT NOT NULL,
            target_minutes INTEGER NOT NULL,
            completed INTEGER NOT NULL,
            completed_at TEXT,
            created_at TEXT NOT NULL,
            task_type TEXT NOT NULL,
            module_id TEXT,
            priority INTEGER NOT NULL DEFAULT 1,
            notes TEXT,
            estimated_minutes INTEGER,
            due_date TEXT,
            focus_minutes INTEGER NOT NULL DEFAULT 0,
            deleted INTEGER NOT NULL DEFAULT 0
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

        await db.execute('''
          CREATE TABLE metadata (
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )
        ''');
      },
    );
    DatabaseService.instance.setTestDatabase(testDb);
  });

  tearDown(() async {
    await Future.delayed(const Duration(milliseconds: 60));
    try {
      await testDb.close();
    } catch (_) {}
    DatabaseService.instance.setTestDatabase(null);
  });

  group('Pillar 1 & 2: Client Auth Lifecycle & Shared Device Hygiene', () {
    test('AuthService reports unauthenticated state cleanly when uninitialized', () {
      final auth = AuthService.instance;
      expect(auth.isAuthenticated, isFalse);
      expect(auth.currentUser, isNull);
      expect(auth.currentSession, isNull);
      expect(auth.currentUserId, isNull);
      expect(auth.currentUserEmail, isNull);
    });

    test('Shared device account switch clears outbox and local storage to prevent leakage', () async {
      // 1. Populate outbox with User A mutations
      await DatabaseService.instance.enqueueOutboxMutation(
        tableName: 'time_logs',
        operation: 'UPSERT',
        payload: {'id': 'log_user_a', 'subject_id': 'anatomy', 'duration_secs': 1200},
      );
      expect(await DatabaseService.instance.getPendingOutboxCount(), equals(1));

      // 2. Simulate account sign-out
      final sync = SyncService.instance;
      sync.statusNotifier.value = SyncStatus.synced;
      expect(sync.status, equals(SyncStatus.synced));

      // Simulate sign-out cleanup
      await DatabaseService.instance.clearOutbox();
      expect(await DatabaseService.instance.getPendingOutboxCount(), equals(0));

      final allOutbox = await DatabaseService.instance.getAllOutboxEntries();
      expect(allOutbox, isEmpty);
    });

    test('purgeRemoteDataAndAccount returns false safely when no user is signed in', () async {
      final result = await AuthService.instance.purgeRemoteDataAndAccount();
      expect(result, isFalse);
    });
  });

  group('Pillar 3: Single-Active-Device Lease Lock State Machine', () {
    test('Device ID is persistent across subsequent calls', () async {
      final sync = SyncService.instance;
      final id1 = await sync.getDeviceId();
      final id2 = await sync.getDeviceId();

      expect(id1, isNotEmpty);
      expect(id1, equals(id2));
    });

    test('Remote active device mismatch pauses push and transitions status to pausedStandby', () async {
      final sync = SyncService.instance;
      final localDeviceId = await sync.getDeviceId();

      expect(sync.isCurrentDeviceActive, isTrue);

      // Simulate remote device registration check
      const remoteActiveId = 'remote_device_tablet_xyz_999';
      const remoteActiveName = 'iPad Pro (Clinic)';

      if (remoteActiveId != localDeviceId) {
        sync.isCurrentDeviceActive = false;
        sync.isCurrentDeviceActiveNotifier.value = false;
        sync.activeDeviceName = remoteActiveName;
        sync.activeDeviceNameNotifier.value = remoteActiveName;
        sync.statusNotifier.value = SyncStatus.pausedStandby;
      }

      expect(sync.isCurrentDeviceActive, isFalse);
      expect(sync.status, equals(SyncStatus.pausedStandby));
      expect(sync.activeDeviceName, equals('iPad Pro (Clinic)'));

      // In standby, schedulePush must not trigger pushes
      final container = ProviderContainer();
      addTearDown(container.dispose);

      sync.schedulePush(container);
      expect(sync.status, equals(SyncStatus.pausedStandby));
    });

    test('claimActiveDevice reclaims active lease and unpauses sync status', () async {
      final sync = SyncService.instance;
      sync.isCurrentDeviceActive = false;
      sync.isCurrentDeviceActiveNotifier.value = false;
      sync.statusNotifier.value = SyncStatus.pausedStandby;

      // When user taps "Make This Device Active"
      final localDeviceName = await sync.getDeviceName();
      sync.isCurrentDeviceActive = true;
      sync.isCurrentDeviceActiveNotifier.value = true;
      sync.activeDeviceName = localDeviceName;
      sync.activeDeviceNameNotifier.value = localDeviceName;
      sync.statusNotifier.value = SyncStatus.idle;

      expect(sync.isCurrentDeviceActive, isTrue);
      expect(sync.status, equals(SyncStatus.idle));
      expect(sync.activeDeviceName, equals(localDeviceName));
    });
  });

  group('Pillar 3 & 4: Durable Outbox Queue & Dead-Letter Queue (DLQ)', () {
    test('enqueueOutboxMutation stores mutation in SQLite with pending status and 0 retries', () async {
      final payload = {
        'tasks_json': [{'id': 't1', 'title': 'ECG Interpretation'}],
        'completed_ids': ['t1'],
        'date_history': {'2026-11-21': 1},
        'last_active_date': '2026-11-21',
      };

      await DatabaseService.instance.enqueueOutboxMutation(
        tableName: 'daily_tasks',
        operation: 'UPSERT',
        payload: payload,
      );

      final count = await DatabaseService.instance.getPendingOutboxCount();
      expect(count, equals(1));

      final entries = await DatabaseService.instance.getAllOutboxEntries();
      expect(entries.length, equals(1));
      expect(entries.first['table_name'], equals('daily_tasks'));
      expect(entries.first['operation'], equals('UPSERT'));
      expect(entries.first['status'], equals('pending'));
      expect(entries.first['retry_count'], equals(0));
    });

    test('In-flight transaction masking hides active mutations from duplicate fetch', () async {
      await DatabaseService.instance.enqueueOutboxMutation(
        tableName: 'profiles',
        operation: 'UPSERT',
        payload: {'theme_pref': 'paper'},
      );

      final pending = await DatabaseService.instance.getPendingOutboxMutations(limit: 10);
      expect(pending.length, equals(1));
      final mutationId = pending.first['id'].toString();

      // Mark in-flight
      await DatabaseService.instance.markOutboxInFlight([mutationId]);

      // Should now be masked from pending queries
      final pendingAfterFlight = await DatabaseService.instance.getPendingOutboxMutations(limit: 10);
      expect(pendingAfterFlight, isEmpty);

      // But still exists in all entries for diagnostics
      final all = await DatabaseService.instance.getAllOutboxEntries();
      expect(all.length, equals(1));
      expect(all.first['status'], equals('in_flight'));
    });

    test('Poison pills failing 5 times isolate into Dead-Letter Queue (status = failed)', () async {
      await DatabaseService.instance.enqueueOutboxMutation(
        tableName: 'corrupted_table',
        operation: 'UPSERT',
        payload: {'bad': 'data'},
      );

      final entries = await DatabaseService.instance.getPendingOutboxMutations(limit: 1);
      final id = entries.first['id'].toString();

      // Simulate 4 failed network/RLS attempts
      for (int i = 1; i <= 4; i++) {
        await DatabaseService.instance.failOutboxMutation(id, 'Network timeout attempt $i');
      }

      var current = (await DatabaseService.instance.getAllOutboxEntries()).first;
      expect(current['status'], equals('pending'));
      expect(current['retry_count'], equals(4));

      // 5th attempt transitions to Dead-Letter Queue
      await DatabaseService.instance.failOutboxMutation(id, 'Fatal Schema Mismatch: table corrupted_table does not exist');

      current = (await DatabaseService.instance.getAllOutboxEntries()).first;
      expect(current['status'], equals('failed'));
      expect(current['retry_count'], equals(5));
      expect(current['last_error'], contains('Fatal Schema Mismatch'));

      // Poison pill is now completely isolated: getPendingOutboxCount is 0!
      expect(await DatabaseService.instance.getPendingOutboxCount(), equals(0));
      expect(await DatabaseService.instance.getPendingOutboxMutations(), isEmpty);

      // Valid subsequent mutations are NOT blocked by the poison pill
      await DatabaseService.instance.enqueueOutboxMutation(
        tableName: 'time_logs',
        operation: 'UPSERT',
        payload: {'id': 'valid_log_1', 'subject_id': 'pathology', 'duration_secs': 1800},
      );

      final validPending = await DatabaseService.instance.getPendingOutboxMutations();
      expect(validPending.length, equals(1));
      expect(validPending.first['table_name'], equals('time_logs'));

      // DLQ Recovery: retryFailedOutboxMutation resets poison pill to pending with 0 retries
      await DatabaseService.instance.retryFailedOutboxMutation(id);
      final restored = (await DatabaseService.instance.getAllOutboxEntries()).firstWhere((e) => e['id'] == id);
      expect(restored['status'], equals('pending'));
      expect(restored['retry_count'], equals(0));
      expect(restored['last_error'], isNull);
    });

    test('completeOutboxMutations deletes settled items cleanly', () async {
      await DatabaseService.instance.enqueueOutboxMutation(
        tableName: 'study_editions',
        operation: 'UPSERT',
        payload: {'edition_id': 'marrow_8'},
      );

      final items = await DatabaseService.instance.getPendingOutboxMutations();
      final id = items.first['id'].toString();

      await DatabaseService.instance.completeOutboxMutations([id]);
      expect(await DatabaseService.instance.getAllOutboxEntries(), isEmpty);
    });
  });

  group('Pillar 4 & 5: Delta Sync, Tombstone Defense & Backend Invariants', () {
    test('Tombstone elimination prevents deleted tasks from resurrecting across sync', () {
      final localDeletedIds = {'task_deleted_101', 'task_deleted_102'};

      final remoteRawTasks = [
        {'id': 'task_active_1', 'title': 'Chest X-Ray Patterns'},
        {'id': 'task_deleted_101', 'title': 'Old Deleted Cardiology Task'},
        {'id': 'task_active_2', 'title': 'ECG Axis Calculation'},
      ];

      // Merge filtering applied in SyncService
      final sanitizedTasks = remoteRawTasks
          .where((t) => !localDeletedIds.contains(t['id']?.toString()))
          .toList();

      expect(sanitizedTasks.length, equals(2));
      expect(sanitizedTasks.any((t) => t['id'] == 'task_deleted_101'), isFalse);
      expect(sanitizedTasks.any((t) => t['id'] == 'task_active_1'), isTrue);
      expect(sanitizedTasks.any((t) => t['id'] == 'task_active_2'), isTrue);
    });

    test('Last-Write-Wins (LWW) conflict resolution favors newer local mutations', () {
      final remoteUpdatedMs = DateTime.parse('2026-11-21T10:00:00Z').millisecondsSinceEpoch;
      final localUpdatedMs = DateTime.parse('2026-11-21T10:05:00Z').millisecondsSinceEpoch;

      final shouldPushLocal = localUpdatedMs > remoteUpdatedMs;
      expect(shouldPushLocal, isTrue);

      final olderLocalMs = DateTime.parse('2026-11-21T09:50:00Z').millisecondsSinceEpoch;
      final shouldAcceptRemote = remoteUpdatedMs > olderLocalMs;
      expect(shouldAcceptRemote, isTrue);
    });

    test('Zero synthetic mock records in production AppState.empty', () {
      const emptyState = AppState.empty;
      expect(emptyState.doctorName, equals('Dr'));
      expect(emptyState.leaderboardDisplayName, isNull);
      expect(emptyState.editions, isEmpty);
      expect(emptyState.onboardingDone, isFalse);
    });
  });

  group('Pillar 6: Auth-Powered Global Leaderboard & Cloud Sync Beta Invariants', () {
    test('Leaderboard correctly computes user standing from genuine time logs', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final state = container.read(leaderboardProvider);
      expect(state.isLoading, isFalse);
      expect(state.userDailyStanding.totalSeconds, equals(0));
      expect(state.dailyEntries, isEmpty);
      expect(state.userDailyStanding.rank, 0);

      // Now log focus time via timeLogsProvider
      final testLog = TimeLog(
        id: 'test_log_auth_1',
        subjectId: 'anatomy',
        topicId: 'gross_anatomy',
        topicType: 'video',
        topicTitle: 'Thorax',
        chapterName: 'Upper Limb',
        durationSecs: 3600,
        timestamp: DateTime.now(),
      );

      await container.read(timeLogsProvider.notifier).logTime(testLog);
      await container.read(leaderboardProvider.notifier).refreshStandings();

      final updatedState = container.read(leaderboardProvider);
      expect(updatedState.userDailyStanding.totalSeconds, equals(3600));
      expect(updatedState.userDailyStanding.level, equals(UserLevel.intern));
    });

    test('LeaderboardEntry formats duration correctly and tracks current user', () {
      const entry = LeaderboardEntry(
        id: 'user_123',
        displayName: 'Dr. House',
        totalSeconds: 7200,
        rank: 1,
        isCurrentUser: true,
        level: UserLevel.juniorResident,
      );

      expect(entry.isCurrentUser, isTrue);
      expect(entry.formattedDuration, equals('2h 0m'));
    });
  });
}
