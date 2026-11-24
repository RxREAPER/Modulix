import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../models/task_item.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../animations/apple_pressable.dart';

/// A single task row — minimalist checkbox squircle, title, optional meta.
/// Complies with authentic Modulix styling and palette tokens.
class TaskRow extends StatelessWidget {
  final TaskItem task;
  final String? projectTitle;
  final VoidCallback? onToggle;
  final VoidCallback? onTap;
  final VoidCallback? onPlay;

  const TaskRow({
    super.key,
    required this.task,
    this.projectTitle,
    this.onToggle,
    this.onTap,
    this.onPlay,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final hasProject = projectTitle != null && projectTitle!.trim().isNotEmpty;
    final hasDuration = task.estimatedMinutes != null && task.estimatedMinutes! > 0;
    final subtitle = hasProject && hasDuration
        ? '$projectTitle · ${task.estimatedMinutes}m'
        : hasProject
            ? projectTitle!
            : hasDuration
                ? '${task.estimatedMinutes}m'
                : null;

    final completedGreen = isDark ? const Color(0xFF34D399) : const Color(0xFF059669);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        splashColor: AppTheme.accentPrimary.withValues(alpha: 0.06),
        highlightColor: isDark
            ? Colors.white.withValues(alpha: 0.04)
            : Colors.black.withValues(alpha: 0.02),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: TasksTheme.pagePadding,
            vertical: 12,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              ApplePressable(
                onTap: () {
                  HapticFeedback.lightImpact();
                  onToggle?.call();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(7),
                    color: task.isCompleted
                        ? completedGreen
                        : Colors.transparent,
                    border: Border.all(
                      color: task.isCompleted
                          ? completedGreen
                          : _priorityBorderColor(task.priority, isDark),
                      width: 1.6,
                    ),
                  ),
                  child: task.isCompleted
                      ? const Icon(
                          Icons.check_rounded,
                          color: Colors.white,
                          size: 14,
                        )
                      : null,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      task.title,
                      style: TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w500,
                        color: task.isCompleted
                            ? (isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8))
                            : (isDark ? Colors.white : AppTheme.inkForeground),
                        decoration: task.isCompleted
                            ? TextDecoration.lineThrough
                            : TextDecoration.none,
                        decorationColor: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                        height: 1.35,
                      ),
                    ),
                    if (subtitle != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                          ),
                        ),
                      ),
                    if (task.subTasks.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text(
                          '${task.completedSubTasks}/${task.subTasks.length}',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (onPlay != null && !task.isCompleted)
                ApplePressable(
                  onTap: () {
                    HapticFeedback.lightImpact();
                    onPlay?.call();
                  },
                  child: Container(
                    width: 32,
                    height: 32,
                    margin: const EdgeInsets.only(left: 8),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(9),
                      color: isDark
                          ? AppTheme.accentPrimary.withValues(alpha: 0.22)
                          : AppTheme.accentPrimary.withValues(alpha: 0.12),
                      border: Border.all(
                        color: AppTheme.accentPrimary.withValues(alpha: 0.3),
                        width: 0.8,
                      ),
                    ),
                    child: Icon(
                      Icons.play_arrow_rounded,
                      size: 18,
                      color: AppTheme.accentPrimary,
                    ),
                  ),
                ),
              if (onTap != null)
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: Icon(
                    Icons.chevron_right_rounded,
                    size: 16,
                    color: isDark ? const Color(0xFF64748B) : AppTheme.mutedText,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  static Color _priorityBorderColor(TaskItemPriority p, bool isDark) => switch (p) {
        TaskItemPriority.p1urgent => TasksTheme.priorityP1,
        TaskItemPriority.p2high => TasksTheme.priorityP2,
        TaskItemPriority.p3medium => TasksTheme.priorityP3,
        TaskItemPriority.p4low => isDark
            ? Colors.white.withValues(alpha: 0.2)
            : const Color(0xFFCBD5E1),
      };
}
