import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';

/// A row in the Tasks Hub index (Today / Tomorrow / This Week / Project).
/// Complies with authentic Modulix styling and palette tokens.
class TasksBucketRow extends StatelessWidget {
  final Widget icon;
  final String label;
  final double estimatedHours;
  final int taskCount;
  final VoidCallback onTap;
  final bool showDivider;

  const TasksBucketRow({
    super.key,
    required this.icon,
    required this.label,
    this.estimatedHours = 0.0,
    required this.taskCount,
    required this.onTap,
    this.showDivider = true,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final hoursStr = estimatedHours > 0
        ? '${estimatedHours.toStringAsFixed(1).replaceAll('.0', '')}h'
        : '';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () {
              HapticFeedback.selectionClick();
              onTap();
            },
            splashColor: AppTheme.accentPrimary.withValues(alpha: 0.06),
            highlightColor: isDark
                ? Colors.white.withValues(alpha: 0.04)
                : Colors.black.withValues(alpha: 0.02),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: TasksTheme.pagePadding,
                vertical: 14,
              ),
              child: Row(
                children: [
                  SizedBox(width: 26, height: 26, child: icon),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: isDark ? Colors.white : AppTheme.inkForeground,
                        height: 1.3,
                      ),
                    ),
                  ),
                  if (hoursStr.isNotEmpty) ...[
                    Text(
                      hoursStr,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: isDark ? const Color(0xFF94A3B8) : AppTheme.mutedText,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  if (taskCount > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                      decoration: BoxDecoration(
                        color: isDark
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.black.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '$taskCount',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: isDark ? Colors.white70 : AppTheme.inkForeground,
                        ),
                      ),
                    )
                  else
                    Text(
                      '0',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: isDark ? const Color(0xFF64748B) : AppTheme.mutedText,
                      ),
                    ),
                  const SizedBox(width: 6),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 18,
                    color: isDark ? const Color(0xFF64748B) : AppTheme.mutedText,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (showDivider)
          Padding(
            padding: const EdgeInsets.only(left: TasksTheme.pagePadding + 40),
            child: Container(
              height: 0.75,
              color: isDark ? Colors.white.withValues(alpha: 0.08) : AppTheme.borderLight,
            ),
          ),
      ],
    );
  }
}
