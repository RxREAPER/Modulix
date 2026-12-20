import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/focus_analytics.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/personalization_provider.dart';
import '../../providers/study_goals_provider.dart';
import '../../providers/time_log_provider.dart';
import '../../theme/app_theme.dart';
import '../animations/apple_pressable.dart';
import '../timer/goal_timer_launcher.dart';

/// Style-aware Focus Stage hero — elevated studio launcher for Solo & Goal-First
/// and sleek compact action strip in other study styles.
class HomeFocusStageModule extends ConsumerWidget {
  final bool compact;

  const HomeFocusStageModule({super.key, this.compact = false});

  String _formatMins(int secs) {
    final h = secs ~/ 3600;
    final m = (secs % 3600) ~/ 60;
    if (h > 0) return '${h}h ${m}m';
    return '${m}m';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(experienceLayoutProvider);
    final logs = ref.watch(timeLogsProvider);
    final dayStartHour =
        ref.watch(appStateProvider.select((v) => v.valueOrNull?.dayStartHour)) ??
            5;
    final recent = ref.watch(recentSoloPresetsProvider);
    final todaySecs =
        FocusAnalytics.fromLogs(logs, dayStartHour).todaySeconds;
    final targetMins = layout.dailyFocusTargetMins;
    final targetSecs = targetMins != null ? targetMins * 60 : null;
    final ratio = (targetSecs != null && targetSecs > 0)
        ? (todaySecs / targetSecs).clamp(0.0, 1.0)
        : 0.0;
    final accent = AppTheme.accentPrimary;
    final ink = AppTheme.inkForeground;
    final muted = AppTheme.mutedText;
    final peak = layout.snapshot?.formattedPeakWindow;

    if (compact) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: ApplePressable(
          onTap: () => GoalTimerLauncher.launchSolo(context, ref),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            decoration: BoxDecoration(
              color: AppTheme.cardWhite,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: AppTheme.borderLight),
            ),
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: accent.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(Icons.play_arrow_rounded, color: accent, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Just study',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: ink,
                        ),
                      ),
                      Text(
                        targetMins != null
                            ? '${_formatMins(todaySecs)} of ${targetMins ~/ 60 > 0 ? '${targetMins ~/ 60}h${targetMins % 60 > 0 ? ' ${targetMins % 60}m' : ''}' : '${targetMins}m'} today'
                            : '${_formatMins(todaySecs)} studied today',
                        style: TextStyle(fontSize: 12, color: muted),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_rounded, color: accent, size: 18),
              ],
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              accent.withValues(alpha: 0.16),
              AppTheme.cardWhite,
            ],
          ),
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: accent.withValues(alpha: 0.28), width: 1.2),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'FOCUS STUDIO',
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.2,
                    color: accent,
                  ),
                ),
                const Spacer(),
                if (peak != null)
                  Text(
                    'Peak $peak',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: muted,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _formatMins(todaySecs),
                        style: AppTypography.metricValue(
                          fontSize: 34,
                          color: ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        targetMins != null
                            ? 'of ${targetMins ~/ 60 > 0 ? '${targetMins ~/ 60}h${targetMins % 60 > 0 ? ' ${targetMins % 60}m' : ''}' : '${targetMins}m'} daily target'
                            : 'studied today',
                        style: TextStyle(fontSize: 12.5, color: muted),
                      ),
                    ],
                  ),
                ),
                ApplePressable(
                  onTap: () => GoalTimerLauncher.launchSolo(context, ref),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 18, vertical: 13),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.play_arrow_rounded,
                            color: Colors.white, size: 20),
                        SizedBox(width: 6),
                        Text(
                          'Just study',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (targetSecs != null) ...[
              const SizedBox(height: 14),
              ClipRRect(
                borderRadius: BorderRadius.circular(99),
                child: LinearProgressIndicator(
                  value: ratio,
                  minHeight: 7,
                  backgroundColor: accent.withValues(alpha: 0.14),
                  valueColor: AlwaysStoppedAnimation<Color>(accent),
                ),
              ),
            ],
            if (recent.isNotEmpty) ...[
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final preset in recent) ...[
                      ActionChip(
                        label: Text(
                          preset.displayLabel,
                          style: TextStyle(fontSize: 11.5, color: ink),
                        ),
                        backgroundColor: AppTheme.cardWhite,
                        side: BorderSide(color: AppTheme.borderLight),
                        onPressed: () => GoalTimerLauncher.launchSolo(
                          context,
                          ref,
                          subjectId: preset.subjectId,
                          subjectName: preset.subjectName,
                          presetMins: preset.presetMins,
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
