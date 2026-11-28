import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/tasks_hub_provider.dart';
import '../../providers/app_state_provider.dart';
import '../../services/metrics_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/tasks/project_overview_card.dart';

/// Project progress is calculated from the same tasks shown in Projects.
class ProjectsAnalyticsPage extends ConsumerWidget {
  const ProjectsAnalyticsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appThemeDataProvider);
    final projects = ref.watch(tasksHubProvider);
    return Scaffold(
      backgroundColor: AppTheme.paperBackground,
      appBar: AppBar(
        backgroundColor: AppTheme.paperBackground,
        title: Text('Project progress', style: TasksTheme.headlineLarge),
      ),
      body: projects.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (error, _) =>
            Center(child: Text('Could not load projects: $error')),
        data: (state) {
          final active = state.activeProjects;
          final activeIds = active.map((p) => p.id).toSet();
          final tasks = state.tasks
              .where((t) => activeIds.contains(t.projectId))
              .toList();
          final done = tasks.where((t) => t.isCompleted).length;
          final overdue = tasks
              .where((t) => !t.isCompleted && t.isOverdue(state.dayStartHour))
              .length;
          final start = MetricsService.studyDayStart(state.dayStartHour)
              .subtract(const Duration(days: 6));
          final recent = tasks
              .where((t) =>
                  t.isCompleted &&
                  !(t.completedAt ?? t.updatedAt).isBefore(start))
              .length;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 36),
            children: [
              Text('Your projects', style: TasksTheme.headlineMedium),
              const SizedBox(height: 8),
              Text(
                  '${active.length} active · $done of ${tasks.length} tasks complete',
                  style: TasksTheme.bodySmall),
              const SizedBox(height: 6),
              Text('$recent completed in the last 7 days · $overdue overdue',
                  style: TasksTheme.bodySmall),
              const SizedBox(height: 20),
              if (active.isEmpty)
                Text('Create a project to track your progress here.',
                    style: TasksTheme.bodyMedium)
              else
                for (final project in active)
                  ProjectOverviewCard(
                    project: project,
                    state: state,
                    onOpen: () => context.push(project.isModuleBased
                        ? '/tasks/project/${project.id}'
                        : '/projects/custom/${project.id}'),
                  ),
              const SizedBox(height: 8),
              TextButton(
                  onPressed: () => context.push('/projects'),
                  child: const Text('Open projects')),
            ],
          );
        },
      ),
    );
  }
}
