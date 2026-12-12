import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'package:modulix/models/app_state.dart';
import 'package:modulix/models/syllabus.dart';
import 'package:modulix/providers/app_state_provider.dart';
import 'package:modulix/providers/focus_timer_provider.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/services/metrics_service.dart';
import 'package:modulix/services/storage_service.dart';

class _TestAppState extends AppStateNotifier {
  @override
  Future<AppState> build() async => const AppState(
        editions: {
          'marrow_8':
              EditionState(completedVideos: {'v1': '2026-01-02T09:00:00'}),
        },
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
  });

  test('a two-per-day plan puts its first two unfinished videos on today', () async {
    final container = ProviderContainer(overrides: [appStateProvider.overrideWith(_TestAppState.new)]);
    addTearDown(container.dispose);
    await container.read(appStateProvider.future);
    await container.read(tasksHubProvider.future);
    final notifier = container.read(tasksHubProvider.notifier);
    final videos = List.generate(4, (i) => Video(
      id: 'pace_$i', title: 'Lecture ${i + 1}', subjectId: 'anatomy',
      chapterName: 'Unit', serialNumber: i + 1,
    ));
    final project = await notifier.createModuleProject(
      name: 'Unit', subjectId: 'anatomy', subjectName: 'Anatomy',
      unitName: 'Unit', videos: videos, perDayModules: 2,
    );
    addTearDown(() => notifier.deleteProject(project.id));
    final state = container.read(tasksHubProvider).requireValue;
    final today = state.todayTasks.where((task) => task.projectId == project.id).toList();
    final tomorrow = state.tomorrowTasks.where((task) => task.projectId == project.id).toList();
    expect(today.map((task) => task.moduleId), ['pace_0', 'pace_1']);
    expect(tomorrow.map((task) => task.moduleId), ['pace_2', 'pace_3']);
  });

  test(
      'library project retains completion and schedules remaining videos by deadline',
      () async {
    final container = ProviderContainer(
        overrides: [appStateProvider.overrideWith(_TestAppState.new)]);
    addTearDown(container.dispose);
    await container.read(appStateProvider.future);
    await container.read(tasksHubProvider.future);
    final today = MetricsService.studyDayDate(5);
    final videos = List.generate(
        5,
        (i) => Video(
              id: 'v${i + 1}',
              title: 'Video ${i + 1}',
              subjectId: 'anatomy',
              chapterName: 'Unit',
              serialNumber: i + 1,
            ));
    final notifier = container.read(tasksHubProvider.notifier);
    final project = await notifier.createModuleProject(
      name: 'Unit',
      subjectId: 'anatomy',
      subjectName: 'Anatomy',
      unitName: 'Unit',
      videos: videos,
      deadline: today.add(const Duration(days: 1)),
    );
    addTearDown(() => notifier.deleteProject(project.id));
    final tasks = container
        .read(tasksHubProvider)
        .requireValue
        .tasksForProject(project.id);
    final completed = tasks.singleWhere((task) => task.moduleId == 'v1');
    expect(completed.isCompleted, isTrue);
    expect(completed.completedAt, DateTime(2026, 1, 2, 9));
    expect(project.perDayModules, 2);
    final remaining = tasks.where((task) => !task.isCompleted).toList();
    expect(remaining.where((task) => task.dueDate == today).length, 2);
    expect(
        remaining
            .where((task) => task.dueDate == today.add(const Duration(days: 1)))
            .length,
        2);
    await notifier
        .updateProjectAndReschedule(project.copyWith(perDayModules: 1));
    final rescheduled = container
        .read(tasksHubProvider)
        .requireValue
        .tasksForProject(project.id);
    expect(rescheduled.singleWhere((task) => task.moduleId == 'v1').completedAt,
        completed.completedAt);
    expect(
        rescheduled
            .where((task) => !task.isCompleted && task.dueDate == today)
            .length,
        1);
    expect(
        rescheduled
            .where((task) =>
                !task.isCompleted &&
                task.dueDate == today.add(const Duration(days: 3)))
            .length,
        1);
    await notifier.syncVideoCompletion(['v2'], 'marrow_6_5', true);
    expect(
        container
            .read(tasksHubProvider)
            .requireValue
            .tasksForProject(project.id)
            .singleWhere((task) => task.moduleId == 'v2')
            .isCompleted,
        isFalse);
    await notifier.syncVideoCompletion(['v2'], 'marrow_8', true);
    expect(
        container
            .read(tasksHubProvider)
            .requireValue
            .tasksForProject(project.id)
            .singleWhere((task) => task.moduleId == 'v2')
            .isCompleted,
        isTrue);
    await notifier.syncVideoCompletion(['v2'], 'marrow_8', false);
    expect(
        container
            .read(tasksHubProvider)
            .requireValue
            .tasksForProject(project.id)
            .singleWhere((task) => task.moduleId == 'v2')
            .isCompleted,
        isFalse);
    await container.read(appStateProvider.notifier).markVideosBulk(['v3']);
    expect(
        container
            .read(tasksHubProvider)
            .requireValue
            .tasksForProject(project.id)
            .singleWhere((task) => task.moduleId == 'v3')
            .isCompleted,
        isTrue);
    await container.read(appStateProvider.notifier).unmarkVideosBulk(['v3']);
    expect(
        container
            .read(tasksHubProvider)
            .requireValue
            .tasksForProject(project.id)
            .singleWhere((task) => task.moduleId == 'v3')
            .isCompleted,
        isFalse);
    await container
        .read(appStateProvider.notifier)
        .markVideoComplete('v4', editionId: 'marrow_6_5');
    expect(
        container
            .read(appStateProvider)
            .requireValue
            .editions['marrow_6_5']!
            .completedVideos
            .containsKey('v4'),
        isTrue);
    expect(
        container
            .read(tasksHubProvider)
            .requireValue
            .tasksForProject(project.id)
            .singleWhere((task) => task.moduleId == 'v4')
            .isCompleted,
        isFalse);
    await container
        .read(appStateProvider.notifier)
        .markVideoComplete('v4', editionId: 'marrow_8');
    expect(
        container
            .read(tasksHubProvider)
            .requireValue
            .tasksForProject(project.id)
            .singleWhere((task) => task.moduleId == 'v4')
            .isCompleted,
        isTrue);
  });

  test('timer task selection binds and clears its project task', () {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    final timer = container.read(focusTimerProvider.notifier);
    timer.setTask(
        subjectId: 'anatomy',
        subjectName: 'Anatomy',
        topicId: 'task-1',
        topicTitle: 'Review',
        topicType: 'task');
    expect(container.read(focusTimerProvider).boundTaskId, 'task-1');
    timer.setTask(
        subjectId: 'anatomy',
        subjectName: 'Anatomy',
        topicId: 'video-1',
        topicTitle: 'Video',
        topicType: 'video');
    expect(container.read(focusTimerProvider).boundTaskId, isNull);
  });
}
