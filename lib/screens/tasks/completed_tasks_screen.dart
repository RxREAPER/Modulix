import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../models/task_item.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/feedback/modulix_toast.dart';

/// 7-day rolling window archive for completed tasks with smart categorization
/// and instant restore capability.
class CompletedTasksScreen extends ConsumerWidget {
  const CompletedTasksScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stateAsync = ref.watch(tasksHubProvider);
    final isDark = AppTheme.current.isDark;

    return Scaffold(
      backgroundColor: TasksTheme.background,
      appBar: AppBar(
        backgroundColor: TasksTheme.background,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        title: const Text(
          'Completed Tasks',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            color: TasksTheme.textPrimary,
          ),
        ),
      ),
      body: SafeArea(
        child: stateAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(color: TasksTheme.accent),
          ),
          error: (err, _) => Center(
            child: Text('Error: $err', style: const TextStyle(color: TasksTheme.textSecondary)),
          ),
          data: (state) {
            final todayList = state.todayCompletedLog;
            final yesterdayList = state.yesterdayCompletedTasks;
            final olderList = state.olderCompletedTasks;
            final totalCount = todayList.length + yesterdayList.length + olderList.length;

            if (totalCount == 0) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.task_alt_rounded,
                      size: 54,
                      color: isDark ? Colors.white24 : Colors.grey.shade300,
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'No completed tasks yet',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: TasksTheme.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Tasks completed over the past 7 days will appear here',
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
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.04)
                            : Colors.black.withValues(alpha: 0.03),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: isDark
                              ? Colors.white.withValues(alpha: 0.08)
                              : Colors.black.withValues(alpha: 0.06),
                          width: 0.75,
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: isDark ? Colors.white54 : AppTheme.mutedText,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              'Retained for 7 days. Tap any checkmark to restore the task to your active list.',
                              style: TextStyle(
                                fontSize: 12,
                                color: isDark ? Colors.white70 : const Color(0xFF475569),
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                if (todayList.isNotEmpty) ...[
                  _buildSectionHeader('TODAY (${todayList.length})'),
                  _buildTaskList(context, ref, todayList, state),
                ],

                if (yesterdayList.isNotEmpty) ...[
                  _buildSectionHeader('YESTERDAY (${yesterdayList.length})'),
                  _buildTaskList(context, ref, yesterdayList, state),
                ],

                if (olderList.isNotEmpty) ...[
                  _buildSectionHeader('PAST 7 DAYS (${olderList.length})'),
                  _buildTaskList(context, ref, olderList, state),
                ],

                const SliverToBoxAdapter(
                  child: SizedBox(height: 32),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 8),
        child: Text(
          title,
          style: TasksTheme.sectionLabel,
        ),
      ),
    );
  }

  Widget _buildTaskList(
    BuildContext context,
    WidgetRef ref,
    List<TaskItem> list,
    TasksHubState state,
  ) {
    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          final task = list[index];
          final project = task.projectId != null ? state.projectById(task.projectId!) : null;
          final isDark = AppTheme.current.isDark;

          String typeTag = 'task';
          if (task.moduleId != null && task.moduleId!.isNotEmpty) {
            typeTag = 'module';
          } else if (task.projectId != null && task.projectId!.isNotEmpty) {
            typeTag = 'custom';
          }

          final completedTimeStr = task.completedAt != null
              ? DateFormat('h:mm a').format(task.completedAt!)
              : null;

          return Container(
            margin: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B).withValues(alpha: 0.5) : Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color: isDark ? Colors.white.withValues(alpha: 0.06) : AppTheme.borderLight,
                width: 0.75,
              ),
            ),
            child: Row(
              children: [
                // Tap checkmark to restore
                GestureDetector(
                  onTap: () {
                    HapticFeedback.mediumImpact();
                    ref.read(tasksHubProvider.notifier).toggleComplete(task.id);
                    ModulixToast.show(
                      context,
                      title: 'Task Restored',
                      message: 'Restored "${task.title}" to active list',
                    );
                  },
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: const BoxDecoration(
                      color: Color(0xFF10B981),
                      shape: BoxShape.circle,
                    ),
                    child: const Center(
                      child: Icon(Icons.check_rounded, size: 14, color: Colors.white),
                    ),
                  ),
                ),
                const SizedBox(width: 12),

                // Title and source
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w500,
                          decoration: TextDecoration.lineThrough,
                          decorationColor: isDark ? Colors.white38 : Colors.grey.shade400,
                          color: isDark ? Colors.white60 : Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 4.5, vertical: 1.5),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? Colors.white.withValues(alpha: 0.08)
                                  : Colors.black.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              typeTag,
                              style: TextStyle(
                                fontSize: 9.5,
                                fontWeight: FontWeight.w600,
                                color: isDark ? Colors.white70 : Colors.black54,
                                letterSpacing: 0.3,
                              ),
                            ),
                          ),
                          if (project != null) ...[
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                project.displayName,
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: TasksTheme.textTertiary,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                          if (completedTimeStr != null) ...[
                            const SizedBox(width: 6),
                            Text(
                              completedTimeStr,
                              style: const TextStyle(
                                fontSize: 11,
                                color: TasksTheme.textTertiary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
        childCount: list.length,
      ),
    );
  }
}
