import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/models/task_project.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/providers/time_log_provider.dart';
import 'package:modulix/screens/projects/projects_hub_screen.dart';
import 'package:modulix/screens/analytics/projects_analytics_page.dart';
import 'package:modulix/screens/tasks/completed_tasks_screen.dart';
import 'package:modulix/widgets/tasks/tasks_quick_add_sheet.dart';

class _MockTasksHubNotifier extends TasksHubNotifier {
  final TasksHubState _initial;
  _MockTasksHubNotifier(this._initial);

  @override
  Future<TasksHubState> build() async => _initial;

  final addedTasks = <TaskItem>[];
  final updatedTasks = <TaskItem>[];
  final archivedProjects = <String>[];

  @override
  Future<void> toggleArchiveProject(String projectId) async {
    archivedProjects.add(projectId);
  }

  @override
  Future<void> addTask(TaskItem task) async => addedTasks.add(task);

  @override
  Future<void> updateTask(TaskItem task) async => updatedTasks.add(task);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('empty project review fits large text and offers a real setup action', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(360, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final now = DateTime(2026, 11, 30);
    final notifier = _MockTasksHubNotifier(TasksHubState(projects: [TaskProject(
      id: 'empty', name: 'A longer personal revision project', mode: 'self_study',
      subjectName: 'Community Medicine', createdAt: now)]));
    await tester.pumpWidget(ProviderScope(overrides: [
      tasksHubProvider.overrideWith(() => notifier),
      projectFocusTotalsProvider.overrideWith((ref) async => {}),
    ], child: MaterialApp(builder: (context, child) => MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)), child: child!),
      home: const ProjectsAnalyticsPage())));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.scrollUntilVisible(find.text('A longer personal revision project').hitTestable(), 250,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('A longer personal revision project'));
    await tester.pumpAndSettle();
    expect(find.text('Project insights'), findsOneWidget);
    await tester.scrollUntilVisible(find.text('Add first task').hitTestable(), 250,
        scrollable: find.byType(Scrollable).last);
    expect(find.text('Add first task'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('completed project insights can archive without changing its tasks', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime.now();
    final notifier = _MockTasksHubNotifier(TasksHubState(projects: [TaskProject(
      id: 'complete', name: 'Finished revision', createdAt: now)], tasks: [TaskItem(
      id: 'finished', title: 'Reviewed topic', projectId: 'complete',
      isCompleted: true, completedAt: now, createdAt: now, updatedAt: now)]));
    await tester.pumpWidget(ProviderScope(overrides: [
      tasksHubProvider.overrideWith(() => notifier),
      projectFocusTotalsProvider.overrideWith((ref) async => {'complete': 30}),
    ], child: const MaterialApp(home: ProjectsAnalyticsPage())));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Finished revision'), 250, scrollable: find.byType(Scrollable).first);
    await tester.tap(find.text('Finished revision'));
    await tester.pumpAndSettle();
    expect(find.text('30s'), findsWidgets);
    await tester.scrollUntilVisible(find.text('Archive completed project').hitTestable(), 200,
        scrollable: find.byType(Scrollable).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive completed project'));
    await tester.pumpAndSettle();
    expect(notifier.archivedProjects, ['complete']);
    expect(notifier.updatedTasks, isEmpty);
  });

  testWidgets('Project progress counts active project tasks and shows the subject', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime(2026, 1, 1);
    final project = TaskProject(id: 'active', name: 'Renal', subjectName: 'Pathology', createdAt: now);
    final archived = TaskProject(id: 'archived', name: 'Old', isArchived: true, createdAt: now);
    final notifier = _MockTasksHubNotifier(TasksHubState(
      projects: [project, archived],
      tasks: [
        TaskItem(id: 'done', title: 'Finished', projectId: 'active', isCompleted: true, createdAt: now, updatedAt: now),
        TaskItem(id: 'pending', title: 'Next', projectId: 'active', createdAt: now, updatedAt: now),
        TaskItem(id: 'old', title: 'Archived task', projectId: 'archived', createdAt: now, updatedAt: now),
      ],
    ));
    await tester.pumpWidget(ProviderScope(
      overrides: [tasksHubProvider.overrideWith(() => notifier),
        projectFocusTotalsProvider.overrideWith((ref) async => {'active': 82})],
      child: const MaterialApp(home: ProjectsAnalyticsPage()),
    ));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Where to focus'), 250, scrollable: find.byType(Scrollable).first);
    expect(find.text('Where to focus'), findsOneWidget);
    expect(find.text('1 of 2 done · 1 left'), findsOneWidget);
    expect(find.text('1m 22s focus'), findsOneWidget);
    expect(find.text('Pathology'), findsOneWidget);
    expect(find.text('Old'), findsNothing);
    await tester.ensureVisible(find.text('Renal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Renal'));
    await tester.pumpAndSettle();
    expect(find.text('Project insights'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('Focus on next task'), findsOneWidget);
  });

  testWidgets('Editing a task preserves its existing details', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime(2026, 1, 1);
    final original = TaskItem(
      id: 'existing',
      title: 'Old title',
      note: 'Keep this note',
      estimatedMinutes: 45,
      moduleId: 'module-1',
      createdAt: now,
      updatedAt: now,
    );
    final notifier = _MockTasksHubNotifier(TasksHubState(tasks: [original]));
    await tester.pumpWidget(ProviderScope(
      overrides: [tasksHubProvider.overrideWith(() => notifier)],
      child: MaterialApp(home: Builder(builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => TasksQuickAddSheet.show(context, task: original),
          child: const Text('Edit'),
        ),
      ))),
    ));
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'New title');
    await tester.pump();
    await tester.tap(find.text('Save changes'));
    await tester.pumpAndSettle();
    final updated = notifier.updatedTasks.single;
    expect(updated.title, 'New title');
    expect(updated.id, original.id);
    expect(updated.note, original.note);
    expect(updated.estimatedMinutes, original.estimatedMinutes);
    expect(updated.moduleId, original.moduleId);
  });

  testWidgets('Quick add keeps scheduling controls visible and requires a title', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final notifier = _MockTasksHubNotifier(const TasksHubState());
    tester.view.physicalSize = const Size(360, 680);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(ProviderScope(
      overrides: [tasksHubProvider.overrideWith(() => notifier)],
      child: MaterialApp(
        home: Builder(builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => TasksQuickAddSheet.show(context),
            child: const Text('Open composer'),
          ),
        )),
      ),
    ));
    await tester.tap(find.text('Open composer'));
    await tester.pumpAndSettle();

    expect(find.text('New task'), findsOneWidget);
    await tester.tap(find.text('Schedule and details'));
    await tester.pumpAndSettle();
    expect(find.text('Pick Date').hitTestable(), findsOneWidget);
    expect(find.text('Priority').hitTestable(), findsOneWidget);
    await tester.tap(find.text('Add task'));
    expect(notifier.addedTasks, isEmpty);

    await tester.enterText(find.byType(TextField), 'Review ECGs');
    await tester.pump();
    await tester.tap(find.text('Add task'));
    await tester.pumpAndSettle();
    expect(notifier.addedTasks.single.title, 'Review ECGs');
    expect(find.text('New task'), findsNothing);
  });

  group('TasksHubState Rolling 7-Day Window & Categorization', () {
    test('filters completed tasks correctly by Today, Yesterday, and Older within 7 days', () {
      final now = DateTime.now();
      const dayStartHour = 5;

      final tToday = TaskItem(
        id: 't_today',
        title: 'Review Cardiology ECGs',
        isCompleted: true,
        completedAt: now,
        createdAt: now,
        updatedAt: now,
      );

      final tYesterday = TaskItem(
        id: 't_yesterday',
        title: 'Nephrology Case Study',
        isCompleted: true,
        completedAt: now.subtract(const Duration(days: 1)),
        createdAt: now.subtract(const Duration(days: 1)),
        updatedAt: now.subtract(const Duration(days: 1)),
      );

      final tPast5Days = TaskItem(
        id: 't_past5',
        title: 'Pharmacology flashcards',
        isCompleted: true,
        completedAt: now.subtract(const Duration(days: 4)),
        createdAt: now.subtract(const Duration(days: 4)),
        updatedAt: now.subtract(const Duration(days: 4)),
      );

      final tPast10Days = TaskItem(
        id: 't_past10',
        title: 'Old Anatomical Dissection',
        isCompleted: true,
        completedAt: now.subtract(const Duration(days: 10)),
        createdAt: now.subtract(const Duration(days: 10)),
        updatedAt: now.subtract(const Duration(days: 10)),
      );

      final state = TasksHubState(
        tasks: [tToday, tYesterday, tPast5Days, tPast10Days],
        dayStartHour: dayStartHour,
      );

      // Past 10 days should not be in completedPast7Days
      final past7 = state.completedPast7Days;
      expect(past7.any((t) => t.id == 't_past10'), isFalse);
      expect(past7.any((t) => t.id == 't_today'), isTrue);
      expect(past7.any((t) => t.id == 't_yesterday'), isTrue);
      expect(past7.any((t) => t.id == 't_past5'), isTrue);
    });
  });

  group('CompletedTasksScreen Widget Tests', () {
    testWidgets('renders completed tasks archive and headers', (tester) async {
      SharedPreferences.setMockInitialValues({});

      final now = DateTime.now();
      final sampleTasks = [
        TaskItem(
          id: 'task_1',
          title: 'Pathology Quiz 1',
          isCompleted: true,
          completedAt: now,
          createdAt: now,
          updatedAt: now,
        ),
        TaskItem(
          id: 'task_2',
          title: 'Draft Research Proposal',
          isCompleted: true,
          completedAt: now.subtract(const Duration(days: 1)),
          createdAt: now.subtract(const Duration(days: 1)),
          updatedAt: now.subtract(const Duration(days: 1)),
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tasksHubProvider.overrideWith(
              () => _MockTasksHubNotifier(TasksHubState(tasks: sampleTasks)),
            ),
          ],
          child: const MaterialApp(
            home: CompletedTasksScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Completed Tasks'), findsOneWidget);
      expect(find.text('Pathology Quiz 1'), findsOneWidget);
      expect(find.text('Draft Research Proposal'), findsOneWidget);
    });
  });

  group('ProjectsHubScreen Widget Tests', () {
    testWidgets('renders Module Projects and Custom Projects with understated tags and actions', (tester) async {
      SharedPreferences.setMockInitialValues({});

      final sampleProjects = [
        TaskProject(
          id: 'proj_1',
          name: 'Internal Medicine Sprint',
          colorHex: '#10B981',
          mode: 'self_study',
          createdAt: DateTime.now(),
          deadline: DateTime.now().add(const Duration(days: 14)),
        ),
        TaskProject(
          id: 'proj_2',
          name: 'Anatomy Curriculum Track',
          subjectId: 'anat',
          subjectName: 'Anatomy',
          colorHex: '#3B82F6',
          mode: 'module',
          createdAt: DateTime.now(),
          deadline: DateTime.now().add(const Duration(days: 30)),
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            tasksHubProvider.overrideWith(
              () => _MockTasksHubNotifier(TasksHubState(projects: sampleProjects)),
            ),
          ],
          child: const MaterialApp(
            home: ProjectsHubScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Projects'), findsOneWidget);
      expect(find.text('Your projects'), findsOneWidget);
      expect(find.text('Archived (0)'), findsOneWidget);
      expect(find.text('Internal Medicine Sprint'), findsOneWidget);
      expect(find.text('Anatomy Curriculum Track'), findsOneWidget);
      // Tagless design: no badge tags
      expect(find.text('custom'), findsNothing);
      expect(find.text('module'), findsNothing);
    });
  });
}
