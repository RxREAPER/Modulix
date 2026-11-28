import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/subjects_metadata.dart';
import '../../models/task_project.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../animations/apple_pressable.dart';

/// A shared project preview for the desk and the projects page.
class ProjectOverviewCard extends StatelessWidget {
  const ProjectOverviewCard({
    super.key,
    required this.project,
    required this.state,
    required this.onOpen,
    this.onFocus,
    this.compact = false,
  });

  final TaskProject project;
  final TasksHubState state;
  final VoidCallback onOpen;
  final VoidCallback? onFocus;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final pending = state.activeTasksForProject(project.id);
    final completed = state.completedTasksForProject(project.id);
    final total = pending.length + completed.length;
    final progress = total == 0 ? 0.0 : completed.length / total;
    final meta = project.subjectId == null ? null : subjectMeta(project.subjectId!);
    final hex = project.colorHex.replaceFirst('#', '');
    final parsed = int.tryParse(hex, radix: 16);
    final color = meta?.accent ??
        (parsed == null || (hex.length != 6 && hex.length != 8)
            ? AppTheme.accentPrimary
            : Color(hex.length == 6 ? 0xFF000000 | parsed : parsed));
    final isDark = AppTheme.current.isDark;

    return Padding(
      padding: EdgeInsets.only(bottom: compact ? 8 : 12),
      child: Material(
        color: compact ? AppTheme.parchmentSurface : TasksTheme.surface,
        borderRadius: BorderRadius.circular(compact ? 16 : TasksTheme.radiusCard),
        child: InkWell(
          onTap: onOpen,
          borderRadius: BorderRadius.circular(compact ? 16 : TasksTheme.radiusCard),
          child: Container(
            padding: EdgeInsets.all(compact ? 14 : 18),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(compact ? 16 : TasksTheme.radiusCard),
              border: Border.all(color: TasksTheme.border, width: 0.8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: isDark ? 0.18 : 0.10),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(meta?.icon ?? Icons.folder_outlined, color: color, size: 19),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(project.displayName,
                              style: TextStyle(fontSize: compact ? 14 : 16, fontWeight: FontWeight.w700, color: TasksTheme.textPrimary)),
                          const SizedBox(height: 3),
                          Text(
                            project.isModuleBased ? 'Library project' : 'Personal project',
                            style: TextStyle(fontSize: 11, color: TasksTheme.textSecondary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Icon(Icons.arrow_forward_ios_rounded, size: 14, color: TasksTheme.textSecondary),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        total == 0
                            ? 'Ready for your first task'
                            : '${completed.length} of $total ${total == 1 ? 'task' : 'tasks'} done',
                        style: TextStyle(fontSize: 12, color: TasksTheme.textSecondary),
                      ),
                    ),
                    Text('${(progress * 100).round()}%',
                        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
                  ],
                ),
                const SizedBox(height: 7),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 4,
                    backgroundColor: color.withValues(alpha: 0.13),
                    color: color,
                  ),
                ),
                if (!compact && pending.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Next: ${pending.first.title}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: TasksTheme.textPrimary),
                  ),
                ],
                if (project.deadline != null || (onFocus != null && pending.isNotEmpty)) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          project.deadline != null
                              ? 'Due ${DateFormat('d MMM yyyy').format(project.deadline!)}'
                              : 'No deadline',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(fontSize: 12, color: TasksTheme.textSecondary),
                        ),
                      ),
                      if (onFocus != null && pending.isNotEmpty) ...[
                        const SizedBox(width: 8),
                        ApplePressable(
                          onTap: onFocus,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                            child: Text('Focus', style: TextStyle(color: color, fontWeight: FontWeight.w700, fontSize: 12)),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
