import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/subjects_metadata.dart';
import '../../models/task_project.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../curriculum/subject_sketch_icon.dart';

/// A quiet, tap-to-open project summary for the desk and projects page.
class ProjectOverviewCard extends StatelessWidget {
  const ProjectOverviewCard({
    super.key,
    required this.project,
    required this.state,
    required this.onOpen,
    this.compact = false,
  });

  final TaskProject project;
  final TasksHubState state;
  final VoidCallback onOpen;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final pending = state.activeTasksForProject(project.id);
    final completed = state.completedTasksForProject(project.id);
    final total = pending.length + completed.length;
    final progress = total == 0 ? 0.0 : completed.length / total;
    final subjectId = project.subjectId;
    final color = subjectId == null || subjectId == 'general'
        ? AppTheme.accentPrimary
        : subjectMeta(subjectId).accent;

    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 0 : 12),
      child: Material(
        color: compact ? Colors.transparent : TasksTheme.surface,
        borderRadius: BorderRadius.circular(TasksTheme.radiusCard),
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(TasksTheme.radiusCard),
          child: Container(
            padding: EdgeInsets.symmetric(
                horizontal: compact ? 0 : 18, vertical: compact ? 12 : 18),
            decoration: compact
                ? null
                : BoxDecoration(
                    borderRadius: BorderRadius.circular(TasksTheme.radiusCard),
                    border: Border.all(color: TasksTheme.border, width: 0.8),
                  ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                SizedBox(
                  width: compact ? 34 : 42,
                  height: compact ? 34 : 42,
                  child: Center(
                      child: subjectId == null || subjectId == 'general'
                          ? Icon(Icons.menu_book_rounded,
                              color: color, size: 23)
                          : SubjectSketchIcon(
                              subjectId: subjectId, size: compact ? 28 : 34)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (project.subjectName?.trim().isNotEmpty == true) ...[
                        Text(project.subjectName!.trim(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TasksTheme.bodySmall),
                        const SizedBox(height: 4),
                      ],
                      Text(project.displayName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.headingStyle(
                              fontSize: compact ? 18 : 21,
                              fontWeight: FontWeight.w600,
                              height: 1.1)),
                      const SizedBox(height: 7),
                      Text(
                        '${total == 0 ? 'No tasks yet' : '${completed.length} of $total done · ${(progress * 100).round()}%'}${project.deadline == null ? '' : ' · Due ${DateFormat('d MMM').format(project.deadline!)}'}',
                        style: TasksTheme.bodySmall,
                      ),
                      const SizedBox(height: 9),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 3,
                            backgroundColor: color.withValues(alpha: 0.14),
                            color: color),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
