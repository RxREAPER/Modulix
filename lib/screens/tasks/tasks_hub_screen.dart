import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../models/task_item.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../services/metrics_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/errors/app_error_state_view.dart';
import '../../widgets/animations/apple_pressable.dart';
import '../../widgets/animations/filmic_metal_mesh_background.dart';
import '../../widgets/feedback/modulix_toast.dart';
import '../../widgets/tasks/tasks_quick_add_sheet.dart';
import '../../widgets/timer/task_timer_launcher.dart';

/// Redesigned Tasks Hub Screen featuring the Modulix stationery aesthetic,
/// segmented horizon pills (Today, Tomorrow, This Week, 7-Day Log),
/// rich squircle task cards, inline quick-add composer, and rolling archive.
class TasksHubScreen extends ConsumerStatefulWidget {
  const TasksHubScreen({super.key});

  @override
  ConsumerState<TasksHubScreen> createState() => _TasksHubScreenState();
}

class _TasksHubScreenState extends ConsumerState<TasksHubScreen> {
  // 0: Today, 1: Tomorrow, 2: This Week, 3: 7-Day Log
  int _selectedTab = 0;

  DateTime _targetDueDateForSelectedTab() {
    final now = MetricsService.studyDayDate(
      ref.read(tasksHubProvider).valueOrNull?.dayStartHour ?? 5,
    );
    switch (_selectedTab) {
      case 1:
        return now.add(const Duration(days: 1));
      case 2:
        return now.add(const Duration(days: 3));
      case 0:
      default:
        return now;
    }
  }

  void _openQuickAddModal() {
    HapticFeedback.lightImpact();
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => TasksQuickAddSheet(
        initialDueDate: _targetDueDateForSelectedTab(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final stateAsync = ref.watch(tasksHubProvider);
    final isDark = AppTheme.current.isDark;

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: FilmicMetalMeshBackground(
        child: SafeArea(
          bottom: false,
          child: stateAsync.when(
            loading: () => Center(
              child: CircularProgressIndicator(color: AppTheme.accentPrimary),
            ),
            error: (error, stackTrace) => Column(
              children: [
                _buildHeader(context, isDark),
                Expanded(
                  child: Center(
                    child: AppErrorStateView(
                      error: error,
                      stackTrace: stackTrace,
                      headline: 'Couldn’t load tasks',
                      onRetry: () => ref.invalidate(tasksHubProvider),
                      retryLabel: 'Try again',
                    ),
                  ),
                ),
              ],
            ),
            data: (state) {
              return Column(
                children: [
                  _buildHeader(context, isDark),
                  _buildHorizonPillBar(state, isDark),
                  Expanded(
                    child: _selectedTab == 3
                        ? _build7DayLogTab(state, isDark)
                        : _buildHorizonTasksTab(state, isDark),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isDark) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          ApplePressable(
            onTap: () {
              HapticFeedback.lightImpact();
              Navigator.of(context).maybePop();
            },
            child: Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : AppTheme.cardWhite,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.12)
                      : AppTheme.borderLight,
                  width: 0.8,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Icon(
                Icons.arrow_back_ios_new_rounded,
                size: 16,
                color: isDark ? const Color(0xFFE2E8F0) : AppTheme.inkForeground,
              ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Tasks',
                  style: AppTheme.headingStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: isDark ? Colors.white : AppTheme.inkForeground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Plan and review your tasks',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                  ),
                ),
              ],
            ),
          ),
          ApplePressable(
            onTap: _openQuickAddModal,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isDark
                    ? AppTheme.accentPrimary.withValues(alpha: 0.22)
                    : AppTheme.accentPrimary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.accentPrimary.withValues(alpha: 0.35),
                  width: 0.8,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.add_rounded,
                    size: 16,
                    color: isDark ? AppTheme.accentPrimary : AppTheme.inkForeground,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Add',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: isDark ? AppTheme.accentPrimary : AppTheme.inkForeground,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHorizonPillBar(TasksHubState state, bool isDark) {
    const labels = ['Today', 'Tomorrow', 'This week', 'Completed'];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
      child: Row(
        children: [
          PopupMenuButton<int>(
            tooltip: 'Choose task view',
            initialValue: _selectedTab,
            onSelected: (value) => setState(() => _selectedTab = value),
            itemBuilder: (context) => [
              for (var index = 0; index < 3; index++)
                PopupMenuItem(value: index, child: Text(labels[index])),
            ],
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(labels[_selectedTab], style: TasksTheme.headlineMedium),
                const SizedBox(width: 6),
                Icon(Icons.keyboard_arrow_down_rounded, color: TasksTheme.textSecondary),
              ],
            ),
          ),
          const Spacer(),
          TextButton.icon(
            onPressed: () => setState(() => _selectedTab = _selectedTab == 3 ? 0 : 3),
            icon: Icon(_selectedTab == 3 ? Icons.today_outlined : Icons.check_circle_outline, size: 18),
            label: Text(_selectedTab == 3 ? 'Today' : 'Completed (${state.completedPast7Days.length})'),
          ),
        ],
      ),
    );
  }

  Widget _buildHorizonTasksTab(TasksHubState state, bool isDark) {
    List<TaskItem> tasks;
    String horizonTitle;

    switch (_selectedTab) {
      case 1:
        tasks = state.tomorrowTasks;
        horizonTitle = 'Tomorrow';
        break;
      case 2:
        tasks = state.thisWeekTasks;
        horizonTitle = 'This Week';
        break;
      case 0:
      default:
        tasks = state.todayTasks;
        horizonTitle = 'Today';
        break;
    }

    final overdueTasks = _selectedTab == 0 ? state.overdueTasks : <TaskItem>[];

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        if (overdueTasks.isNotEmpty) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444).withValues(alpha: isDark ? 0.15 : 0.08),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: const Color(0xFFEF4444).withValues(alpha: 0.3),
                    width: 0.8,
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.warning_amber_rounded,
                      size: 18,
                      color: Color(0xFFEF4444),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${overdueTasks.length} overdue ${overdueTasks.length == 1 ? "task" : "tasks"} need attention',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFEF4444),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final task = overdueTasks[index];
                return _buildTaskCard(task, state, isDark, isOverdue: true);
              },
              childCount: overdueTasks.length,
            ),
          ),
        ],

        if (tasks.isEmpty && overdueTasks.isEmpty)
          SliverFillRemaining(
            hasScrollBody: false,
            child: _buildEmptyState(horizonTitle, isDark),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  final task = tasks[index];
                  return _buildTaskCard(task, state, isDark);
                },
                childCount: tasks.length,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildTaskCard(
    TaskItem task,
    TasksHubState state,
    bool isDark, {
    bool isOverdue = false,
  }) {
    final project = task.projectId != null ? state.projectById(task.projectId!) : null;

    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.endToStart,
      onDismissed: (_) {
        HapticFeedback.mediumImpact();
        final deletedTask = task;
        ref.read(tasksHubProvider.notifier).deleteTask(task.id);
        ModulixToast.show(
          context,
          message: 'Task removed',
          actionLabel: 'Undo',
          onAction: () {
            ref.read(tasksHubProvider.notifier).addTask(deletedTask);
          },
        );
      },
      background: Container(
        margin: const EdgeInsets.only(bottom: 8),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: const Color(0xFFEF4444).withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(
          Icons.delete_outline_rounded,
          color: Color(0xFFEF4444),
          size: 22,
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: TasksTheme.surface,
          borderRadius: BorderRadius.circular(TasksTheme.radiusCard),
          border: Border.all(
            color: isOverdue
                ? const Color(0xFFEF4444).withValues(alpha: 0.35)
                : (isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : AppTheme.borderLight),
            width: 0.8,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.20 : 0.03),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            // Checkbox squircle
            ApplePressable(
              onTap: () {
                HapticFeedback.lightImpact();
                ref.read(tasksHubProvider.notifier).toggleComplete(task.id);
              },
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: task.isCompleted
                        ? (isDark ? const Color(0xFF34D399) : const Color(0xFF059669))
                        : (isDark ? const Color(0xFF64748B) : const Color(0xFFCBD5E1)),
                    width: 1.6,
                  ),
                  color: task.isCompleted
                      ? (isDark ? const Color(0xFF34D399) : const Color(0xFF059669))
                      : Colors.transparent,
                ),
                child: task.isCompleted
                    ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                    : null,
              ),
            ),
            const SizedBox(width: 12),

            // Title & meta details
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => TasksQuickAddSheet.show(context, task: task),
                child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    task.title,
                    style: TextStyle(
                      fontFamily: 'Inter',
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: task.isCompleted
                          ? (isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8))
                          : (isDark ? Colors.white : AppTheme.inkForeground),
                      decoration: task.isCompleted ? TextDecoration.lineThrough : null,
                      decorationColor: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                      height: 1.25,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (project != null) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                          decoration: BoxDecoration(
                            color: isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : AppTheme.parchmentSurface,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.10)
                                  : AppTheme.borderLight,
                              width: 0.5,
                            ),
                          ),
                          child: Text(
                            project.name,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w500,
                              color: isDark ? const Color(0xFFCBD5E1) : AppTheme.inkForeground,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (task.estimatedMinutes != null && task.estimatedMinutes! > 0) ...[
                        Icon(
                          Icons.schedule_rounded,
                          size: 11,
                          color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${task.estimatedMinutes}m',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                          ),
                        ),
                        const SizedBox(width: 6),
                      ],
                      if (isOverdue) ...[
                        const Text(
                          'Overdue',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFFEF4444),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
                ),
              ),
            ),
            const SizedBox(width: 8),

            // Play focus launcher button
            ApplePressable(
              onTap: () => TaskTimerLauncher.launch(context, ref, task),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: isDark
                      ? AppTheme.accentPrimary.withValues(alpha: 0.22)
                      : AppTheme.accentPrimary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppTheme.accentPrimary.withValues(alpha: 0.3),
                    width: 0.8,
                  ),
                ),
                child: Icon(
                  Icons.play_arrow_rounded,
                  size: 19,
                  color: AppTheme.accentPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(String horizon, bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
          decoration: BoxDecoration(
            color: TasksTheme.surface,
            borderRadius: BorderRadius.circular(TasksTheme.radiusCard),
            border: Border.all(
              color: isDark
                  ? Colors.white.withValues(alpha: 0.08)
                  : AppTheme.borderLight,
              width: 0.8,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : AppTheme.parchmentSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.10)
                        : AppTheme.borderLight,
                    width: 0.8,
                  ),
                ),
                child: Icon(
                  Icons.check_circle_outline_rounded,
                  size: 28,
                  color: isDark ? const Color(0xFF34D399) : const Color(0xFF059669),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'All caught up for $horizon',
                style: AppTheme.headingStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: isDark ? Colors.white : AppTheme.inkForeground,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'No tasks due. Add a task to plan your study.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                ),
              ),
              const SizedBox(height: 18),
              ApplePressable(
                onTap: _openQuickAddModal,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.08)
                        : AppTheme.parchmentSurface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.12)
                          : AppTheme.borderLight,
                      width: 0.8,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.add_rounded,
                        size: 16,
                        color: AppTheme.accentPrimary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Add a task for ${horizon.toLowerCase()}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.inkForeground,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _build7DayLogTab(TasksHubState state, bool isDark) {
    final todayList = state.todayCompletedLog;
    final yesterdayList = state.yesterdayCompletedTasks;
    final olderList = state.olderCompletedTasks;
    final totalCount = todayList.length + yesterdayList.length + olderList.length;

    if (totalCount == 0) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 32),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
            decoration: BoxDecoration(
              color: TasksTheme.surface,
              borderRadius: BorderRadius.circular(TasksTheme.radiusCard),
              border: Border.all(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : AppTheme.borderLight,
                width: 0.8,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: isDark
                        ? Colors.white.withValues(alpha: 0.06)
                        : AppTheme.parchmentSurface,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: isDark
                          ? Colors.white.withValues(alpha: 0.10)
                          : AppTheme.borderLight,
                      width: 0.8,
                    ),
                  ),
                  child: Icon(
                    Icons.history_rounded,
                    size: 28,
                    color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'No completed tasks yet',
                  style: AppTheme.headingStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: isDark ? Colors.white : AppTheme.inkForeground,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  'Tasks completed over the past 7 days will be retained here before graduation.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.4,
                    color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.04)
                    : Colors.black.withValues(alpha: 0.03),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isDark
                      ? Colors.white.withValues(alpha: 0.06)
                      : AppTheme.borderLight,
                  width: 0.8,
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.verified_outlined,
                    size: 16,
                    color: Color(0xFF10B981),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Completed tasks are retained in this rolling 7-day log before permanent graduation.',
                      style: TextStyle(
                        fontSize: 11.5,
                        color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        if (todayList.isNotEmpty) ...[
          _buildLogSectionHeader('Completed Today', todayList.length, isDark),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => _buildCompletedCard(todayList[index], isDark),
                childCount: todayList.length,
              ),
            ),
          ),
        ],

        if (yesterdayList.isNotEmpty) ...[
          _buildLogSectionHeader('Completed Yesterday', yesterdayList.length, isDark),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => _buildCompletedCard(yesterdayList[index], isDark),
                childCount: yesterdayList.length,
              ),
            ),
          ),
        ],

        if (olderList.isNotEmpty) ...[
          _buildLogSectionHeader('Past 7 Days', olderList.length, isDark),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverList(
              delegate: SliverChildBuilderDelegate(
                (context, index) => _buildCompletedCard(olderList[index], isDark),
                childCount: olderList.length,
              ),
            ),
          ),
        ],

        const SliverToBoxAdapter(
          child: SizedBox(height: 32),
        ),
      ],
    );
  }

  Widget _buildLogSectionHeader(String title, int count, bool isDark) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              title.toUpperCase(),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
              ),
            ),
            Text(
              '$count',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCompletedCard(TaskItem task, bool isDark) {
    final completedDate = task.completedAt ?? task.updatedAt;
    final timeStr = DateFormat('h:mm a').format(completedDate);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        color: isDark
            ? const Color(0xFF1E293B).withValues(alpha: 0.4)
            : Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isDark
              ? Colors.white.withValues(alpha: 0.06)
              : AppTheme.borderLight,
          width: 0.8,
        ),
      ),
      child: Row(
        children: [
          // Green completed squircle
          Container(
            width: 24,
            height: 24,
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: const Color(0xFF10B981),
                width: 1.5,
              ),
            ),
            child: const Icon(
              Icons.check_rounded,
              size: 16,
              color: Color(0xFF10B981),
            ),
          ),
          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  task.title,
                  style: TextStyle(
                    fontFamily: 'Inter',
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    decoration: TextDecoration.lineThrough,
                    color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                    decorationColor: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Completed at $timeStr',
                  style: TextStyle(
                    fontSize: 11,
                    color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),

          // Restore Button
          ApplePressable(
            onTap: () {
              HapticFeedback.lightImpact();
              ref.read(tasksHubProvider.notifier).toggleComplete(task.id);
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: isDark
                    ? Colors.white.withValues(alpha: 0.08)
                    : const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                'Restore',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: isDark ? const Color(0xFFCBD5E1) : AppTheme.inkForeground,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
