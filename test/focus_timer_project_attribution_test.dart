import 'dart:async';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:modulix/models/task_item.dart';
import 'package:modulix/models/task_project.dart';
import 'package:modulix/providers/focus_timer_provider.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/services/ambient_audio_service.dart';
import 'package:modulix/services/database_service.dart';
import 'package:modulix/services/storage_service.dart';

class _LoadingTasks extends TasksHubNotifier {
  final Completer<TasksHubState> pending = Completer();
  @override
  Future<TasksHubState> build() => pending.future;
  @override
  Future<void> markTaskComplete(String taskId) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  test('session retains project when the Tasks Hub has not loaded', () async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    AmbientAudioService.instance.bypassNativeAudio = true;
    final db = await DatabaseService.instance.database;
    final now = DateTime.now();
    final project =
        TaskProject(id: 'attribution-p', name: 'Project', createdAt: now);
    final task = TaskItem(
        id: 'attribution-t',
        title: 'Task',
        projectId: project.id,
        createdAt: now,
        updatedAt: now);
    await db.insert('task_projects', project.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    await db.insert('task_items', task.toMap(),
        conflictAlgorithm: ConflictAlgorithm.replace);
    final loading = _LoadingTasks();
    final container = ProviderContainer(
        overrides: [tasksHubProvider.overrideWith(() => loading)]);
    addTearDown(container.dispose);
    final timer = container.read(focusTimerProvider.notifier);
    await timer.restoreFuture;
    // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
    timer.state = timer.state.copyWith(
        boundTaskId: task.id,
        topicId: task.id,
        topicType: 'task',
        topicTitle: task.title,
        focusSecondsElapsed: 82,
        hasTarget: true);
    final results =
        await Future.wait([timer.finishSession(), timer.finishSession()]);
    final log = results.first;
    expect(results.last?.id, log?.id);
    expect(log?.projectId, project.id);
    expect(log?.durationSecs, 82);
    final saved = (await DatabaseService.instance.getAllTimeLogs())
        .where((entry) => entry.id == log?.id)
        .single;
    expect(saved.projectId, project.id);
    loading.pending.complete(const TasksHubState());
  });
}
