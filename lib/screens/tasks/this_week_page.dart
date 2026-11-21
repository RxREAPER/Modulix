import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../services/metrics_service.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/feedback/modulix_toast.dart';
import '../../widgets/tasks/task_row.dart';
import '../../widgets/tasks/tasks_quick_add_sheet.dart';
import '../../widgets/tasks/tasks_theme_wrapper.dart';
import '../../widgets/timer/task_timer_launcher.dart';

class ThisWeekPage extends ConsumerStatefulWidget {
  const ThisWeekPage({super.key});

  @override
  ConsumerState<ThisWeekPage> createState() => _ThisWeekPageState();
}

class _ThisWeekPageState extends ConsumerState<ThisWeekPage> {
  final Set<String> _animatingTaskIds = {};

  Future<void> _handleToggle(String taskId) async {
    setState(() => _animatingTaskIds.add(taskId));
    await Future.delayed(const Duration(milliseconds: 280));
    if (mounted) {
      await ref.read(tasksHubProvider.notifier).toggleComplete(taskId);
      if (mounted) {
        setState(() => _animatingTaskIds.remove(taskId));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tasksAsync = ref.watch(tasksHubProvider);

    return TasksThemeWrapper(
      child: Scaffold(
        backgroundColor: TasksTheme.background,
        appBar: AppBar(
          title: const Text('This Week'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
        ),
        floatingActionButton: FloatingActionButton(
          backgroundColor: TasksTheme.accent,
          onPressed: () {
            final dayStartHour =
                ref.read(appStateProvider).valueOrNull?.dayStartHour ?? 5;
            showModalBottomSheet(
              context: context,
              isScrollControlled: true,
              backgroundColor: Colors.transparent,
              builder: (_) => TasksQuickAddSheet(
                initialDueDate: MetricsService.studyDayDate(dayStartHour)
                    .add(const Duration(days: 2)),
              ),
            );
          },
          child: const Icon(Icons.add_rounded, color: Colors.white, size: 26),
        ),
        body: tasksAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: TasksTheme.accent),
          ),
          error: (err, _) => Center(
            child: Text('Error: $err', style: const TextStyle(color: TasksTheme.textSecondary)),
          ),
          data: (state) {
            final activeTasks = state.thisWeekTasks;
            final completedTasks = state.thisWeekCompletedTasks;
            final projectMap = {for (final p in state.projects) p.id: p.name};

            if (activeTasks.isEmpty && completedTasks.isEmpty) {
              return const Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.calendar_month_outlined, size: 54, color: TasksTheme.textTertiary),
                    SizedBox(height: 12),
                    Text(
                      'No tasks scheduled for this week',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: TasksTheme.textSecondary,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Tap + to schedule an upcoming task',
                      style: TextStyle(
                        fontSize: 13,
                        color: TasksTheme.textTertiary,
                      ),
                    ),
                  ],
                ),
              );
            }

            return CustomScrollView(
              physics: const BouncingScrollPhysics(),
              slivers: [
                if (activeTasks.isNotEmpty)
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final task = activeTasks[index];
                        final isAnimating = _animatingTaskIds.contains(task.id);

                        return TweenAnimationBuilder<double>(
                          key: ValueKey(task.id),
                          duration: const Duration(milliseconds: 260),
                          tween: Tween<double>(
                            begin: 0.0,
                            end: isAnimating ? 1.0 : 0.0,
                          ),
                          builder: (context, value, child) {
                            return Transform.translate(
                              offset: Offset(value * 30.0, value * 15.0),
                              child: Opacity(
                                opacity: (1.0 - value * 0.6).clamp(0.0, 1.0),
                                child: child,
                              ),
                            );
                          },
                          child: Dismissible(
                            key: ValueKey('this_week_dismiss_${task.id}'),
                            direction: DismissDirection.endToStart,
                            onDismissed: (_) {
                              HapticFeedback.lightImpact();
                              final taskToDelete = task;
                              ref.read(tasksHubProvider.notifier).deleteTask(task.id);
                              ModulixToast.showUndo(
                                context,
                                message: 'Task removed',
                                onUndo: () {
                                  ref.read(tasksHubProvider.notifier).addTask(taskToDelete);
                                },
                              );
                            },
                            background: Container(
                              alignment: Alignment.centerRight,
                              padding: const EdgeInsets.only(right: 20),
                              decoration: BoxDecoration(
                                color: Colors.red.withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(Icons.delete_outline_rounded,
                                  size: 22, color: Colors.redAccent),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TaskRow(
                                  task: isAnimating
                                      ? task.copyWith(isCompleted: true)
                                      : task,
                                  projectTitle: task.projectId != null
                                      ? projectMap[task.projectId]
                                      : null,
                                  onToggle: () => _handleToggle(task.id),
                                  onPlay: () => TaskTimerLauncher.launch(context, ref, task),
                                ),
                                if (index < activeTasks.length - 1)
                                  Padding(
                                    padding: const EdgeInsets.only(left: 56),
                                    child: Container(height: 1, color: TasksTheme.divider),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                      childCount: activeTasks.length,
                    ),
                  ),

                if (completedTasks.isNotEmpty) ...[
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 24, 20, 8),
                      child: Row(
                        children: [
                          const Text(
                            'COMPLETED',
                            style: TasksTheme.sectionLabel,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '(${completedTasks.length})',
                            style: const TextStyle(
                              fontSize: 12,
                              color: TasksTheme.textTertiary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) {
                        final task = completedTasks[index];
                        return Dismissible(
                          key: ValueKey('this_week_completed_dismiss_${task.id}'),
                          direction: DismissDirection.endToStart,
                          onDismissed: (_) {
                            HapticFeedback.lightImpact();
                            final taskToDelete = task;
                            ref.read(tasksHubProvider.notifier).deleteTask(task.id);
                            ModulixToast.showUndo(
                              context,
                              message: 'Task removed',
                              onUndo: () {
                                ref.read(tasksHubProvider.notifier).addTask(taskToDelete);
                              },
                            );
                          },
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 20),
                            decoration: BoxDecoration(
                              color: Colors.red.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.delete_outline_rounded,
                                size: 22, color: Colors.redAccent),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TaskRow(
                                task: task,
                                projectTitle: task.projectId != null
                                    ? projectMap[task.projectId]
                                    : null,
                                onToggle: () => ref
                                    .read(tasksHubProvider.notifier)
                                    .toggleComplete(task.id),
                              ),
                              if (index < completedTasks.length - 1)
                                Padding(
                                  padding: const EdgeInsets.only(left: 56),
                                  child: Container(height: 1, color: TasksTheme.divider),
                                ),
                            ],
                          ),
                        );
                      },
                      childCount: completedTasks.length,
                    ),
                  ),
                ],

                const SliverToBoxAdapter(
                  child: SizedBox(height: 80),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
