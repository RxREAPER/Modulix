import 'package:flutter/material.dart';
import '../../theme/tasks_theme.dart';

/// Unified wrapper ensuring Tasks Hub and Project screens inherit
/// the active Modulix theme, typography, and palette styling.
class TasksThemeWrapper extends StatelessWidget {
  final Widget child;

  const TasksThemeWrapper({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: TasksTheme.themeData,
      child: child,
    );
  }
}
