import 'dart:async';
import 'dart:math' as math;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter/material.dart' show DateUtils;

import '../models/syllabus.dart' show Video;
import '../models/task_item.dart';
import '../models/task_project.dart';
import '../services/database_service.dart';
import '../services/metrics_service.dart';
import '../services/notification_service.dart';
import '../services/sync_service.dart';
import 'app_state_provider.dart';
import 'daily_tasks_provider.dart';

String _generateId(String prefix) =>
    '${prefix}_${DateTime.now().microsecondsSinceEpoch}_${math.Random().nextInt(9999)}';

/// State container for the Tasks Hub.
class TasksHubState {
  final List<TaskItem> tasks;
  final List<TaskProject> projects;
  final int dayStartHour;

  const TasksHubState({
    this.tasks = const [],
    this.projects = const [],
    this.dayStartHour = 5,
  });

  TasksHubState copyWith({
    List<TaskItem>? tasks,
    List<TaskProject>? projects,
    int? dayStartHour,
  }) =>
      TasksHubState(
        tasks: tasks ?? this.tasks,
        projects: projects ?? this.projects,
        dayStartHour: dayStartHour ?? this.dayStartHour,
      );

  // ─── Project buckets ───────────────────────────────────────────
  List<TaskProject> get activeProjects =>
      projects.where((p) => !p.isArchived).toList();

  List<TaskProject> get archivedProjects =>
      projects.where((p) => p.isArchived).toList();

  // ─── Computed task buckets ─────────────────────────────────────
  List<TaskItem> get todayTasks =>
      tasks.where((t) => !t.isCompleted && t.isDueToday(dayStartHour)).toList()
        ..sort(_byPriority);

  List<TaskItem> get todayCompletedTasks => tasks
      .where((t) => t.isCompleted && t.isDueToday(dayStartHour))
      .toList()
    ..sort((a, b) =>
        (b.completedAt ?? b.updatedAt).compareTo(a.completedAt ?? a.updatedAt));

  List<TaskItem> get tomorrowTasks => tasks
      .where((t) => !t.isCompleted && t.isDueTomorrow(dayStartHour))
      .toList()
    ..sort(_byPriority);

  List<TaskItem> get tomorrowCompletedTasks => tasks
      .where((t) => t.isCompleted && t.isDueTomorrow(dayStartHour))
      .toList()
    ..sort((a, b) =>
        (b.completedAt ?? b.updatedAt).compareTo(a.completedAt ?? a.updatedAt));

  List<TaskItem> get thisWeekTasks => tasks
      .where((t) => !t.isCompleted && t.isDueThisWeek(dayStartHour))
      .toList()
    ..sort((a, b) {
      if (a.dueDate != null && b.dueDate != null) {
        final cmp = a.dueDate!.compareTo(b.dueDate!);
        if (cmp != 0) return cmp;
      }
      return _byPriority(a, b);
    });

  List<TaskItem> get thisWeekCompletedTasks => tasks
      .where((t) => t.isCompleted && t.isDueThisWeek(dayStartHour))
      .toList()
    ..sort((a, b) =>
        (b.completedAt ?? b.updatedAt).compareTo(a.completedAt ?? a.updatedAt));

  List<TaskItem> get overdueTasks =>
      tasks.where((t) => !t.isCompleted && t.isOverdue(dayStartHour)).toList()
        ..sort(_byPriority);

  /// All tasks completed within the rolling past 7 days (including today).
  List<TaskItem> get completedPast7Days {
    final now = DateTime.now();
    final studyToday = MetricsService.studyDayDate(dayStartHour, now);
    final cutoff = studyToday.subtract(const Duration(days: 7));
    return tasks.where((t) {
      if (!t.isCompleted) return false;
      final date = t.completedAt ?? t.updatedAt;
      return date.isAfter(cutoff);
    }).toList()
      ..sort((a, b) => (b.completedAt ?? b.updatedAt)
          .compareTo(a.completedAt ?? a.updatedAt));
  }

  /// Completed tasks completed today (study day).
  List<TaskItem> get todayCompletedLog {
    final now = DateTime.now();
    final studyToday = MetricsService.studyDayDate(dayStartHour, now);
    return completedPast7Days.where((t) {
      final d = t.completedAt ?? t.updatedAt;
      final studyDate = MetricsService.studyDayDate(dayStartHour, d);
      return studyDate.year == studyToday.year &&
          studyDate.month == studyToday.month &&
          studyDate.day == studyToday.day;
    }).toList();
  }

  /// Completed tasks completed yesterday (study day).
  List<TaskItem> get yesterdayCompletedTasks {
    final now = DateTime.now();
    final studyToday = MetricsService.studyDayDate(dayStartHour, now);
    final yesterday = studyToday.subtract(const Duration(days: 1));
    return completedPast7Days.where((t) {
      final d = t.completedAt ?? t.updatedAt;
      final studyDate = MetricsService.studyDayDate(dayStartHour, d);
      return studyDate.year == yesterday.year &&
          studyDate.month == yesterday.month &&
          studyDate.day == yesterday.day;
    }).toList();
  }

  /// Completed tasks older than yesterday within the 7-day rolling window.
  List<TaskItem> get olderCompletedTasks {
    final now = DateTime.now();
    final studyToday = MetricsService.studyDayDate(dayStartHour, now);
    final yesterday = studyToday.subtract(const Duration(days: 1));
    return completedPast7Days.where((t) {
      final d = t.completedAt ?? t.updatedAt;
      final studyDate = MetricsService.studyDayDate(dayStartHour, d);
      final isToday = studyDate.year == studyToday.year &&
          studyDate.month == studyToday.month &&
          studyDate.day == studyToday.day;
      final isYesterday = studyDate.year == yesterday.year &&
          studyDate.month == yesterday.month &&
          studyDate.day == yesterday.day;
      return !isToday && !isYesterday;
    }).toList();
  }

  TaskProject? projectById(String id) {
    try {
      return projects.firstWhere((p) => p.id == id);
    } catch (_) {
      return null;
    }
  }

  List<TaskItem> tasksForProject(String projectId) =>
      tasks.where((t) => t.projectId == projectId).toList()..sort(_byPriority);

  List<TaskItem> activeTasksForProject(String projectId) =>
      tasks.where((t) => t.projectId == projectId && !t.isCompleted).toList()
        ..sort(_byPriority);

  List<TaskItem> completedTasksForProject(String projectId) => tasks
      .where((t) => t.projectId == projectId && t.isCompleted)
      .toList()
    ..sort((a, b) =>
        (b.completedAt ?? b.updatedAt).compareTo(a.completedAt ?? a.updatedAt));

  // ─── Estimated hours per bucket ───────────────────────────────
  double get todayEstimatedHours =>
      _toHours(todayTasks.fold(0, (s, t) => s + (t.estimatedMinutes ?? 25)));

  double get tomorrowEstimatedHours =>
      _toHours(tomorrowTasks.fold(0, (s, t) => s + (t.estimatedMinutes ?? 25)));

  double get thisWeekEstimatedHours =>
      _toHours(thisWeekTasks.fold(0, (s, t) => s + (t.estimatedMinutes ?? 25)));

  double projectEstimatedHours(String projectId) =>
      _toHours(activeTasksForProject(projectId)
          .fold(0, (s, t) => s + (t.estimatedMinutes ?? 25)));

  static double _toHours(int mins) =>
      double.parse((mins / 60.0).toStringAsFixed(1));

  static int _byPriority(TaskItem a, TaskItem b) =>
      a.priority.level.compareTo(b.priority.level);
}

/// Riverpod AsyncNotifier managing [TasksHubState].
class TasksHubNotifier extends AsyncNotifier<TasksHubState> {
  bool _syncListenerInstalled = false;

  void _refreshStreakReminder() {
    try {
      final appState = ref.read(appStateProvider).valueOrNull;
      if (appState != null) {
        unawaited(NotificationService.instance
            .syncAllReminders(appState)
            .catchError((Object _) {}));
      }
    } catch (_) {
      // Reminder refresh must not affect an already persisted task.
    }
  }

  @override
  Future<TasksHubState> build() async {
    if (!_syncListenerInstalled) {
      _syncListenerInstalled = true;
      listenSelf((previous, next) {
        if (previous?.asData != null &&
            next.asData != null &&
            SyncService.instance.status != SyncStatus.syncing) {
          SyncService.instance.schedulePush(ref);
        }
      });
    }
    final tasks = await _loadTasks();
    final projects = await _loadProjects();
    final dayStartHour = ref.watch(
        appStateProvider.select((s) => s.valueOrNull?.dayStartHour ?? 5));
    _refreshStreakReminder();
    return TasksHubState(
        tasks: tasks, projects: projects, dayStartHour: dayStartHour);
  }

  // ─── Task CRUD ────────────────────────────────────────────────

  Future<void> addTask(TaskItem task) async {
    final previousState = state.value;
    if (previousState != null) {
      final tasks = <TaskItem>[...previousState.tasks, task];
      state = AsyncData(previousState.copyWith(tasks: tasks));
    }
    try {
      final db = await DatabaseService.instance.database;
      await db.insert('task_items', task.toMap());
      if (task.isCompleted) _refreshStreakReminder();
    } catch (e) {
      if (previousState != null) {
        state = AsyncData(previousState);
      }
      rethrow;
    }
  }

  Future<void> addTasksBatch(List<TaskItem> newTasks) async {
    if (newTasks.isEmpty) return;
    final previousState = state.value;
    if (previousState != null) {
      final tasks = <TaskItem>[...previousState.tasks, ...newTasks];
      state = AsyncData(previousState.copyWith(tasks: tasks));
    }
    try {
      final db = await DatabaseService.instance.database;
      final batch = db.batch();
      for (final task in newTasks) {
        batch.insert('task_items', task.toMap());
      }
      await batch.commit(noResult: true);
      if (newTasks.any((task) => task.isCompleted)) _refreshStreakReminder();
    } catch (e) {
      if (previousState != null) {
        state = AsyncData(previousState);
      }
      rethrow;
    }
  }

  Future<void> updateTask(TaskItem task) async {
    final previousState = state.value;
    final previous =
        previousState?.tasks.where((t) => t.id == task.id).firstOrNull;
    final updated = task.copyWith(updatedAt: DateTime.now());
    if (previousState != null) {
      final tasks = <TaskItem>[
        for (final t in previousState.tasks)
          if (t.id == task.id) updated else t,
      ];
      state = AsyncData(previousState.copyWith(tasks: tasks));
    }
    try {
      final db = await DatabaseService.instance.database;
      await db.update(
        'task_items',
        updated.toMap(),
        where: 'id = ?',
        whereArgs: [task.id],
      );
      if (previous == null ||
          previous.isCompleted != updated.isCompleted ||
          previous.completedAt != updated.completedAt) {
        _refreshStreakReminder();
      }
    } catch (e) {
      if (previousState != null) {
        state = AsyncData(previousState);
      }
      rethrow;
    }
  }

  Future<void> toggleComplete(String taskId) async {
    final existing =
        state.value?.tasks.where((t) => t.id == taskId).firstOrNull;
    if (existing == null) return;
    final now = DateTime.now();
    final willBeDone = !existing.isCompleted;
    final updated = existing.copyWith(
      isCompleted: willBeDone,
      completedAt: willBeDone ? now : null,
      updatedAt: now,
    );
    await updateTask(updated);

    // Bidirectional sync with curriculum video and daily tasks if linked
    if (existing.moduleId != null && existing.moduleId!.isNotEmpty) {
      final mId = existing.moduleId!;
      final editionTag = existing.tags
          .where((tag) => tag.startsWith('modulix:edition:'))
          .firstOrNull;
      final editionId = editionTag?.substring('modulix:edition:'.length);
      try {
        if (willBeDone) {
          await ref
              .read(appStateProvider.notifier)
              .markVideoComplete(mId, editionId: editionId);
          await ref
              .read(dailyTasksProvider.notifier)
              .markTaskComplete('vid_$mId');
          await ref.read(dailyTasksProvider.notifier).markTaskComplete(mId);
        } else {
          await ref
              .read(appStateProvider.notifier)
              .markVideoIncomplete(mId, editionId: editionId);
          await ref
              .read(dailyTasksProvider.notifier)
              .unmarkTaskComplete('vid_$mId');
          await ref.read(dailyTasksProvider.notifier).unmarkTaskComplete(mId);
        }
      } catch (_) {}
    }
  }

  Future<void> toggleTaskComplete(String taskId) => toggleComplete(taskId);

  Future<void> markTaskComplete(String taskId) async {
    final existing =
        state.value?.tasks.where((t) => t.id == taskId).firstOrNull;
    if (existing == null) return;
    if (!existing.isCompleted) {
      final now = DateTime.now();
      await updateTask(existing.copyWith(
          isCompleted: true, completedAt: now, updatedAt: now));
    }

    // Retry the linked curriculum write even if the task was already marked
    // complete: the previous attempt may have failed between the two stores.
    if (existing.moduleId != null && existing.moduleId!.isNotEmpty) {
      final mId = existing.moduleId!;
      final editionTag = existing.tags
          .where((tag) => tag.startsWith('modulix:edition:'))
          .firstOrNull;
      final editionId = editionTag?.substring('modulix:edition:'.length);
      await ref.read(appStateProvider.future);
      await ref
          .read(appStateProvider.notifier)
          .markVideoComplete(mId, editionId: editionId);
      await ref.read(dailyTasksProvider.notifier).markTaskComplete('vid_$mId');
      await ref.read(dailyTasksProvider.notifier).markTaskComplete(mId);
    }
  }

  Future<void> deleteTask(String taskId) async {
    final previousState = state.value;
    if (previousState != null) {
      final tasks = previousState.tasks.where((t) => t.id != taskId).toList();
      state = AsyncData(previousState.copyWith(tasks: tasks));
    }
    try {
      final db = await DatabaseService.instance.database;
      await db.delete('task_items', where: 'id = ?', whereArgs: [taskId]);
      if (previousState == null ||
          previousState.tasks
              .any((task) => task.id == taskId && task.isCompleted)) {
        _refreshStreakReminder();
      }
    } catch (e) {
      if (previousState != null) {
        state = AsyncData(previousState);
      }
      rethrow;
    }
  }

  // ─── Project Creation Pipelines ──────────────────────────────

  /// Creates a Module-based project with auto-scheduled video module tasks.
  Future<TaskProject> createModuleProject({
    required String name,
    required String subjectId,
    required String subjectName,
    required String unitName,
    required List<Video> videos,
    DateTime? deadline,
    int perDayModules = 2,
  }) async {
    final dayStartHour =
        ref.read(appStateProvider).valueOrNull?.dayStartHour ?? 5;
    final projId = _generateId('proj');
    final now = DateTime.now();
    final today = MetricsService.studyDayDate(dayStartHour, now);
    final completedVideos = ref
            .read(appStateProvider)
            .valueOrNull
            ?.currentEdition
            .completedVideos ??
        const {};
    final editionId =
        ref.read(appStateProvider).valueOrNull?.activeEdition ?? 'marrow_8';
    final remaining =
        videos.where((v) => !completedVideos.containsKey(v.id)).length;
    final deadlineDay = deadline == null
        ? null
        : DateTime(deadline.year, deadline.month, deadline.day);
    final days = deadlineDay == null
        ? 0
        : DateTime.utc(deadlineDay.year, deadlineDay.month, deadlineDay.day)
                .difference(DateTime.utc(today.year, today.month, today.day))
                .inDays +
            1;
    final pace = days > 0 && remaining > 0
        ? (remaining / days).ceil()
        : (perDayModules > 0 ? perDayModules : 1);

    final project = TaskProject(
      id: projId,
      name: name,
      mode: 'module',
      subjectId: subjectId,
      subjectName: subjectName,
      unitName: unitName,
      deadline: deadline,
      perDayModules: pace,
      sortOrder: state.value?.projects.length ?? 0,
      createdAt: now,
    );

    // Build tasks scheduled across days
    final newTasks = <TaskItem>[];
    var pendingIndex = 0;
    for (int i = 0; i < videos.length; i++) {
      final v = videos[i];
      final int estMins =
          v.totalMinutes.round() > 0 ? v.totalMinutes.round() : 25;
      final completion = completedVideos[v.id];
      final completed = completedVideos.containsKey(v.id);
      final completedAt =
          completion is String ? DateTime.tryParse(completion) : null;
      final taskDueDate = completed
          ? null
          : DateUtils.addDaysToDate(today, pendingIndex++ ~/ pace);

      newTasks.add(
        TaskItem(
          id: _generateId('task'),
          title: v.title.trim().isNotEmpty
              ? v.title.trim()
              : 'Module ${v.serialNumber}',
          note: '$subjectName · $unitName',
          dueDate: taskDueDate,
          projectId: projId,
          priority: TaskItemPriority.p3medium,
          estimatedMinutes: estMins,
          moduleId: v.id,
          tags: ['modulix:edition:$editionId'],
          isCompleted: completed,
          completedAt: completed ? (completedAt ?? now) : null,
          createdAt: now,
          updatedAt: now,
        ),
      );
    }

    final db = await DatabaseService.instance.database;
    await db.transaction((txn) async {
      await txn.insert('task_projects', project.toMap());
      if (newTasks.isNotEmpty) {
        final batch = txn.batch();
        for (final t in newTasks) {
          batch.insert('task_items', t.toMap());
        }
        await batch.commit(noResult: true);
      }
    });

    final current = state.valueOrNull;
    if (current != null) {
      state = AsyncData(current.copyWith(
        projects: [...current.projects, project],
        tasks: [...current.tasks, ...newTasks],
      ));
    } else {
      ref.invalidateSelf();
    }

    return project;
  }

  /// Creates a Self-Study project with an initially empty task queue.
  Future<TaskProject> createSelfStudyProject({
    required String name,
    required String subjectId,
    required String subjectName,
    String? unitName,
    DateTime? deadline,
  }) async {
    final projId = _generateId('proj');
    final now = DateTime.now();

    final project = TaskProject(
      id: projId,
      name: name,
      mode: 'self_study',
      subjectId: subjectId,
      subjectName: subjectName,
      unitName: unitName,
      deadline: deadline,
      sortOrder: state.value?.projects.length ?? 0,
      createdAt: now,
    );

    final db = await DatabaseService.instance.database;
    await db.insert('task_projects', project.toMap());

    final updatedProjects = <TaskProject>[
      ...(state.value?.projects ?? []),
      project
    ];
    state = AsyncData(state.value!.copyWith(projects: updatedProjects));

    return project;
  }

  // ─── Project Management ───────────────────────────────────────

  Future<void> addProject(TaskProject project) async {
    final previousState = state.value;
    if (previousState != null) {
      final projects = <TaskProject>[...previousState.projects, project];
      state = AsyncData(previousState.copyWith(projects: projects));
    }
    try {
      final db = await DatabaseService.instance.database;
      await db.insert('task_projects', project.toMap());
    } catch (e) {
      if (previousState != null) {
        state = AsyncData(previousState);
      }
      rethrow;
    }
  }

  Future<void> updateProject(TaskProject project) async {
    final previousState = state.value;
    if (previousState != null) {
      final projects = <TaskProject>[
        for (final p in previousState.projects)
          if (p.id == project.id) project else p,
      ];
      state = AsyncData(previousState.copyWith(projects: projects));
    }
    try {
      final db = await DatabaseService.instance.database;
      await db.update(
        'task_projects',
        project.toMap(),
        where: 'id = ?',
        whereArgs: [project.id],
      );
    } catch (e) {
      if (previousState != null) {
        state = AsyncData(previousState);
      }
      rethrow;
    }
  }

  /// Mirrors curriculum completion into linked project tasks without calling
  /// back into curriculum state. Untagged older tasks have no reliable edition
  /// identity, so they are not changed when a curriculum video is toggled.
  Future<void> syncVideoCompletion(
      Iterable<String> videoIds, String editionId, bool completed) async {
    final current = state.value;
    if (current == null) return;
    final ids = videoIds.toSet();
    final now = DateTime.now();
    final updates = <String, TaskItem>{};
    for (final task in current.tasks) {
      if (task.moduleId == null ||
          !ids.contains(task.moduleId) ||
          task.isCompleted == completed) {
        continue;
      }
      final editionTags =
          task.tags.where((tag) => tag.startsWith('modulix:edition:'));
      if (!editionTags.contains('modulix:edition:$editionId')) continue;
      updates[task.id] = task.copyWith(
          isCompleted: completed,
          completedAt: completed ? now : null,
          updatedAt: now);
    }
    if (updates.isEmpty) return;
    final db = await DatabaseService.instance.database;
    await db.transaction((txn) async {
      for (final task in updates.values) {
        await txn.update('task_items', task.toMap(),
            where: 'id = ?', whereArgs: [task.id]);
      }
    });
    final latest = state.value;
    if (latest != null) {
      state = AsyncData(latest.copyWith(
          tasks: [for (final task in latest.tasks) updates[task.id] ?? task]));
    }
    _refreshStreakReminder();
  }

  /// Applies a new pace only when the user explicitly chooses to reschedule.
  Future<void> updateProjectAndReschedule(TaskProject project) async {
    final previous = state.value;
    if (previous == null) return;
    final today = MetricsService.studyDayDate(previous.dayStartHour);
    final pace = math.max(1, project.perDayModules ?? 1);
    final pending = previous.tasks
        .where((task) =>
            task.projectId == project.id &&
            !task.isCompleted &&
            task.moduleId != null)
        .toList()
      ..sort((a, b) {
        final byDate =
            (a.dueDate ?? a.createdAt).compareTo(b.dueDate ?? b.createdAt);
        return byDate != 0 ? byDate : a.createdAt.compareTo(b.createdAt);
      });
    final updates = <String, TaskItem>{};
    for (var i = 0; i < pending.length; i++) {
      updates[pending[i].id] = pending[i].copyWith(
        dueDate: DateUtils.addDaysToDate(today, i ~/ pace),
        updatedAt: DateTime.now(),
      );
    }
    final db = await DatabaseService.instance.database;
    await db.transaction((txn) async {
      await txn.update('task_projects', project.toMap(),
          where: 'id = ?', whereArgs: [project.id]);
      for (final task in updates.values) {
        await txn.update('task_items', task.toMap(),
            where: 'id = ?', whereArgs: [task.id]);
      }
    });
    final latest = state.value;
    if (latest == null) return;
    state = AsyncData(latest.copyWith(
      projects: [
        for (final p in latest.projects)
          if (p.id == project.id) project else p
      ],
      tasks: [for (final task in latest.tasks) updates[task.id] ?? task],
    ));
  }

  Future<void> toggleArchiveProject(String projectId) async {
    final proj =
        state.value?.projects.where((p) => p.id == projectId).firstOrNull;
    if (proj == null) return;
    final updated = proj.copyWith(isArchived: !proj.isArchived);
    await updateProject(updated);
  }

  Future<void> deleteProject(String projectId) async {
    final previousState = state.value;
    if (previousState != null) {
      final projects =
          previousState.projects.where((p) => p.id != projectId).toList();
      final tasks =
          previousState.tasks.where((t) => t.projectId != projectId).toList();
      state =
          AsyncData(previousState.copyWith(projects: projects, tasks: tasks));
    }
    try {
      final db = await DatabaseService.instance.database;
      await db.transaction((txn) async {
        await txn.delete('task_items',
            where: 'project_id = ?', whereArgs: [projectId]);
        await txn
            .delete('task_projects', where: 'id = ?', whereArgs: [projectId]);
      });
      if (previousState == null ||
          previousState.tasks
              .any((task) => task.projectId == projectId && task.isCompleted)) {
        _refreshStreakReminder();
      }
    } catch (e) {
      if (previousState != null) {
        state = AsyncData(previousState);
      }
      rethrow;
    }
  }

  // ─── Factory helpers ──────────────────────────────────────────

  static TaskItem buildNewTask({
    required String title,
    String? note,
    DateTime? dueDate,
    String? projectId,
    TaskItemPriority priority = TaskItemPriority.p4low,
    int? estimatedMinutes,
    List<String> tags = const [],
  }) {
    final now = DateTime.now();
    final cleanTitle = title.trim();
    return TaskItem(
      id: _generateId('task'),
      title:
          cleanTitle.length > 120 ? cleanTitle.substring(0, 120) : cleanTitle,
      note: note,
      dueDate: dueDate,
      projectId: projectId,
      priority: priority,
      estimatedMinutes: estimatedMinutes,
      tags: tags,
      createdAt: now,
      updatedAt: now,
    );
  }

  TaskProject buildNewProject({
    required String name,
    String colorHex = '#6B7280',
    String iconName = 'list',
  }) {
    final projects = state.value?.projects ?? [];
    return TaskProject(
      id: _generateId('proj'),
      name: name,
      colorHex: colorHex,
      iconName: iconName,
      sortOrder: projects.length,
      createdAt: DateTime.now(),
    );
  }

  // ─── Private loaders ─────────────────────────────────────────

  Future<List<TaskItem>> _loadTasks() async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query('task_items', orderBy: 'created_at DESC');
    return rows.map(TaskItem.fromMap).toList();
  }

  Future<List<TaskProject>> _loadProjects() async {
    final db = await DatabaseService.instance.database;
    final rows = await db.query('task_projects',
        orderBy: 'sort_order ASC, created_at ASC');
    return rows.map(TaskProject.fromMap).toList();
  }
}

final tasksHubProvider = AsyncNotifierProvider<TasksHubNotifier, TasksHubState>(
  TasksHubNotifier.new,
);
