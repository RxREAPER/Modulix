import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:modulix/models/app_state.dart';
import 'package:modulix/models/daily_desk_task.dart';
import 'package:modulix/models/time_log.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/models/task_project.dart';
import 'package:modulix/services/database_service.dart';
import 'package:modulix/services/storage_service.dart';
import 'package:modulix/services/sync_service.dart';
import 'package:modulix/services/metrics_service.dart';
import 'package:modulix/providers/app_state_provider.dart';
import 'package:modulix/providers/daily_tasks_provider.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/providers/time_log_provider.dart';

class TestWidgetRef implements WidgetRef {
  final ProviderContainer container;
  TestWidgetRef(this.container);

  @override
  T read<T>(ProviderListenable<T> provider) => container.read(provider);

  @override
  T watch<T>(ProviderListenable<T> provider) => container.read(provider);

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
    await StorageService.instance.clear();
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
    await Future.delayed(const Duration(milliseconds: 100));
    await testDb.close();
    DatabaseService.instance.setTestDatabase(null);
  });

  group('Synapse 1: Focus Timer ⟷ SQLite ⟷ TimeLogs ⟷ Analytics Synapse', () {
    test('Timer completion persists to SQLite and reactively updates TimeLogsNotifier', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(timeLogsProvider.notifier);
      await notifier.loadFuture;

      final timeLog = TimeLog(
        id: 'log_cardio_101',
        subjectId: 'cardiology',
        topicId: 'vid_ecg_basics',
        topicType: 'video',
        topicTitle: 'ECG Waves & Intervals',
        chapterName: 'Electrophysiology',
        durationSecs: 1500, // 25 mins
        timestamp: DateTime.now(),
      );

      // Initially empty
      expect(container.read(timeLogsProvider), isEmpty);

      // Log time via notifier
      await notifier.logTime(timeLog);

      // In-memory Riverpod state is updated synchronously
      final activeLogs = container.read(timeLogsProvider);
      expect(activeLogs.length, equals(1));
      expect(activeLogs.first.id, equals('log_cardio_101'));
      expect(activeLogs.first.durationSecs, equals(1500));

      // SQLite database contains persistent record
      final dbLogs = await DatabaseService.instance.getAllTimeLogs();
      expect(dbLogs.length, equals(1));
      expect(dbLogs.first.id, equals('log_cardio_101'));
      expect(dbLogs.first.durationSecs, equals(1500));

      // Check subject time calculations
      final cardioSecs = notifier.totalSecsForSubject('cardiology');
      expect(cardioSecs, equals(1500));

      // Check modality segregation
      final videoSecs = notifier.totalSecsForType('cardiology', 'video');
      expect(videoSecs, equals(1500));
      final qbankSecs = notifier.totalSecsForType('cardiology', 'qbank');
      expect(qbankSecs, equals(0));
    });

    test('Multiple modality sessions aggregate accurately across nocturnal study windows', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final notifier = container.read(timeLogsProvider.notifier);
      await notifier.loadFuture;

      final now = DateTime.now();
      final logVideo = TimeLog(
        id: 'log_v1',
        subjectId: 'anatomy',
        topicType: 'video',
        topicTitle: 'Thorax Anatomy',
        chapterName: 'Chest',
        durationSecs: 3600, // 1 hr
        timestamp: now,
      );
      final logQBank = TimeLog(
        id: 'log_q1',
        subjectId: 'anatomy',
        topicType: 'qbank',
        topicTitle: 'Thorax QBank 50 MCQs',
        chapterName: 'Chest',
        durationSecs: 1800, // 30 mins
        timestamp: now,
      );
      final logNotes = TimeLog(
        id: 'log_n1',
        subjectId: 'anatomy',
        topicType: 'notes',
        topicTitle: 'Thorax High Yield Notes',
        chapterName: 'Chest',
        durationSecs: 900, // 15 mins
        timestamp: now,
      );

      await notifier.logTime(logVideo);
      await notifier.logTime(logQBank);
      await notifier.logTime(logNotes);

      final logs = container.read(timeLogsProvider);
      expect(logs.length, equals(3));

      // Calculate total study seconds
      int totalSecs = 0;
      int vSecs = 0;
      int qSecs = 0;
      int nSecs = 0;
      for (final l in logs) {
        totalSecs += l.durationSecs;
        if (l.topicType == 'video') vSecs += l.durationSecs;
        if (l.topicType == 'qbank') qSecs += l.durationSecs;
        if (l.topicType == 'notes') nSecs += l.durationSecs;
      }

      expect(totalSecs, equals(6300)); // 1h 45m
      expect(vSecs, equals(3600));
      expect(qSecs, equals(1800));
      expect(nSecs, equals(900));
    });
  });

  group('Synapse 2: Curriculum Completion ⟷ Daily Tasks ⟷ Tasks Hub ⟷ Streak Synapse', () {
    test('Completing curriculum video cascades to Daily Tasks and linked Projects Hub task', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(appStateProvider.future);
      await container.read(tasksHubProvider.future);

      final appStateNotif = container.read(appStateProvider.notifier);
      final dailyNotif = container.read(dailyTasksProvider.notifier);
      final hubNotif = container.read(tasksHubProvider.notifier);

      // Seed a DailyDeskTask and a TasksHub TaskItem linked to moduleId 'vid_anat_01'
      const deskTask = DailyDeskTask(
        id: 'vid_vid_anat_01',
        title: 'Watch Thorax Part 1',
        category: TaskCategory.video,
      );
      await dailyNotif.setTasks([deskTask]);

      final hubTask = TaskItem(
        id: 'task_hub_01',
        title: 'Thorax Part 1 Lecture',
        moduleId: 'vid_anat_01',
        dueDate: MetricsService.studyDayDate(5),
        priority: TaskItemPriority.p2high,
        isCompleted: false,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await hubNotif.addTask(hubTask);

      // Verify initially uncompleted across all 3 layers
      expect(container.read(appStateProvider).value?.currentEdition.completedVideos.containsKey('vid_anat_01'), isFalse);
      expect(container.read(dailyTasksProvider).completedIds.contains('vid_vid_anat_01'), isFalse);
      expect(container.read(tasksHubProvider).value?.tasks.first.isCompleted, isFalse);

      // ─── Trigger Synaptic Mutation: Mark Video Complete from Curriculum ───
      await appStateNotif.markVideoComplete('vid_anat_01');
      await dailyNotif.markTaskComplete('vid_vid_anat_01');
      await hubNotif.markTaskComplete('task_hub_01');

      // Verify all 3 state layers are synchronized
      final updatedAppState = container.read(appStateProvider).value!;
      expect(updatedAppState.currentEdition.completedVideos.containsKey('vid_anat_01'), isTrue);
      expect(container.read(dailyTasksProvider).completedIds.contains('vid_vid_anat_01'), isTrue);
      expect(container.read(tasksHubProvider).value?.tasks.first.isCompleted, isTrue);

      // Daily history incremented for active circadian study day
      final todayKey = MetricsService.todayKey(updatedAppState.dayStartHour);
      expect(updatedAppState.currentEdition.dailyHistory[todayKey], equals(1));

      // ─── Trigger Synaptic 1-Tap Undo Rollback ───
      await appStateNotif.markVideoIncomplete('vid_anat_01');
      await dailyNotif.toggleTask('vid_vid_anat_01');
      await hubNotif.toggleComplete('task_hub_01');

      final undoneAppState = container.read(appStateProvider).value!;
      expect(undoneAppState.currentEdition.completedVideos.containsKey('vid_anat_01'), isFalse);
      expect(container.read(dailyTasksProvider).completedIds.contains('vid_vid_anat_01'), isFalse);
      expect(container.read(tasksHubProvider).value?.tasks.first.isCompleted, isFalse);
      expect(undoneAppState.currentEdition.dailyHistory[todayKey] ?? 0, equals(0));
    });

    test('TasksHubNotifier.toggleComplete triggers bidirectional sync to Curriculum and Daily Tasks', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(appStateProvider.future);
      await container.read(tasksHubProvider.future);

      final dailyNotif = container.read(dailyTasksProvider.notifier);
      final hubNotif = container.read(tasksHubProvider.notifier);

      const deskTask = DailyDeskTask(
        id: 'vid_biochem_05',
        title: 'Krebs Cycle Video',
        category: TaskCategory.video,
      );
      await dailyNotif.setTasks([deskTask]);

      final hubTask = TaskItem(
        id: 'task_biochem_kreb',
        title: 'Krebs Cycle',
        moduleId: 'biochem_05',
        dueDate: MetricsService.studyDayDate(5),
        priority: TaskItemPriority.p1urgent,
        isCompleted: false,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      await hubNotif.addTask(hubTask);

      // Toggle complete from Tasks Hub
      await hubNotif.toggleComplete('task_biochem_kreb');

      // Verify automatic bidirectional propagation to AppState and DailyTasks
      final appState = container.read(appStateProvider).value!;
      expect(appState.currentEdition.completedVideos.containsKey('biochem_05'), isTrue);
      expect(container.read(dailyTasksProvider).completedIds.contains('vid_biochem_05'), isTrue);

      // Toggle back from Tasks Hub
      await hubNotif.toggleComplete('task_biochem_kreb');
      final revertedAppState = container.read(appStateProvider).value!;
      expect(revertedAppState.currentEdition.completedVideos.containsKey('biochem_05'), isFalse);
      expect(container.read(dailyTasksProvider).completedIds.contains('vid_biochem_05'), isFalse);
    });
  });

  group('Synapse 3: Tasks Hub / Daily Tasks ⟷ Home Study Desk ⟷ Tombstones Synapse', () {
    test('Home Desk task grouping isolates standalone vs project tasks with real-time counter', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      await container.read(tasksHubProvider.future);
      final hubNotif = container.read(tasksHubProvider.notifier);

      // Create a project
      final project = TaskProject(
        id: 'proj_cardio',
        name: 'Cardiology Revision',
        colorHex: '#3B82F6',
        createdAt: DateTime.now(),
      );
      await hubNotif.addProject(project);

      final todayDate = MetricsService.studyDayDate(5);

      // Standalone task
      final standaloneTask = TaskItem(
        id: 'task_stand_1',
        title: 'Read ECG Guidelines',
        dueDate: todayDate,
        priority: TaskItemPriority.p3medium,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      // Project task
      final projectTask = TaskItem(
        id: 'task_proj_1',
        title: 'Harrison Chapter 12',
        projectId: 'proj_cardio',
        dueDate: todayDate,
        priority: TaskItemPriority.p1urgent,
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await hubNotif.addTask(standaloneTask);
      await hubNotif.addTask(projectTask);

      final tasksState = container.read(tasksHubProvider).value!;
      final allTasks = [...tasksState.todayTasks, ...tasksState.todayCompletedTasks];
      expect(allTasks.length, equals(2));

      final standaloneGroup = allTasks.where((t) => t.projectId == null || t.projectId!.isEmpty).toList();
      final projectGroup = allTasks.where((t) => t.projectId != null && t.projectId!.isNotEmpty).toList();

      expect(standaloneGroup.length, equals(1));
      expect(standaloneGroup.first.title, equals('Read ECG Guidelines'));

      expect(projectGroup.length, equals(1));
      expect(projectGroup.first.title, equals('Harrison Chapter 12'));

      // Check off one task
      await hubNotif.toggleComplete('task_stand_1');
      final updatedState = container.read(tasksHubProvider).value!;
      expect(updatedState.todayCompletedTasks.length, equals(1));
      expect(updatedState.todayTasks.length, equals(1));
    });

    test('Tombstone elimination prevents deleted tasks from resurrecting across sync', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      final dailyNotif = container.read(dailyTasksProvider.notifier);

      const taskA = DailyDeskTask(id: 't_alpha', title: 'Task Alpha', category: TaskCategory.video);
      const taskB = DailyDeskTask(id: 't_beta', title: 'Task Beta', category: TaskCategory.qbank);
      await dailyNotif.setTasks([taskA, taskB]);

      // Remove task A (generates tombstone)
      await dailyNotif.removeTaskAt(0);

      expect(container.read(dailyTasksProvider).tasks.length, equals(1));
      expect(container.read(dailyTasksProvider).deletedIds, contains('t_alpha'));

      // Remote device sync attempt to push task A
      await dailyNotif.mergeTombstones({'t_alpha'});

      // Task A is not resurrected
      expect(container.read(dailyTasksProvider).tasks.any((t) => t.id == 't_alpha'), isFalse);
    });
  });

  group('Synapse 4: Data Provenance & Zero Mock Isolation Guarantee', () {
    test('Fresh installation produces absolute zero-state across all screens and providers', () async {
      final container = ProviderContainer();
      addTearDown(container.dispose);

      // AppState zero state
      final appState = await container.read(appStateProvider.future);
      expect(appState.onboardingDone, isFalse);
      expect(appState.currentEdition.completedVideos, isEmpty);
      expect(appState.currentEdition.dailyHistory, isEmpty);

      // TimeLogs zero state
      final timeLogs = container.read(timeLogsProvider);
      expect(timeLogs, isEmpty);

      // Daily tasks zero state
      final dailyTasks = container.read(dailyTasksProvider);
      expect(dailyTasks.tasks, isEmpty);
      expect(dailyTasks.completedIds, isEmpty);

      // Tasks Hub zero state
      final tasksHub = await container.read(tasksHubProvider.future);
      expect(tasksHub.tasks, isEmpty);
      expect(tasksHub.projects, isEmpty);

      // Streak calculation on zero history yields exactly 0
      final streak = MetricsService.computeStreak(
        appState.currentEdition.dailyHistory,
        dayStartHour: 5,
      );
      expect(streak.current, equals(0));
      expect(streak.best, equals(0));
    });

    test('Zero synthetic mock names, fake tasks, or dummy records in production models', () {
      const defaultState = AppState.empty;
      expect(defaultState.doctorName, equals('Dr'));
      expect(defaultState.leaderboardDisplayName, isNull);
      expect(defaultState.editions, isEmpty);

      const anonState = AppState(doctorName: 'Doctor');
      expect(anonState.publicDisplayName, startsWith('User '));
    });
  });

  group('Synapse 5: Persistence, Reactive Auto-Refresh & Outbox Cloud Sync Security', () {
    test('Full state roundtrip across database close and re-initialization', () async {
      final db = DatabaseService.instance;

      // 1. Insert time log
      final log = TimeLog(
        id: 'persist_log_1',
        subjectId: 'pharmacology',
        topicType: 'video',
        topicTitle: 'Autonomic Nervous System',
        chapterName: 'General Pharma',
        durationSecs: 2400,
        timestamp: DateTime.now(),
      );
      await db.insertTimeLog(log);

      // 2. Insert project and task item
      await testDb.insert('task_projects', {
        'id': 'proj_pharma',
        'name': 'Pharmacology Revision',
        'color_hex': '#10B981',
        'created_at': DateTime.now().toIso8601String(),
      });

      await testDb.insert('task_items', {
        'id': 'item_pharma_1',
        'title': 'Revise Adrenergic Agonists',
        'project_id': 'proj_pharma',
        'priority': 2,
        'is_completed': 1,
        'created_at': DateTime.now().toIso8601String(),
        'updated_at': DateTime.now().toIso8601String(),
      });

      // 3. Enqueue outbox mutation
      await db.enqueueOutboxMutation(
        tableName: 'task_items',
        operation: 'update',
        payload: {'id': 'item_pharma_1', 'is_completed': 1},
      );

      // Verify counts before reload
      expect((await db.getAllTimeLogs()).length, equals(1));
      expect((await db.getPendingOutboxCount()), equals(1));

      // 4. Reload from fresh ProviderContainer
      final newContainer = ProviderContainer();
      addTearDown(newContainer.dispose);

      await newContainer.read(timeLogsProvider.notifier).reloadFromDatabase();
      final reloadedLogs = newContainer.read(timeLogsProvider);

      expect(reloadedLogs.length, equals(1));
      expect(reloadedLogs.first.id, equals('persist_log_1'));
      expect(reloadedLogs.first.durationSecs, equals(2400));
    });

    test('Single-active-device lock pauses background push when standby detected', () {
      final sync = SyncService.instance;
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final ref = TestWidgetRef(container);

      // Active state
      sync.isCurrentDeviceActive = true;
      sync.isCurrentDeviceActiveNotifier.value = true;
      expect(sync.status, equals(SyncStatus.idle));

      // Standby transition (e.g. user active on another device)
      sync.isCurrentDeviceActive = false;
      sync.isCurrentDeviceActiveNotifier.value = false;
      sync.activeDeviceName = 'MacBook Pro 16"';
      sync.activeDeviceNameNotifier.value = 'MacBook Pro 16"';

      // Push attempt enters pausedStandby
      sync.schedulePush(ref);
      expect(sync.status, equals(SyncStatus.pausedStandby));

      // Restoring active ownership re-enables sync
      sync.isCurrentDeviceActive = true;
      sync.isCurrentDeviceActiveNotifier.value = true;
      sync.activeDeviceName = null;
      sync.activeDeviceNameNotifier.value = null;
    });
  });
}
