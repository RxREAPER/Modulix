import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:modulix/models/app_state.dart';
import 'package:modulix/models/focus_analytics.dart';
import 'package:modulix/models/personalization_profile.dart';
import 'package:modulix/models/project_analytics.dart';
import 'package:modulix/models/task_analytics.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/models/task_project.dart';
import 'package:modulix/models/time_log.dart';
import 'package:modulix/providers/app_state_provider.dart';
import 'package:modulix/providers/personalization_provider.dart';
import 'package:modulix/providers/syllabus_provider.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/providers/time_log_provider.dart';
import 'package:modulix/screens/analytics/analytics_screen.dart';
import 'package:modulix/screens/analytics/daily_tasks_analytics_page.dart';
import 'package:modulix/screens/analytics/focus_session_history_page.dart';
import 'package:modulix/screens/analytics/focus_timer_analytics_page.dart';
import 'package:modulix/screens/analytics/project_insights_page.dart';
import 'package:modulix/screens/analytics/projects_analytics_page.dart';
import 'package:modulix/screens/analytics/task_analytics_detail_page.dart';
import 'package:modulix/services/database_service.dart';
import 'package:modulix/services/metrics_service.dart';
import 'package:modulix/theme/app_theme.dart';
import 'package:modulix/theme/modulix_theme.dart';

class _MockAppState extends AppStateNotifier {
  final AppState initial;
  _MockAppState(this.initial);
  @override
  Future<AppState> build() async => initial;
}

class _MockHub extends TasksHubNotifier {
  final TasksHubState initial;
  _MockHub(this.initial);
  @override
  Future<TasksHubState> build() async => initial;
}

class _MockLogs extends TimeLogsNotifier {
  _MockLogs(List<TimeLog> logs) : super() {
    state = logs;
  }
}

class _MockPersonalization extends PersonalizationNotifier {
  @override
  Future<PersonalizationProfile> build() async =>
      PersonalizationProfile.defaults();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });

  group('Attribution & consistency unit rules', () {
    test('counts dual-attributed session once and resolves legacy task project',
        () async {
      SharedPreferences.setMockInitialValues({});
      final db = DatabaseService.instance;
      await db.clearAllTimeLogs();
      final sqlite = await db.database;

      final now = DateTime.now();
      final project =
          TaskProject(id: 'proj_a', name: 'Cardiology', createdAt: now);
      final taskCustom = TaskItem(
        id: 'task_custom',
        title: 'Heart failure notes',
        projectId: project.id,
        createdAt: now,
        updatedAt: now,
      );
      final taskModule = TaskItem(
        id: 'task_mod',
        title: 'ECG Basics',
        projectId: project.id,
        moduleId: 'med__v1',
        createdAt: now,
        updatedAt: now,
      );
      await sqlite.insert('task_projects', project.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);
      await sqlite.insert('task_items', taskCustom.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);
      await sqlite.insert('task_items', taskModule.toMap(),
          conflictAlgorithm: ConflictAlgorithm.replace);

      await db.insertTimeLogsBatch([
        // Both projectId and taskId present -> must count ONCE (120s).
        TimeLog(
          id: 'both',
          subjectId: 'med',
          projectId: project.id,
          taskId: taskModule.id,
          topicId: taskModule.moduleId,
          topicType: 'video',
          topicTitle: taskModule.title,
          durationSecs: 120,
          timestamp: now.subtract(const Duration(minutes: 10)),
        ),
        // Legacy task-only log (projectId missing) -> resolves to proj_a via task_items (60s).
        TimeLog(
          id: 'legacy_task',
          subjectId: 'med',
          topicId: taskCustom.id,
          topicType: 'task',
          topicTitle: taskCustom.title,
          durationSecs: 60,
          timestamp: now.subtract(const Duration(minutes: 20)),
        ),
        // Legacy library video without projectId -> stays unattributed.
        TimeLog(
          id: 'library_video',
          subjectId: 'med',
          topicId: 'med__v1',
          topicType: 'video',
          topicTitle: 'ECG Basics',
          durationSecs: 300,
          timestamp: now.subtract(const Duration(minutes: 30)),
        ),
        // Explicit projectId preserved even if task no longer exists.
        TimeLog(
          id: 'deleted_task_proj',
          subjectId: 'med',
          projectId: project.id,
          taskId: 'deleted_task',
          topicId: 'deleted_task',
          topicType: 'task',
          topicTitle: 'Old Task',
          durationSecs: 45,
          timestamp: now.subtract(const Duration(minutes: 40)),
        ),
      ]);

      final sqlStats = await db.getProjectFocusStats(now);
      final focus =
          FocusAnalytics.fromLogs(await db.getAllTimeLogs(), 5, now: now);
      final tasksById = {
        taskCustom.id: taskCustom,
        taskModule.id: taskModule,
      };

      expect(sqlStats[project.id]?.seconds, 225);
      expect(sqlStats[project.id]?.sessions, 3);
      expect(focus.secondsForProject(project.id, tasksById: tasksById), 225);
      expect(
          focus.sessionCountForProject(project.id, tasksById: tasksById), 3);

      // Module task with explicit taskId matches only 'both'.
      expect(focus.secondsForTask(taskModule.id, tasksById: tasksById), 120);
      expect(
          focus.sessionCountForTask(taskModule.id, tasksById: tasksById), 1);

      // Legacy custom task matches 'legacy_task'.
      expect(focus.secondsForTask(taskCustom.id, tasksById: tasksById), 60);
      expect(
          focus.sessionCountForTask(taskCustom.id, tasksById: tasksById), 1);
    });
  });

  group('Preview selection and deadline states', () {
    test(
        'orders overdue -> upcoming deadline -> no deadline -> completed, and completed never appears overdue',
        () {
      final now = DateTime(2026, 12, 13, 10);
      final today = MetricsService.studyDayDate(5, now);
      final state = TasksHubState(dayStartHour: 5, projects: [
        TaskProject(
            id: 'done_past',
            name: 'Done Past',
            deadline: today.subtract(const Duration(days: 5)),
            createdAt: now),
        TaskProject(id: 'no_due', name: 'No Due', createdAt: now),
        TaskProject(
            id: 'soon',
            name: 'Soon',
            deadline: today.add(const Duration(days: 3)),
            createdAt: now),
        TaskProject(
            id: 'late',
            name: 'Late',
            deadline: today.subtract(const Duration(days: 2)),
            createdAt: now),
      ], tasks: [
        TaskItem(
            id: 't_done',
            title: 'Finished',
            projectId: 'done_past',
            isCompleted: true,
            completedAt: now,
            createdAt: now,
            updatedAt: now),
        TaskItem(
            id: 't_nodue',
            title: 'Unscheduled',
            projectId: 'no_due',
            createdAt: now,
            updatedAt: now),
        TaskItem(
            id: 't_soon',
            title: 'Upcoming',
            projectId: 'soon',
            createdAt: now,
            updatedAt: now),
        TaskItem(
            id: 't_late',
            title: 'Overdue proj',
            projectId: 'late',
            createdAt: now,
            updatedAt: now),
      ]);

      final analytics = ProjectAnalytics.fromState(state, now: now);
      expect(analytics.previewProjects.map((p) => p.project.id),
          ['late', 'soon', 'no_due', 'done_past']);
      expect(analytics.previewProjects[0].previewStateLabel, '2 days overdue');
      expect(analytics.previewProjects[1].previewStateLabel, 'Due in 3 days');
      expect(analytics.previewProjects[2].previewStateLabel, 'No deadline');
      expect(analytics.previewProjects[3].previewStateLabel, 'Complete');
      expect(analytics.previewProjects[3].isDeadlineOverdue, isFalse);
    });

    test(
        'tasks preview selects latest dated completion and prioritizes overdue before up-next',
        () {
      final now = DateTime(2026, 12, 13, 10);
      final today = MetricsService.studyDayDate(5, now);
      final state = TasksHubState(dayStartHour: 5, tasks: [
        TaskItem(
          id: 'undated_done',
          title: 'Old undated',
          isCompleted: true,
          createdAt: now,
          updatedAt: now.add(const Duration(hours: 1)),
        ),
        TaskItem(
          id: 'dated_done',
          title: 'Cardiology revision',
          isCompleted: true,
          completedAt: now.subtract(const Duration(hours: 2)),
          createdAt: now,
          updatedAt: now,
        ),
        TaskItem(
          id: 'today_task',
          title: 'Practice questions',
          dueDate: today,
          createdAt: now,
          updatedAt: now,
        ),
        TaskItem(
          id: 'overdue_task',
          title: 'Catch up video',
          dueDate: today.subtract(const Duration(days: 1)),
          createdAt: now,
          updatedAt: now,
        ),
      ]);

      final review = TaskAnalytics.fromState(state, now: now);
      expect(review.latestCompleted?.id, 'dated_done');
      expect(review.nextScheduled?.id, 'overdue_task');
      expect(review.isNextScheduledOverdue, isTrue);
    });
  });

  group('End-to-end Progress interlinking and filtered history', () {
    testWidgets(
        'navigates Progress -> Project Insights -> Task Details -> Filtered Focus History and clears filter without leaking',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(420, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final now = DateTime.now();
      final today = MetricsService.studyDayDate(5, now);
      final p1 = TaskProject(
        id: 'p1',
        name: 'Anatomy Sprint with a very long project title that truncates cleanly',
        deadline: today.add(const Duration(days: 2)),
        createdAt: now,
      );
      final p2 = TaskProject(
        id: 'p2',
        name: 'Pathology Plan',
        createdAt: now,
      );
      final t1 = TaskItem(
        id: 't1',
        title: 'Brachial plexus notes',
        projectId: 'p1',
        dueDate: today,
        createdAt: now,
        updatedAt: now,
      );
      final t2 = TaskItem(
        id: 't2',
        title: 'Upper limb review',
        projectId: 'p1',
        isCompleted: true,
        completedAt: now.subtract(const Duration(hours: 1)),
        createdAt: now,
        updatedAt: now,
      );
      final t3 = TaskItem(
        id: 't3',
        title: 'Robbins cell injury',
        projectId: 'p2',
        dueDate: today.add(const Duration(days: 1)),
        createdAt: now,
        updatedAt: now,
      );

      final logs = [
        TimeLog(
          id: 'l1',
          subjectId: 'anat',
          projectId: 'p1',
          taskId: 't1',
          topicId: 't1',
          topicType: 'task',
          topicTitle: 'Brachial plexus notes',
          durationSecs: 1500,
          timestamp: now.subtract(const Duration(minutes: 25)),
        ),
        TimeLog(
          id: 'l2',
          subjectId: 'path',
          projectId: 'p2',
          taskId: 't3',
          topicId: 't3',
          topicType: 'task',
          topicTitle: 'Robbins cell injury',
          durationSecs: 900,
          timestamp: now.subtract(const Duration(minutes: 90)),
        ),
      ];

      final hubState = TasksHubState(projects: [p1, p2], tasks: [t1, t2, t3]);
      final router = GoRouter(initialLocation: '/analytics', routes: [
        GoRoute(
          path: '/analytics',
          builder: (_, __) => const AnalyticsScreen(),
          routes: [
            GoRoute(
              path: 'plan-insights',
              builder: (_, __) => const ProjectsAnalyticsPage(),
            ),
            GoRoute(
              path: 'project/:projectId',
              builder: (_, s) => ProjectInsightsPage(
                projectId: s.pathParameters['projectId']!,
              ),
            ),
            GoRoute(
              path: 'tasks-analytics',
              builder: (_, __) => const DailyTasksAnalyticsPage(),
            ),
            GoRoute(
              path: 'task/:taskId',
              builder: (_, s) => TaskAnalyticsDetailPage(
                taskId: s.pathParameters['taskId']!,
              ),
            ),
            GoRoute(
              path: 'focus-analytics',
              builder: (_, __) => const FocusTimerAnalyticsPage(),
            ),
            GoRoute(
              path: 'focus-history',
              builder: (_, s) {
                final pid = s.uri.queryParameters['projectId'];
                final tid = s.uri.queryParameters['taskId'];
                return FocusSessionHistoryPage(
                  key: ValueKey('history-${pid ?? ''}-${tid ?? ''}'),
                  initialProjectId: pid,
                  initialTaskId: tid,
                );
              },
            ),
          ],
        ),
      ]);
      addTearDown(router.dispose);

      await tester.pumpWidget(ProviderScope(
        overrides: [
          appStateProvider.overrideWith((() => _MockAppState(const AppState()))),
          personalizationProvider.overrideWith(() => _MockPersonalization()),
          activeSyllabusProvider.overrideWithValue(const AsyncValue.data([])),
          tasksHubProvider.overrideWith(() => _MockHub(hubState)),
          timeLogsProvider.overrideWith((ref) => _MockLogs(logs)),
          focusLogsReadyProvider.overrideWith((ref) async {}),
          projectFocusTotalsProvider
              .overrideWith((ref) async => {'p1': 1500, 'p2': 900}),
          projectFocusStatsProvider.overrideWith((ref) async => {
                'p1': (seconds: 1500, sessions: 1),
                'p2': (seconds: 900, sessions: 1),
              }),
        ],
        child: MaterialApp.router(routerConfig: router),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));

      // Cards render previews cleanly.
      expect(find.text('Due in 2 days'), findsOneWidget);
      expect(find.text('Finished: Upper limb review'), findsOneWidget);
      expect(find.text('Up next: Brachial plexus notes'), findsOneWidget);
      expect(find.text('40m'), findsWidgets);
      expect(tester.takeException(), isNull);

      // Progress Projects card chip -> Project Insights.
      await tester.tap(find.textContaining('Anatomy Sprint').last);
      await tester.pumpAndSettle();
      expect(find.text('Project insights'), findsOneWidget);
      expect(find.text('25m'), findsWidgets);

      // Project Insights -> Task Details (via next step row).
      await tester.tap(find.text('Brachial plexus notes').hitTestable().first);
      await tester.pumpAndSettle();
      expect(find.text('Task details'), findsOneWidget);

      // Task Details -> Filtered Focus History for task t1.
      await tester.tap(find.text('25m').hitTestable().first);
      await tester.pumpAndSettle();
      expect(find.text('Session history'), findsOneWidget);
      expect(find.text('Task: Brachial plexus notes'), findsOneWidget);
      expect(find.text('Robbins cell injury'), findsNothing);

      // Clear filter reveals all sessions.
      await tester.tap(find.byKey(const ValueKey('clear-history-filter')));
      await tester.pumpAndSettle();
      expect(find.text('Robbins cell injury'), findsWidgets);
      expect(find.text('Task: Brachial plexus notes'), findsNothing);

      // Opening filtered history for p2 does not leak prior filter.
      router.push('/analytics/focus-history?projectId=p2');
      await tester.pumpAndSettle();
      expect(find.text('Project: Pathology Plan'), findsOneWidget);
      expect(find.text('Brachial plexus notes'), findsNothing);
      expect(find.text('Robbins cell injury'), findsWidgets);
    });

    testWidgets(
        'cards fit dark theme and 2x text scaling without overflow',
        (tester) async {
      SharedPreferences.setMockInitialValues({});
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(() => AppTheme.current = FlowMDThemeExtension.defaultPaper);

      AppTheme.current = FlowMDThemeExtension.from(
        preset: PalettePreset.slate,
        accent: AccentPigment.cobalt,
      );
      final now = DateTime.now();
      final state = TasksHubState(projects: [
        TaskProject(
          id: 'p',
          name: 'Very long dark mode project name that should truncate nicely',
          deadline: now.add(const Duration(days: 1)),
          createdAt: now,
        ),
      ], tasks: [
        TaskItem(
          id: 't1',
          title: 'Very long task title for large font scale verification',
          projectId: 'p',
          dueDate: MetricsService.studyDayDate(5, now),
          createdAt: now,
          updatedAt: now,
        ),
      ]);

      await tester.pumpWidget(ProviderScope(
        overrides: [
          appStateProvider.overrideWith(() => _MockAppState(const AppState())),
          personalizationProvider.overrideWith(() => _MockPersonalization()),
          activeSyllabusProvider.overrideWithValue(const AsyncValue.data([])),
          tasksHubProvider.overrideWith(() => _MockHub(state)),
          timeLogsProvider.overrideWith((ref) => _MockLogs(const [])),
          focusLogsReadyProvider.overrideWith((ref) async {}),
        ],
        child: MaterialApp(
          theme: FlowMDThemeFactory.build(
            preset: PalettePreset.slate,
            accent: AccentPigment.cobalt,
          ),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          home: const AnalyticsScreen(),
        ),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(tester.takeException(), isNull);
    });
  });
}
