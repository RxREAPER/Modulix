import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../providers/study_goals_provider.dart';
import '../../theme/app_theme.dart';
import '../animations/apple_pressable.dart';
import '../timer/goal_timer_launcher.dart';
import '../timer/study_goal_sheet.dart';

/// Displays the user's primary temporary Study Goal (no end date, no activity split)
/// with real recorded focus seconds derived strictly from SQLite TimeLogs.
class HomeStudyGoalModule extends ConsumerWidget {
  const HomeStudyGoalModule({super.key});

  String _formatDuration(int secs) {
    final h = secs ~/ 3600;
    final m = (secs % 3600) ~/ 60;
    if (h > 0) return '${h}h ${m}m';
    return '${m}m';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goal = ref.watch(primaryStudyGoalProvider);
    final totals = ref.watch(goalFocusSecondsProvider);
    final accent = AppTheme.accentPrimary;
    final ink = AppTheme.inkForeground;
    final muted = AppTheme.mutedText;

    if (goal == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: ApplePressable(
          onTap: () => StudyGoalSheet.show(context),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppTheme.cardWhite,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppTheme.borderLight,
                width: 1.0,
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.flag_outlined, color: accent, size: 20),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Set a temporary Study Goal',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      Text(
                        'Give Focus a direction without making tasks or deadlines',
                        style: TextStyle(fontSize: 11.5, color: muted),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.add_rounded, color: accent, size: 20),
              ],
            ),
          ),
        ),
      );
    }

    final recordedSecs = totals[goal.id] ?? 0;
    final targetSecs =
        goal.targetMinutes != null ? goal.targetMinutes! * 60 : null;
    final ratio = (targetSecs != null && targetSecs > 0)
        ? (recordedSecs / targetSecs).clamp(0.0, 1.0)
        : 0.0;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppTheme.cardWhite,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppTheme.borderLight, width: 1.0),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.flag_rounded, size: 15, color: accent),
                const SizedBox(width: 6),
                Text(
                  'CURRENT STUDY GOAL',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: muted,
                  ),
                ),
                const Spacer(),
                GestureDetector(
                  onTap: () => StudyGoalSheet.show(context, existing: goal),
                  child: Text(
                    'Edit',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: accent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        goal.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        targetSecs != null
                            ? '${_formatDuration(recordedSecs)} of ${_formatDuration(targetSecs)} recorded'
                            : '${_formatDuration(recordedSecs)} recorded · Open-ended',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 10),
                ApplePressable(
                  onTap: () => GoalTimerLauncher.launchGoal(context, ref, goal),
                  child: Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: accent,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.white,
                      size: 22,
                    ),
                  ),
                ),
              ],
            ),
            if (targetSecs != null) ...[
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 6,
                  backgroundColor: accent.withValues(alpha: 0.12),
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
