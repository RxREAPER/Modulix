import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/syllabus.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/models/task_project.dart';
import 'package:modulix/providers/focus_timer_provider.dart';
import 'package:modulix/providers/syllabus_provider.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/services/metrics_service.dart';
import 'package:modulix/widgets/timer/task_picker_sheet.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Tasks extends TasksHubNotifier {
  _Tasks(this.initial);
  final TasksHubState initial;
  @override
  Future<TasksHubState> build() async => initial;
}

void main() {
  testWidgets(
      'picker shows current and overdue work grouped by project and preserves module identity',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    final now = DateTime.now();
    final today = MetricsService.studyDayDate(5, now);
    final project = TaskProject(
        id: 'project', name: 'Renal', subjectId: 'renal', createdAt: now);
    final archived = TaskProject(
        id: 'old', name: 'Old project', isArchived: true, createdAt: now);
    TaskItem task(String id, String title,
            {String? projectId, String? moduleId, DateTime? dueDate}) =>
        TaskItem(
          id: id,
          title: title,
          projectId: projectId,
          moduleId: moduleId,
          dueDate: dueDate,
          createdAt: now,
          updatedAt: now,
        );
    final tasks = [
      task('personal', 'Personal reading', dueDate: today),
      task('lecture-task', 'Kidney lecture',
          projectId: project.id, moduleId: 'kidney-video', dueDate: today),
      task('late', 'Earlier work',
          dueDate: today.subtract(const Duration(days: 1))),
      task('hidden', 'Archived work', projectId: archived.id, dueDate: today),
      task('future', 'Future reading',
          dueDate: today.add(const Duration(days: 4))),
    ];
    SelectedTaskInfo? selection;
    final container = ProviderContainer(overrides: [
      tasksHubProvider.overrideWith(() =>
          _Tasks(TasksHubState(projects: [project, archived], tasks: tasks))),
      moduleVideoProvider.overrideWith((ref, key) => AsyncValue.data(Video(
            id: key.id,
            title: 'Kidney',
            subjectId: 'renal',
            chapterName: 'Renal',
            serialNumber: 7,
            durationMins: 22,
            durationSecs: 30,
          ))),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
            home: Scaffold(
          body: Builder(
              builder: (context) => TextButton(
                    onPressed: () => TaskPickerSheet.show(context,
                        onSelect: (task) => selection = task),
                    child: const Text('Open selector'),
                  )),
        ))));
    await tester.tap(find.text('Open selector'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.byType(ChoiceChip), findsNothing);
    expect(find.text('Standalone tasks'), findsOneWidget);
    expect(find.text('Future reading'), findsOneWidget);
    expect(find.text('Renal'), findsOneWidget);
    expect(find.text('Earlier work'), findsOneWidget);
    expect(find.text('Archived work'), findsNothing);
    expect(find.text('Video 7 · Today · 22m 30s'), findsOneWidget);
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kidney lecture'));
    await tester.pumpAndSettle();
    expect(selection?.boundTaskId, 'lecture-task');
    expect(selection?.topicId, 'kidney-video');
    expect(selection?.topicType, 'video');
    container.read(focusTimerProvider.notifier).setTask(
          subjectId: selection!.subjectId,
          subjectName: selection!.subjectName,
          topicId: selection!.topicId,
          boundTaskId: selection!.boundTaskId,
          topicTitle: selection!.topicTitle,
          topicType: selection!.topicType,
        );
    final timer = container.read(focusTimerProvider);
    expect(timer.boundTaskId, 'lecture-task');
    expect(timer.topicId, 'kidney-video');
  });
}
