import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/models/syllabus.dart';
import 'package:modulix/providers/syllabus_provider.dart';
import 'package:modulix/models/task_project.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/providers/quick_start_provider.dart';
import 'package:modulix/screens/home/home_screen.dart';
import 'package:modulix/services/metrics_service.dart';
import 'package:modulix/providers/time_log_provider.dart';
import 'package:modulix/screens/projects/projects_hub_screen.dart';
import 'package:modulix/screens/analytics/projects_analytics_page.dart';
import 'package:modulix/screens/tasks/completed_tasks_screen.dart';
import 'package:modulix/screens/tasks/tasks_hub_screen.dart';

import 'package:modulix/widgets/tasks/inline_task_entry.dart';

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

class _FailingDeleteTasks extends TasksHubNotifier {
  _FailingDeleteTasks(this.task);
  final TaskItem task;

  @override
  Future<TasksHubState> build() async => TasksHubState(tasks: [task]);

  @override
  Future<void> deleteTask(String taskId) async => throw StateError('write failed');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Home keeps standalone tasks in Today and adds inside each project', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime.now();
    final today = MetricsService.studyDayDate(5, now);
    final projects = [
      for (final name in ['Renal', 'Cardiology', 'Neurology'])
        TaskProject(id: name, name: name, createdAt: now),
      TaskProject(id: 'Archived', name: 'Archived', createdAt: now, isArchived: true),
    ];
    final tasks = [
      TaskItem(id: 'solo', title: 'Solo task', dueDate: today, createdAt: now, updatedAt: now),
      TaskItem(id: 'renal', title: 'Renal task', projectId: 'Renal', dueDate: today, createdAt: now, updatedAt: now),
      for (var index = 1; index <= 3; index++)
        TaskItem(id: 'future-$index', title: 'Renal follow-up $index', projectId: 'Renal',
          dueDate: DateUtils.addDaysToDate(today, index), priority: TaskItemPriority.values[index - 1],
          createdAt: now, updatedAt: now),
      TaskItem(id: 'complete', title: 'Completed renal task', projectId: 'Renal',
        dueDate: today, isCompleted: true, completedAt: now, createdAt: now, updatedAt: now),

    ];
    final notifier = _MockTasksHubNotifier(TasksHubState(projects: projects, tasks: tasks));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        tasksHubProvider.overrideWith(() => notifier),
        quickStartProvider.overrideWith((ref) => QuickStartNotifier(
          ref, const QuickStartState(isDismissed: true),
        )),
      ],
      child: const MaterialApp(home: Scaffold(body: SingleChildScrollView(
        child: Column(children: [HomeTasksCard(), HomeProjectsCard()]),
      ))),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    final todayCard = find.byType(HomeTasksCard);
    final projectCard = find.byType(HomeProjectsCard);
    expect(find.descendant(of: todayCard, matching: find.text('Solo task')), findsOneWidget);
    expect(find.descendant(of: todayCard, matching: find.text('Renal task')), findsNothing);
    expect(find.descendant(of: projectCard, matching: find.text('Renal task')), findsOneWidget);
    expect(tester.getTopLeft(find.text('Renal task')).dy,
        lessThan(tester.getTopLeft(find.text('Renal follow-up 1')).dy));
    expect(find.text('Renal follow-up 2'), findsOneWidget);
    expect(find.text('Renal follow-up 3'), findsNothing);
    expect(find.text('Completed renal task'), findsNothing);

    expect(find.text('Add task to Archived'), findsNothing);

    final add = find.text('Add task to Neurology');
    await tester.ensureVisible(add);
    await tester.tap(add);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.enterText(find.byType(TextField), 'Review the brainstem');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump(const Duration(milliseconds: 300));
    expect(notifier.addedTasks.single.projectId, 'Neurology');
  });

  testWidgets('scheduled module videos stay under their project with their number and duration', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime.now();
    final today = MetricsService.studyDayDate(5, now);
    final project = TaskProject(id: 'p', name: 'Renal', mode: 'module', createdAt: now);
    final tasks = [
      for (var i = 1; i <= 3; i++)
        TaskItem(id: 'm$i', moduleId: 'v$i', title: 'Lecture $i', projectId: 'p',
          dueDate: DateUtils.addDaysToDate(today, i == 3 ? 1 : 0),
          createdAt: now, updatedAt: now),
    ];
    final notifier = _MockTasksHubNotifier(TasksHubState(projects: [project], tasks: tasks));
    await tester.pumpWidget(ProviderScope(overrides: [
      tasksHubProvider.overrideWith(() => notifier),
      quickStartProvider.overrideWith((ref) => QuickStartNotifier(
        ref, const QuickStartState(isDismissed: true),
      )),
      moduleVideoProvider.overrideWith((ref, key) => AsyncValue.data(Video(
        id: key.id, title: 'Lecture', subjectId: 'renal', chapterName: 'Renal',
        serialNumber: int.parse(key.id.substring(1)), durationMins: 22, durationSecs: 30,
      ))),
    ], child: const MaterialApp(home: Scaffold(body: SingleChildScrollView(child: Column(children: [HomeTasksCard(), HomeProjectsCard()]))))));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.text('Lecture 1'), findsOneWidget);
    expect(find.text('Lecture 2'), findsOneWidget);
    expect(find.descendant(of: find.byType(HomeTasksCard), matching: find.text('Lecture 1')), findsNothing);
    expect(find.descendant(of: find.byType(HomeProjectsCard), matching: find.text('Lecture 1')), findsOneWidget);
    expect(find.text('Lecture 3'), findsOneWidget);
    expect(find.text('22m 30s'), findsNWidgets(3));
    expect(find.descendant(of: find.byType(HomeProjectsCard), matching: find.text('Today')), findsNWidgets(2));
    expect(find.descendant(of: find.byType(HomeProjectsCard), matching: find.text('Tomorrow')), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('Tasks Hub shows completed today below open tasks and keeps its history', (tester) async {
    final now = DateTime.now();
    final day = MetricsService.studyDayDate(6, now);
    final tasks = [
      TaskItem(id: 'due', title: 'Review notes', dueDate: day, createdAt: now, updatedAt: now),
      TaskItem(id: 'old', title: 'Old open task', dueDate: day.subtract(const Duration(days: 1)), createdAt: now, updatedAt: now),
      TaskItem(id: 'done', title: 'Finished today', isCompleted: true, completedAt: now, createdAt: now, updatedAt: now),
      TaskItem(id: 'history', title: 'Finished yesterday', isCompleted: true,
        completedAt: now.subtract(const Duration(days: 1)), createdAt: now, updatedAt: now),
      TaskItem(id: 'planned', title: 'Read tomorrow', dueDate: DateUtils.addDaysToDate(day, 1), createdAt: now, updatedAt: now),
    ];
    final notifier = _MockTasksHubNotifier(TasksHubState(dayStartHour: 6, tasks: tasks));
    await tester.pumpWidget(ProviderScope(
      overrides: [tasksHubProvider.overrideWith(() => notifier)],
      child: const MaterialApp(home: TasksHubScreen()),
    ));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Choose task view'), findsNothing);
    final openTask = find.byKey(const ValueKey('due'));
    final overdueTask = find.byKey(const ValueKey('old'));
    expect(tester.getSize(openTask), tester.getSize(overdueTask));
    expect(tester.getTopLeft(find.text('Finished today')).dy,
        greaterThan(tester.getTopLeft(find.text('Review notes')).dy));
    expect(find.text('Finished yesterday'), findsNothing);
    expect(find.text('Upcoming'), findsOneWidget);
    await tester.tap(find.text('Completed (2)'));
    await tester.pumpAndSettle();
    expect(find.text('Finished yesterday'), findsOneWidget);
    await tester.tap(find.text('Today'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add task'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Review ECGs');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    final task = notifier.addedTasks.single;
    expect(task.projectId, isNull);
    expect(task.isDueToday(6), isTrue);
  });

  testWidgets('failed task removal keeps the row visible', (tester) async {
    final now = DateTime.now();
    final task = TaskItem(id: 'delete-test', title: 'Keep this task',
      dueDate: MetricsService.studyDayDate(5, now), createdAt: now, updatedAt: now);
    await tester.pumpWidget(ProviderScope(
      overrides: [tasksHubProvider.overrideWith(() => _FailingDeleteTasks(task))],
      child: const MaterialApp(home: TasksHubScreen()),
    ));
    await tester.pumpAndSettle();
    await tester.drag(find.byKey(const ValueKey('delete-test')), const Offset(-600, 0));
    await tester.pumpAndSettle();
    expect(find.text('Keep this task'), findsOneWidget);
    expect(find.text('Couldn’t remove task.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
  });

  testWidgets('inline task inherits its project and appears in Today', (tester) async {
    final project = TaskProject(
      id: 'revision',
      name: 'Renal revision',
      createdAt: DateTime.now(),
    );
    final notifier = _MockTasksHubNotifier(TasksHubState(projects: [project]));
    await tester.pumpWidget(ProviderScope(
      overrides: [tasksHubProvider.overrideWith(() => notifier)],
      child: MaterialApp(home: Scaffold(body: InlineTaskEntry(projectId: project.id))),
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Add task'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsNothing);
    await tester.enterText(find.byType(TextField), '  Review acid–base cases  ');
    await tester.pump();
    await tester.tap(find.byTooltip('Save task'));
    await tester.pumpAndSettle();

    final task = notifier.addedTasks.single;
    expect(task.title, 'Review acid–base cases');
    expect(task.projectId, project.id);
    expect(TasksHubState(tasks: [task]).todayTasks.single.id, task.id);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('empty project review fits large text and opens project', (tester) async {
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
    await tester.ensureVisible(find.text('Finished revision'));
    await tester.pumpAndSettle();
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
    await tester.scrollUntilVisible(find.text('Next'), 250,
        scrollable: find.byType(Scrollable).first);
    expect(find.text('Next'), findsOneWidget);
    expect(find.text('Focus on next task'), findsOneWidget);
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

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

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

      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));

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
