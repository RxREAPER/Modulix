import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/models/task_project.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/providers/time_log_provider.dart';
import 'package:modulix/screens/analytics/daily_tasks_analytics_page.dart';
import 'package:modulix/screens/analytics/projects_analytics_page.dart';
import 'package:modulix/services/metrics_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Tasks extends TasksHubNotifier {
  final TasksHubState data;
  _Tasks(this.data);
  @override
  Future<TasksHubState> build() async => data;
}

void main() {
  testWidgets(
      'reviews link to one another and a project task opens its project',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now();
    final state = TasksHubState(projects: [
      TaskProject(id: 'p', name: 'Renal review', createdAt: now),
      TaskProject(
          id: 'old', name: 'Earlier project', isArchived: true, createdAt: now)
    ], tasks: [
      TaskItem(
          id: 'old-task',
          title: 'Finished earlier work',
          projectId: 'old',
          isCompleted: true,
          completedAt: now,
          createdAt: now,
          updatedAt: now),
      TaskItem(
          id: 't',
          title: 'Read notes',
          projectId: 'p',
          dueDate: MetricsService.studyDayDate(5),
          createdAt: now,
          updatedAt: now),
    ]);
    final router = GoRouter(initialLocation: '/review', routes: [
      GoRoute(
          path: '/review', builder: (_, __) => const DailyTasksAnalyticsPage()),
      GoRoute(
          path: '/analytics/plan-insights',
          builder: (_, __) => const ProjectsAnalyticsPage()),
      GoRoute(
          path: '/analytics/tasks-analytics',
          builder: (_, __) => const DailyTasksAnalyticsPage()),
      GoRoute(
          path: '/analytics/focus-analytics',
          builder: (_, __) => const Scaffold(body: Text('Focus destination'))),
      GoRoute(
          path: '/tasks',
          builder: (_, __) => const Scaffold(body: Text('Tasks destination'))),
      GoRoute(
          path: '/tasks/completed',
          builder: (_, __) =>
              const Scaffold(body: Text('Completed destination'))),
      GoRoute(
          path: '/analytics/project/:projectId',
          builder: (_, s) => Scaffold(
              body: Text('Project insights ${s.pathParameters['projectId']}'))),
      GoRoute(
          path: '/analytics/task/:taskId',
          builder: (_, s) => Scaffold(
              body: Text('Task details ${s.pathParameters['taskId']}'))),
      GoRoute(
          path: '/tasks/project/:projectId',
          builder: (_, s) =>
              Scaffold(body: Text('Project ${s.pathParameters['projectId']}'))),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(overrides: [
      tasksHubProvider.overrideWith(() => _Tasks(state)),
      projectFocusTotalsProvider.overrideWith((ref) async => {}),
    ], child: MaterialApp.router(routerConfig: router)));
    await tester.pumpAndSettle();
    expect(find.text('Renal review'), findsOneWidget);
    expect(find.text('Earlier project · Archived'), findsOneWidget);
    await tester.tap(find.text('Finished earlier work'));
    await tester.pumpAndSettle();
    expect(find.text('Task details old-task'), findsOneWidget);
    router.go('/review');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read notes'));
    await tester.pumpAndSettle();
    expect(find.text('Task details t'), findsOneWidget);
    router.go('/review');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('analytics-tab-projects')));
    await tester.pumpAndSettle();
    expect(find.text('Project review'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('analytics-tab-focus')));
    await tester.pumpAndSettle();
    expect(find.text('Focus destination'), findsOneWidget);
    router.go('/analytics/plan-insights');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('analytics-tab-tasks')));
    await tester.pumpAndSettle();
    expect(find.text('Scheduled today'), findsWidgets);
    await tester.tap(find.byKey(const ValueKey('analytics-tab-focus')));
    await tester.pumpAndSettle();
    expect(find.text('Focus destination'), findsOneWidget);
    router.go('/analytics/tasks-analytics');
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('open-tasks-hub')));
    await tester.pumpAndSettle();
    expect(find.text('Tasks destination'), findsOneWidget);
  });
}
