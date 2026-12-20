import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/models/daily_desk_task.dart';
import 'package:modulix/models/syllabus.dart';
import 'package:modulix/models/time_log.dart';
import 'package:modulix/providers/app_state_provider.dart';
import 'package:modulix/providers/daily_tasks_provider.dart';
import 'package:modulix/providers/syllabus_provider.dart';
import 'package:modulix/providers/time_log_provider.dart';
import 'package:modulix/screens/analytics/analytics_screen.dart';
import 'package:modulix/screens/analytics/study_plan_analytics_page.dart';
import 'package:modulix/screens/analytics/focus_timer_analytics_page.dart';
import 'package:modulix/screens/analytics/daily_tasks_analytics_page.dart';
import 'package:modulix/screens/analytics/subject_mastery_analytics_page.dart';
import 'package:modulix/widgets/analytics/progress_radial_gauge.dart';
import 'package:modulix/widgets/analytics/concentric_donut_indicator.dart';
import 'package:modulix/widgets/analytics/segmented_velocity_pill.dart';
import 'package:modulix/widgets/analytics/chronotype_heat_strip.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/services/metrics_service.dart';

class _MockAppStateNotifier extends AppStateNotifier {
  final AppState _initial;
  _MockAppStateNotifier(this._initial);

  @override
  Future<AppState> build() async => _initial;
}

class _MockDailyTasksNotifier extends DailyTasksNotifier {
  final DailyTasksState _initial;
  _MockDailyTasksNotifier(this._initial) : super(null) {
    state = _initial;
  }
}

class _MockTasksHubNotifier extends TasksHubNotifier {
  final TasksHubState _initial;
  _MockTasksHubNotifier(this._initial);

  @override
  Future<TasksHubState> build() async => _initial;
}

class _MockTimeLogsNotifier extends TimeLogsNotifier {
  _MockTimeLogsNotifier(List<TimeLog> initial) : super() {
    state = initial;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const testSubjects = [
    Subject(
      id: 'anat',
      name: 'Anatomy',
      displayName: 'Anatomy',
      chapters: [
        Chapter(
          name: 'Upper Limb',
          videos: [
            Video(
              id: 'anat_v1',
              title: 'Introduction to Upper Limb',
              subjectId: 'anat',
              chapterName: 'Upper Limb',
              durationMins: 30,
              serialNumber: 1,
            ),
            Video(
              id: 'anat_v2',
              title: 'Brachial Plexus',
              subjectId: 'anat',
              chapterName: 'Upper Limb',
              durationMins: 45,
              serialNumber: 2,
            ),
          ],
        ),
      ],
      accent: Colors.blue,
    ),
    Subject(
      id: 'path',
      name: 'Pathology',
      displayName: 'Pathology',
      chapters: [
        Chapter(
          name: 'General Pathology',
          videos: [
            Video(
              id: 'path_v1',
              title: 'Cell Injury',
              subjectId: 'path',
              chapterName: 'General Pathology',
              durationMins: 40,
              serialNumber: 1,
            ),
          ],
        ),
      ],
      accent: Colors.red,
    ),
  ];

  final testAppState = AppState(
    activeEdition: 'marrow_8',
    editions: {
      'marrow_8': EditionState(
        plan: const StudyPlan(
          targetSubject: 'anat',
          targetUnits: ['Upper Limb'],
          targetDate: '2026-12-31',
          videosPerDay: 4,
        ),
        completedVideos: {
          'anat_v1': DateTime.now().toIso8601String(),
        },
        dailyHistory: {
          '2026-10-22': 2,
          '2026-10-21': 3,
        },
      ),
    },
  );

  final testTimeLogs = [
    TimeLog(
      id: 'log_1',
      subjectId: 'anat',
      topicType: 'video',
      topicTitle: 'Brachial Plexus',
      chapterName: 'Upper Limb',
      durationSecs: 1800,
      timestamp: DateTime.now(),
    ),
  ];

  const testTasksState = DailyTasksState(
    tasks: [
      DailyDeskTask(
        id: 't_1',
        title: 'Review Upper Limb',
        category: TaskCategory.video,
      ),
      DailyDeskTask(
        id: 't_2',
        title: 'Solve 20 MCQs',
        category: TaskCategory.qbank,
      ),
    ],
    completedIds: {'t_1'},
  );

  final testTasksHubState = TasksHubState(
    tasks: [
      TaskItem(
        id: 't_1',
        title: 'Review Upper Limb',
        dueDate: MetricsService.studyDayDate(5),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
      TaskItem(
        id: 't_2',
        title: 'Solve 20 MCQs',
        dueDate: MetricsService.studyDayDate(5),
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      ),
    ],
  );

  group('Custom Analytics UI Components Tests', () {
    testWidgets('ProgressRadialGauge renders percentage text correctly', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ProgressRadialGauge(progress: 0.75, size: 80),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('75%'), findsOneWidget);
    });

    testWidgets('ConcentricDonutIndicator renders without exceptions', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ConcentricDonutIndicator(
              progress1: 0.6,
              progress2: 0.4,
              progress3: 0.2,
              size: 60,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(ConcentricDonutIndicator), findsOneWidget);
    });

    testWidgets('SegmentedVelocityPill renders discrete segments and velocity label', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SegmentedVelocityPill(
              totalSegments: 5,
              completedSegments: 3,
              activeColor: Colors.green,
              velocityLabel: '+15% vs yesterday',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('+15% vs yesterday'), findsOneWidget);
    });

    testWidgets('ChronotypeHeatStrip renders 24-hour visual intervals', (tester) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: ChronotypeHeatStrip(
              hourMinutes: {8: 45, 14: 60, 21: 90},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('CHRONOTYPE INTENSITY (24H)'), findsOneWidget);
      expect(find.text('12 AM'), findsOneWidget);
      expect(find.text('12 PM'), findsOneWidget);
    });
  });

  group('AnalyticsScreen Overhaul Hub Cards Tests', () {
    testWidgets('AnalyticsScreen renders all 4 Performance Hubs with interactive indicators', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStateProvider.overrideWith(() => _MockAppStateNotifier(testAppState)),
            activeSyllabusProvider.overrideWithValue(const AsyncValue.data(testSubjects)),
            timeLogsProvider.overrideWith((ref) => _MockTimeLogsNotifier(testTimeLogs)),
            focusLogsReadyProvider.overrideWith((ref) async {}),
            dailyTasksProvider.overrideWith((ref) => _MockDailyTasksNotifier(testTasksState)),
          ],
          child: const MaterialApp(
            home: AnalyticsScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Progress'), findsOneWidget);
      expect(find.text('STUDY STREAK'), findsOneWidget);

      // Zone 2: Module Planner
      expect(find.text('Projects'), findsOneWidget);
      expect(find.text('Module Plan Progress'), findsNothing);

      // Focus card
      expect(find.text('Focus'), findsOneWidget);
      expect(find.text('View focus review'), findsOneWidget);

      // Daily Tasks (Renamed to Task analytics)
      expect(find.text('Tasks'), findsOneWidget);

      // The curriculum review is available from Progress.
      await tester.scrollUntilVisible(find.text('Subject Mastery'), 400, scrollable: find.byType(Scrollable).first);
      expect(find.text('Subject Mastery'), findsOneWidget);
    });

    testWidgets('Progress links current task and project reviews without legacy fallback', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final router = GoRouter(initialLocation: '/analytics', routes: [
        GoRoute(path: '/analytics', builder: (_, __) => const AnalyticsScreen(), routes: [
          GoRoute(path: 'tasks-analytics', builder: (_, __) => const DailyTasksAnalyticsPage()),
          GoRoute(path: 'plan-insights', builder: (_, __) => const Scaffold(body: Text('Project review destination'))),
        ]),
        GoRoute(path: '/tasks', builder: (_, __) => const Scaffold(body: Text('Current tasks destination'))),
      ]);
      addTearDown(router.dispose);
      await tester.pumpWidget(ProviderScope(overrides: [
        appStateProvider.overrideWith(() => _MockAppStateNotifier(testAppState)),
        activeSyllabusProvider.overrideWithValue(const AsyncValue.data(testSubjects)),
        timeLogsProvider.overrideWith((ref) => _MockTimeLogsNotifier(testTimeLogs)),
        focusLogsReadyProvider.overrideWith((ref) async {}),
        dailyTasksProvider.overrideWith((ref) => _MockDailyTasksNotifier(testTasksState)),
        tasksHubProvider.overrideWith(() => _MockTasksHubNotifier(const TasksHubState())),
      ], child: MaterialApp.router(routerConfig: router)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('No tasks scheduled today'), findsOneWidget);
      await tester.tap(find.text('Tasks').first);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Task review'), findsOneWidget);
      expect(find.text('Nothing scheduled for this study day.'), findsOneWidget);
      expect(find.text('Review Upper Limb'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('analytics-tab-projects')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Project review destination'), findsOneWidget);
      router.go('/analytics');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.text('Projects'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));
      expect(find.text('Project review destination'), findsOneWidget);
    });

    testWidgets('AnalyticsScreen renders cold-start preview banner and navigates to /timer when CTA is tapped', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      var navigatedToTimer = false;
      final router = GoRouter(
        initialLocation: '/analytics',
        routes: [
          GoRoute(
            path: '/analytics',
            builder: (context, state) => const AnalyticsScreen(),
          ),
          GoRoute(
            path: '/timer',
            builder: (context, state) {
              navigatedToTimer = true;
              return const Scaffold(body: Text('Timer Screen'));
            },
          ),
        ],
      );

      const coldStartAppState = AppState(
        activeEdition: 'marrow_8',
        editions: {
          'marrow_8': EditionState(),
        },
      );

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStateProvider.overrideWith(() => _MockAppStateNotifier(coldStartAppState)),
            activeSyllabusProvider.overrideWithValue(const AsyncValue.data(testSubjects)),
            timeLogsProvider.overrideWith((ref) => _MockTimeLogsNotifier([])),
            focusLogsReadyProvider.overrideWith((ref) async {}),
            dailyTasksProvider.overrideWith((ref) => _MockDailyTasksNotifier(const DailyTasksState())),
            tasksHubProvider.overrideWith(() => _MockTasksHubNotifier(const TasksHubState())),
          ],
          child: MaterialApp.router(
            routerConfig: router,
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(find.text('Welcome to Progress'), findsOneWidget);
      expect(find.text('Ready for your first session?'), findsOneWidget);
      expect(find.text('Start First Focus Session'), findsOneWidget);

      await tester.tap(find.text('Start First Focus Session'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(navigatedToTimer, isTrue);
      expect(find.text('Timer Screen'), findsOneWidget);
    });
  });

  group('Dedicated Full Page Views Tests', () {
    testWidgets('StudyPlanAnalyticsPage renders what-if pace slider and unit matrix', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStateProvider.overrideWith(() => _MockAppStateNotifier(testAppState)),
            activeSyllabusProvider.overrideWithValue(const AsyncValue.data(testSubjects)),
          ],
          child: const MaterialApp(
            home: StudyPlanAnalyticsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Module Plan Progress'), findsOneWidget);
      expect(find.text('WHAT-IF VELOCITY SIMULATOR'), findsOneWidget);
      expect(find.byType(Slider), findsOneWidget);
      expect(find.text('Upper Limb'), findsOneWidget);
    });

    testWidgets('FocusTimerAnalyticsPage renders timeframe selector and recent sessions', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStateProvider.overrideWith(() => _MockAppStateNotifier(testAppState)),
            timeLogsProvider.overrideWith((ref) => _MockTimeLogsNotifier(testTimeLogs)),
            focusLogsReadyProvider.overrideWith((ref) async {}),
          ],
          child: const MaterialApp(
            home: FocusTimerAnalyticsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Focus & Pomodoro Log'), findsOneWidget);
      expect(find.text('7D'), findsOneWidget);
      expect(find.text('30D'), findsOneWidget);
      expect(find.text('Brachial Plexus'), findsOneWidget);
    });

    testWidgets('Task review renders current scheduled tasks and activity', (tester) async {
      tester.view.physicalSize = const Size(800, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStateProvider.overrideWith(() => _MockAppStateNotifier(testAppState)),
            dailyTasksProvider.overrideWith((ref) => _MockDailyTasksNotifier(testTasksState)),
            tasksHubProvider.overrideWith(() => _MockTasksHubNotifier(testTasksHubState)),
          ],
          child: const MaterialApp(
            home: DailyTasksAnalyticsPage(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text('Task review'), findsOneWidget);
      expect(find.text('Recent activity'), findsOneWidget);
      expect(find.text('Review Upper Limb'), findsOneWidget);
    });

    testWidgets('SubjectMasteryAnalyticsPage renders phase pills and subject list', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            appStateProvider.overrideWith(() => _MockAppStateNotifier(testAppState)),
            activeSyllabusProvider.overrideWithValue(const AsyncValue.data(testSubjects)),
          ],
          child: const MaterialApp(
            home: SubjectMasteryAnalyticsPage(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Subject Mastery'), findsOneWidget);
      expect(find.text('Anatomy'), findsOneWidget);
      expect(find.text('Pathology'), findsOneWidget);
    });
  });
}
