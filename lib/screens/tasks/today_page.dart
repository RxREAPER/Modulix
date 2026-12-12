import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/task_item.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../services/metrics_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/animations/apple_pressable.dart';
import '../../widgets/animations/filmic_metal_mesh_background.dart';
import '../../widgets/feedback/modulix_toast.dart';
import '../../widgets/tasks/task_row.dart';
import '../../widgets/tasks/tasks_quick_add_sheet.dart';
import '../../widgets/tasks/tasks_theme_wrapper.dart';
import '../../widgets/timer/task_timer_launcher.dart';

class TodayPage extends ConsumerStatefulWidget {
  const TodayPage({super.key});

  @override
  ConsumerState<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends ConsumerState<TodayPage> {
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

  void _showQuickAdd(int dayStartHour) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => TasksQuickAddSheet(
        initialDueDate: MetricsService.studyDayDate(dayStartHour),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tasksAsync = ref.watch(tasksHubProvider);
    final isDark = AppTheme.current.isDark;
    final dayStartHour =
        ref.read(appStateProvider).valueOrNull?.dayStartHour ?? 5;

    return TasksThemeWrapper(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: FilmicMetalMeshBackground(
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _buildHeader(context, isDark, dayStartHour),
                Expanded(
                  child: tasksAsync.when(
                    loading: () => Center(
                      child: CircularProgressIndicator(
                          color: AppTheme.accentPrimary),
                    ),
                    error: (err, _) => Center(
                      child: Text(
                        'Error: $err',
                        style: TextStyle(color: AppTheme.mutedText),
                      ),
                    ),
                    data: (state) {
                      final activeTasks = state.todayTasks;
                      final completedTasks = state.todayCompletedTasks;
                      final projectMap = {
                        for (final p in state.projects) p.id: p.displayName
                      };

                      if (activeTasks.isEmpty && completedTasks.isEmpty) {
                        return _buildEmptyState(isDark, dayStartHour);
                      }

                      return CustomScrollView(
                        physics: const BouncingScrollPhysics(),
                        slivers: [
                          if (activeTasks.isNotEmpty) ...[
                            _buildSectionHeader(
                                'ACTIVE TARGETS (${activeTasks.length})',
                                isDark),
                            SliverPadding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              sliver: SliverList(
                                delegate: SliverChildBuilderDelegate(
                                  (context, index) {
                                    final task = activeTasks[index];
                                    final isAnimating =
                                        _animatingTaskIds.contains(task.id);

                                    return TweenAnimationBuilder<double>(
                                      key: ValueKey(task.id),
                                      duration:
                                          const Duration(milliseconds: 260),
                                      tween: Tween<double>(
                                        begin: 0.0,
                                        end: isAnimating ? 1.0 : 0.0,
                                      ),
                                      builder: (context, value, child) {
                                        return Transform.translate(
                                          offset: Offset(
                                              value * 30.0, value * 15.0),
                                          child: Opacity(
                                            opacity: (1.0 - value * 0.6)
                                                .clamp(0.0, 1.0),
                                            child: child,
                                          ),
                                        );
                                      },
                                      child: _buildDismissibleTaskCard(
                                        task: isAnimating
                                            ? task.copyWith(isCompleted: true)
                                            : task,
                                        projectTitle: task.projectId != null
                                            ? projectMap[task.projectId]
                                            : null,
                                        isDark: isDark,
                                        onToggle: () => _handleToggle(task.id),
                                        onPlay: () => TaskTimerLauncher.launch(
                                            context, ref, task),
                                      ),
                                    );
                                  },
                                  childCount: activeTasks.length,
                                ),
                              ),
                            ),
                          ],
                          if (completedTasks.isNotEmpty) ...[
                            _buildSectionHeader(
                                'COMPLETED (${completedTasks.length})', isDark),
                            SliverPadding(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 16),
                              sliver: SliverList(
                                delegate: SliverChildBuilderDelegate(
                                  (context, index) {
                                    final task = completedTasks[index];
                                    return _buildDismissibleTaskCard(
                                      task: task,
                                      projectTitle: task.projectId != null
                                          ? projectMap[task.projectId]
                                          : null,
                                      isDark: isDark,
                                      onToggle: () => ref
                                          .read(tasksHubProvider.notifier)
                                          .toggleComplete(task.id),
                                    );
                                  },
                                  childCount: completedTasks.length,
                                ),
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
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context, bool isDark, int dayStartHour) {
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
                color:
                    isDark ? const Color(0xFFE2E8F0) : AppTheme.inkForeground,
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
                  "Today's Targets",
                  style: AppTheme.headingStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.3,
                    color: isDark ? Colors.white : AppTheme.inkForeground,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Daily focus & scheduled queues',
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    color:
                        isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                  ),
                ),
              ],
            ),
          ),
          ApplePressable(
            onTap: () => _showQuickAdd(dayStartHour),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: isDark
                    ? AppTheme.accentPrimary.withValues(alpha: 0.22)
                    : AppTheme.accentPrimary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(13),
                border: Border.all(
                  color: AppTheme.accentPrimary.withValues(alpha: 0.3),
                  width: 0.8,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.add_rounded,
                    size: 17,
                    color: AppTheme.accentPrimary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    'Add',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.accentPrimary,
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

  Widget _buildEmptyState(bool isDark, int dayStartHour) {
    return Center(
      child: Container(
        margin: const EdgeInsets.all(24),
        padding: const EdgeInsets.all(28),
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
              blurRadius: 14,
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
                      ? Colors.white.withValues(alpha: 0.08)
                      : AppTheme.borderLight,
                  width: 0.8,
                ),
              ),
              child: Icon(
                Icons.wb_sunny_outlined,
                size: 26,
                color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'All caught up for Today',
              style: AppTheme.headingStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                fontStyle: FontStyle.italic,
                color: isDark ? Colors.white : AppTheme.inkForeground,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'You have no tasks scheduled for today.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12.5,
                color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),
            ApplePressable(
              onTap: () => _showQuickAdd(dayStartHour),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: AppTheme.accentPrimary,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.add_rounded, size: 16, color: Colors.white),
                    SizedBox(width: 6),
                    Text(
                      'Plan a target',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, bool isDark) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 8),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.7,
            color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
          ),
        ),
      ),
    );
  }

  Widget _buildDismissibleTaskCard({
    required TaskItem task,
    required String? projectTitle,
    required bool isDark,
    required VoidCallback onToggle,
    VoidCallback? onPlay,
  }) {
    return Dismissible(
      key: ValueKey('task_dismiss_${task.id}'),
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
        margin: const EdgeInsets.only(bottom: 8),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        decoration: BoxDecoration(
          color: const Color(0xFFEF4444).withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Icon(
          Icons.delete_outline_rounded,
          size: 22,
          color: Color(0xFFEF4444),
        ),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(
          color: TasksTheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isDark
                ? Colors.white.withValues(alpha: 0.08)
                : AppTheme.borderLight,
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
        child: TaskRow(
          task: task,
          projectTitle: projectTitle,
          onToggle: onToggle,
          onPlay: onPlay,
          onTap: () => TasksQuickAddSheet.show(context, task: task),
        ),
      ),
    );
  }
}
