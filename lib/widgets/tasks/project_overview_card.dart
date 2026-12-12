import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../models/task_project.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../curriculum/subject_sketch_icon.dart';

/// The project identity and progress shared by Home, Projects and project detail.
class ProjectOverviewCard extends StatelessWidget {
  const ProjectOverviewCard({
    super.key,
    required this.project,
    required this.state,
    this.onOpen,
    this.accent,
    this.embedded = false,
    this.showPace = false,
  });

  final TaskProject project;
  final TasksHubState state;
  final VoidCallback? onOpen;
  final Color? accent;
  final bool embedded;
  final bool showPace;

  // Assign colors in creation order so reordering the cards preserves their accents.
  static Map<String, Color> accentsFor(List<TaskProject> projects) {
    const palette = [
      Color(0xFF2679A6),
      Color(0xFF99528B),
      Color(0xFF27806B),
      Color(0xFFB45E30),
      Color(0xFF695FC2),
      Color(0xFF9C4557),
      Color(0xFF627C38),
      Color(0xFF976A20),
    ];
    final ordered = [...projects]..sort((first, second) {
        final date = first.createdAt.compareTo(second.createdAt);
        return date == 0 ? first.id.compareTo(second.id) : date;
      });
    final used = <Color>{};
    final accents = <String, Color>{};
    for (final project in ordered) {
      final hex = project.colorHex.replaceFirst('#', '');
      final rgb = hex.length == 6 ? int.tryParse(hex, radix: 16) : null;
      final preferred =
          rgb == null || rgb == 0x6b7280 ? null : Color(0xff000000 | rgb);
      var index = project.id.codeUnits
          .fold(0, (hash, unit) => (31 * hash + unit) % palette.length);
      final initial = index;
      while (used.contains(palette[index])) {
        index = (index + 1) % palette.length;
        if (index == initial) break;
      }
      final accent = preferred != null && !used.contains(preferred)
          ? preferred
          : palette[index];
      used.add(accent);
      accents[project.id] = accent;
    }
    return accents;
  }

  @override
  Widget build(BuildContext context) {
    final color = accent ??
        accentsFor([
          ...state.activeProjects,
          if (project.isArchived) project,
        ])[project.id] ??
        AppTheme.accentPrimary;
    final surface = TasksTheme.surface;
    final title = project.displayName;
    final subject = project.subjectName?.trim();
    final initials = title
        .split(RegExp(r'\s+'))
        .take(2)
        .map((word) => word.characters.first.toUpperCase())
        .join();
    final subjectId = project.subjectId;
    final completed = state.completedTasksForProject(project.id).length;
    final total = completed + state.activeTasksForProject(project.id).length;
    final metadata = [
      if (total > 0) '$completed of $total complete',
      if (project.deadline case final deadline?)
        'Due ${DateFormat.MMMd().format(deadline)}',
      if (showPace && project.isModuleBased)
        '${project.perDayModules ?? 2} modules/day',
    ];
    final text = Theme.of(context).textTheme;

    final header = Ink(
      decoration: BoxDecoration(
        border: BorderDirectional(start: BorderSide(color: color, width: 4)),
        gradient: LinearGradient(
          begin: AlignmentDirectional.topEnd,
          end: AlignmentDirectional.bottomStart,
          colors: [
            Color.alphaBlend(color.withValues(alpha: .14), surface),
            surface
          ],
        ),
      ),
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(19, 16, 14, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(title,
                            style: text.titleLarge?.copyWith(
                              color: AppTheme.inkForeground,
                              fontWeight: FontWeight.w700,
                              fontSize: embedded ? 21 : 23,
                              letterSpacing: -.35,
                              height: 1.2,
                            )),
                        if (subject != null &&
                            subject.isNotEmpty &&
                            subject != title) ...[
                          const SizedBox(height: 4),
                          Text(subject, style: TasksTheme.bodySmall),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  ExcludeSemantics(
                    child: Stack(
                      alignment: Alignment.bottomRight,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: color.withValues(alpha: .13),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: subjectId == null || subjectId == 'general'
                              ? Icon(Icons.folder_open_rounded,
                                  color: color, size: 24)
                              : SubjectSketchIcon(
                                  subjectId: subjectId, size: 32),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 5, vertical: 2),
                          decoration: BoxDecoration(
                            color: color,
                            borderRadius: const BorderRadius.only(
                              topLeft: Radius.circular(7),
                              bottomRight: Radius.circular(10),
                            ),
                          ),
                          child: Text(initials,
                              style: TextStyle(
                                color: color.computeLuminance() > .179
                                    ? Colors.black
                                    : Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              )),
                        ),
                      ],
                    ),
                  ),
                  if (onOpen != null) ...[
                    const SizedBox(width: 4),
                    Icon(Icons.chevron_right_rounded,
                        color: AppTheme.mutedText, size: 18),
                  ],
                ],
              ),
              if (metadata.isNotEmpty) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 14,
                  runSpacing: 4,
                  children: [
                    for (final item in metadata)
                      Text(item, style: TasksTheme.bodySmall),
                  ],
                ),
              ],
              if (total > 0) ...[
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: completed / total,
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(4),
                  color: color,
                  backgroundColor: color.withValues(alpha: .13),
                  semanticsLabel: 'Project progress',
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (embedded) return header;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(22),
          side: BorderSide(color: TasksTheme.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: header,
      ),
    );
  }
}
