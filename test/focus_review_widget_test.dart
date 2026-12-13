import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:modulix/models/task_project.dart';
import 'package:modulix/models/time_log.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/providers/time_log_provider.dart';
import 'package:modulix/screens/analytics/focus_session_history_page.dart';
import 'package:modulix/screens/analytics/focus_timer_analytics_page.dart';

class _Logs extends TimeLogsNotifier {
  _Logs(List<TimeLog> logs) : super() {
    state = logs;
  }
}

class _Tasks extends TasksHubNotifier {
  final TasksHubState data;
  _Tasks(this.data);
  @override
  Future<TasksHubState> build() async => data;
}

void main() {
  testWidgets('shows exact focus, older sessions and linked project navigation',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now();
    final logs = List.generate(
        25,
        (i) => TimeLog(
            id: '$i',
            subjectId: i == 24 ? 'anatomy' : 'general',
            projectId: 'p',
            topicType: 'task',
            topicTitle: 'Session $i',
            chapterName: i == 24 ? 'Thorax' : '',
            durationSecs: 82,
            timestamp: now.subtract(Duration(minutes: i))));
    final router = GoRouter(initialLocation: '/focus', routes: [
      GoRoute(
          path: '/focus', builder: (_, __) => const FocusTimerAnalyticsPage()),
      GoRoute(
          path: '/analytics/tasks-analytics',
          builder: (_, __) =>
              const Scaffold(body: Text('Task review destination'))),
      GoRoute(
          path: '/analytics/plan-insights',
          builder: (_, __) =>
              const Scaffold(body: Text('Project review destination'))),
      GoRoute(
          path: '/analytics/project/:projectId',
          builder: (_, s) => Scaffold(
              body: Text('Project insights ${s.pathParameters['projectId']}'))),
      GoRoute(
          path: '/analytics/focus-history',
          builder: (_, s) => FocusSessionHistoryPage(
                initialProjectId: s.uri.queryParameters['projectId'],
                initialTaskId: s.uri.queryParameters['taskId'],
              )),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(overrides: [
      timeLogsProvider.overrideWith((ref) => _Logs(logs)),
      focusLogsReadyProvider.overrideWith((ref) async {}),
      tasksHubProvider.overrideWith(() => _Tasks(TasksHubState(projects: [
            TaskProject(id: 'p', name: 'Renal project', createdAt: now)
          ]))),
    ], child: MaterialApp.router(routerConfig: router)));
    await tester.pumpAndSettle();
    expect(find.text('1m 22s'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Browse all 25 sessions'), 500,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Session 3'), findsNothing);
    await tester.tap(find.text('Browse all 25 sessions'));
    await tester.pumpAndSettle();
    expect(find.text('25 sessions · grouped by study day'), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('history-search')), '24');
    await tester.pumpAndSettle();
    expect(find.text('1 session · 1m 22s · grouped by study day'), findsOneWidget);
    expect(find.text('Session 24'), findsOneWidget);
    expect(find.text('Anatomy'), findsOneWidget);
    expect(find.text('Thorax'), findsOneWidget);
    expect(find.text('Session 0'), findsNothing);
    await tester.ensureVisible(find.text('Session 24'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Project insights'));
    await tester.pumpAndSettle();
    expect(find.text('Project insights p'), findsOneWidget);
    router.pop();
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    router.go('/focus');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Task review'), 500,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Task review'));
    await tester.pumpAndSettle();
    expect(find.text('Task review destination'), findsOneWidget);
    router.go('/focus');
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Project review'), 500,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Project review'));
    await tester.pumpAndSettle();
    expect(find.text('Project review destination'), findsOneWidget);
  });

  testWidgets('reports unavailable focus storage instead of showing zero',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(ProviderScope(overrides: [
      focusLogsReadyProvider
          .overrideWith((ref) async => throw StateError('unavailable')),
      tasksHubProvider.overrideWith(() => _Tasks(const TasksHubState())),
    ], child: const MaterialApp(home: FocusTimerAnalyticsPage())));
    await tester.pumpAndSettle();
    expect(
        find.text('Couldn’t load focus sessions. Try again'), findsOneWidget);
    expect(find.text('No recorded focus sessions yet.'), findsNothing);
  });
  testWidgets('long focus sessions and project names fit large text',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now();
    final log = TimeLog(
        id: 'long',
        subjectId: 'general',
        projectId: 'p',
        topicType: 'task',
        topicTitle: 'A long study session with a detailed title',
        chapterName: '',
        durationSecs: 123456,
        timestamp: now);
    await tester.pumpWidget(ProviderScope(
        overrides: [
          timeLogsProvider.overrideWith((ref) => _Logs([log])),
          focusLogsReadyProvider.overrideWith((ref) async {}),
          tasksHubProvider.overrideWith(() => _Tasks(TasksHubState(projects: [
                TaskProject(
                    id: 'p',
                    name: 'A long project name for revision',
                    createdAt: now)
              ]))),
        ],
        child: MaterialApp(
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!),
            home: const FocusTimerAnalyticsPage())));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
        find.text('A long study session with a detailed title'), 300,
        scrollable: find.byType(Scrollable).first);
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('Browse all 1 session'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Browse all 1 session'));
    await tester.pumpAndSettle();
    expect(find.text('Session history'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
