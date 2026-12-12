import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../models/task_item.dart';
import '../../providers/syllabus_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../theme/app_theme.dart';

/// A linked lecture uses its edition's curriculum metadata, not task estimates.
class ModuleTaskRow extends ConsumerWidget {
  final TaskItem task;
  final String? projectTitle;
  final VoidCallback onToggle;
  final VoidCallback? onPlay;

  const ModuleTaskRow({
    super.key,
    required this.task,
    this.projectTitle,
    required this.onToggle,
    this.onPlay,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editionTags =
        task.tags.where((tag) => tag.startsWith('modulix:edition:'));
    final edition = editionTags.isEmpty
        ? null
        : editionTags.first.substring('modulix:edition:'.length);
    final video = ref
        .watch(moduleVideoProvider((edition: edition, id: task.moduleId!)))
        .valueOrNull;
    final accent = AppTheme.accentPrimary;
    final dayStartHour =
        ref.watch(tasksHubProvider).valueOrNull?.dayStartHour ?? 5;
    final dateLabel = task.dueDate == null || task.isCompleted
        ? null
        : task.isDueToday(dayStartHour)
            ? 'Today'
            : task.isOverdue(dayStartHour)
                ? 'Overdue'
                : task.isDueTomorrow(dayStartHour)
                    ? 'Tomorrow'
                    : DateFormat.MMMd().format(task.dueDate!);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          Checkbox(
            value: task.isCompleted,
            onChanged: (_) => onToggle(),
            semanticLabel: task.isCompleted
                ? 'Reopen ${task.title}'
                : 'Complete ${task.title}',
            visualDensity: VisualDensity.compact,
          ),
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: .12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: video == null
                ? Icon(Icons.play_lesson_outlined, color: accent, size: 20)
                : Text('${video.assignedNumber ?? video.serialNumber}',
                    style:
                        TextStyle(color: accent, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(task.title,
                    style: TextStyle(
                      color: AppTheme.inkForeground,
                      fontWeight: FontWeight.w600,
                      decoration:
                          task.isCompleted ? TextDecoration.lineThrough : null,
                    )),
                const SizedBox(height: 3),
                Wrap(spacing: 8, runSpacing: 2, children: [
                  if (projectTitle != null && projectTitle!.isNotEmpty)
                    Text(projectTitle!,
                        style:
                            TextStyle(color: AppTheme.mutedText, fontSize: 12)),
                  if (dateLabel != null)
                    Text(dateLabel,
                        style:
                            TextStyle(color: AppTheme.mutedText, fontSize: 12)),
                  if (video != null && video.durationLabel.isNotEmpty)
                    Text(video.durationLabel,
                        style:
                            TextStyle(color: AppTheme.mutedText, fontSize: 12)),
                ]),
              ],
            ),
          ),
          if (onPlay != null && !task.isCompleted)
            IconButton(
              onPressed: onPlay,
              tooltip: 'Focus on ${task.title}',
              icon: Icon(Icons.play_circle_outline_rounded, color: accent),
            ),
        ],
      ),
    );
  }
}
