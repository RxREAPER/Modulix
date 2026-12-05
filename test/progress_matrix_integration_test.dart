import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/models/time_log.dart';
import 'package:modulix/providers/app_state_provider.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/providers/time_log_provider.dart';
import 'package:modulix/screens/analytics/analytics_screen.dart';
import 'package:modulix/services/metrics_service.dart';
import 'package:modulix/widgets/analytics/neet_consistency_matrix.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _App extends AppStateNotifier {
  @override
  Future<AppState> build() async => const AppState(dayStartHour: 5);
}

class _Tasks extends TasksHubNotifier {
  final TasksHubState data;
  _Tasks(this.data);
  @override
  Future<TasksHubState> build() async => data;
}

class _Logs extends TimeLogsNotifier {
  _Logs(List<TimeLog> logs) : super() {
    state = logs;
  }
}

void main() {
  testWidgets('Progress cards fit a narrow screen with large text',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(ProviderScope(
        overrides: [
          appStateProvider.overrideWith(() => _App()),
          tasksHubProvider.overrideWith(() => _Tasks(const TasksHubState())),
          timeLogsProvider.overrideWith((ref) => _Logs([])),
          focusLogsReadyProvider.overrideWith((ref) async {}),
        ],
        child: MaterialApp(
            builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: const TextScaler.linear(2)),
                child: child!),
            home: const AnalyticsScreen())));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.scrollUntilVisible(find.text('Subject Mastery'), 300,
        scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.text('1Y'));
    await tester.tap(find.text('1Y'));
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  testWidgets('matrix receives actual focus and completed task data',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime.now();
    final key = MetricsService.todayKey(5, now);
    final task = TaskItem(
        id: 't',
        title: 'Task',
        isCompleted: true,
        completedAt: now,
        createdAt: now,
        updatedAt: now);
    final log = TimeLog(
        id: 'l',
        subjectId: 'general',
        topicType: 'standalone',
        topicTitle: '',
        chapterName: '',
        durationSecs: 47,
        timestamp: now);
    await tester.pumpWidget(ProviderScope(overrides: [
      appStateProvider.overrideWith(() => _App()),
      tasksHubProvider.overrideWith(() => _Tasks(TasksHubState(tasks: [task]))),
      timeLogsProvider.overrideWith((ref) => _Logs([log])),
      focusLogsReadyProvider.overrideWith((ref) async {}),
    ], child: const MaterialApp(home: AnalyticsScreen())));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    final matrix = tester
        .widget<NeetConsistencyMatrix>(find.byType(NeetConsistencyMatrix));
    expect(matrix.dailyFocusSecs?[key], 47);
    expect(matrix.dailyTasks?[key], 1);
    expect(matrix.dayStartHour, 5);
  });
}
