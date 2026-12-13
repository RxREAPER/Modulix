import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'focus_session_history_page.dart';
import 'project_insights_page.dart';
import 'task_analytics_detail_page.dart';

/// Shared navigation helpers for Progress, Projects, Tasks, and Focus views.
/// Uses GoRouter when available and falls back to [Navigator] for isolated widget tests.
class AnalyticsNavigation {
  AnalyticsNavigation._();

  static Future<void> openProjectInsights(
      BuildContext context, String projectId) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      return router.push('/analytics/project/${Uri.encodeComponent(projectId)}');
    }
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => ProjectInsightsPage(projectId: projectId),
      ),
    );
  }

  static Future<void> openTaskDetails(BuildContext context, String taskId) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      return router.push('/analytics/task/${Uri.encodeComponent(taskId)}');
    }
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => TaskAnalyticsDetailPage(taskId: taskId),
      ),
    );
  }

  static Future<void> openFocusHistory(
    BuildContext context, {
    String? projectId,
    String? taskId,
  }) {
    final params = <String, String>{
      if (projectId != null && projectId.isNotEmpty) 'projectId': projectId,
      if (taskId != null && taskId.isNotEmpty) 'taskId': taskId,
    };
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      final uri = Uri(
        path: '/analytics/focus-history',
        queryParameters: params.isEmpty ? null : params,
      );
      return router.push(uri.toString());
    }
    return Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => FocusSessionHistoryPage(
          key: ValueKey('history-${projectId ?? ''}-${taskId ?? ''}'),
          initialProjectId: projectId,
          initialTaskId: taskId,
        ),
      ),
    );
  }

  static Future<void> openProjectWorkspace(
      BuildContext context, String projectId) {
    final router = GoRouter.maybeOf(context);
    if (router != null) {
      return router.push('/tasks/project/${Uri.encodeComponent(projectId)}');
    }
    return Future.value();
  }
}
