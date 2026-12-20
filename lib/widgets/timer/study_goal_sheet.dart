import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../models/focus_analytics.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/focus_timer_provider.dart';
import '../../providers/personalization_provider.dart';
import '../../providers/time_log_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/modulix_theme.dart';
import '../animations/apple_pressable.dart';
import 'goal_target_dial.dart';

/// Title-free Daily Study Goal sheet powered by [GoalTargetDial].
/// Sets the user's overall designated daily study time across every project,
/// task, solo session, and syllabus item recorded in Modulix.
class StudyGoalSheet extends ConsumerStatefulWidget {
  const StudyGoalSheet({super.key});

  static Future<int?> show(BuildContext context) {
    return showModalBottomSheet<int?>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const StudyGoalSheet(),
    );
  }

  @override
  ConsumerState<StudyGoalSheet> createState() => _StudyGoalSheetState();
}

class _StudyGoalSheetState extends ConsumerState<StudyGoalSheet> {
  int? _targetMinutes;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _targetMinutes =
        ref.read(personalizationProvider).valueOrNull?.dailyFocusTargetMins;
  }

  String _formatSecs(int secs) {
    final h = secs ~/ 3600;
    final m = (secs % 3600) ~/ 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    return '${m}m';
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    HapticFeedback.mediumImpact();
    try {
      await ref
          .read(personalizationProvider.notifier)
          .setDailyFocusTargetMins(_targetMinutes);
      if (mounted) Navigator.pop(context, _targetMinutes);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = context.modulixTheme;
    final accent = AppTheme.accentPrimary;
    final logs = ref.watch(timeLogsProvider);
    final dayStartHour =
        ref.watch(appStateProvider.select((v) => v.valueOrNull?.dayStartHour)) ??
            5;
    final liveFocusSecs = ref.watch(focusTimerProvider
        .select((s) => s.sessionActive ? s.focusSecondsElapsed : 0));
    final recordedTodaySecs =
        FocusAnalytics.fromLogs(logs, dayStartHour).todaySeconds +
            liveFocusSecs;
    final existingTarget =
        ref.watch(personalizationProvider).valueOrNull?.dailyFocusTargetMins;
    final maxHeight = MediaQuery.sizeOf(context).height * 0.90;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: maxHeight),
      child: Container(
        decoration: BoxDecoration(
          color: theme.scaffoldBackground,
          gradient: RadialGradient(
            center: const Alignment(0.75, -0.95),
            radius: 1.3,
            colors: [
              accent.withValues(alpha: theme.isDark ? 0.16 : 0.10),
              theme.scaffoldBackground,
            ],
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
          border: Border(
            top: BorderSide(color: accent.withValues(alpha: 0.28), width: 1.2),
          ),
        ),
        child: SafeArea(
          top: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle & Header
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 10, 12, 8),
                child: Column(
                  children: [
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: theme.borderSubtle,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Container(
                          width: 42,
                          height: 42,
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: accent.withValues(alpha: 0.34),
                            ),
                          ),
                          child: Icon(
                            Icons.track_changes_rounded,
                            size: 21,
                            color: accent,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Daily Study Goal',
                                style: AppTheme.headingStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
                                  color: theme.inkForeground,
                                ),
                              ),
                              const SizedBox(height: 1),
                              Text(
                                'Counts all time recorded across projects, tasks & focus.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: theme.mutedText,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: Icon(
                            Icons.close_rounded,
                            color: theme.mutedText,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              Flexible(
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(18, 6, 18, 12),
                  child: Column(
                    children: [
                      // Today's Total Context Strip
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        decoration: BoxDecoration(
                          color: theme.cardBackground,
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: theme.borderSubtle),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: accent,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                'Recorded today across everything',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: theme.mutedText,
                                ),
                              ),
                            ),
                            Text(
                              _formatSecs(recordedTodaySecs),
                              style: TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: theme.inkForeground,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),

                      // Precision 270° Radial Target Time Dial
                      GoalTargetDial(
                        targetMinutes: _targetMinutes,
                        accent: accent,
                        onChanged: (mins) =>
                            setState(() => _targetMinutes = mins),
                      ),
                    ],
                  ),
                ),
              ),

              // Pinned Bottom CTA
              Container(
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                decoration: BoxDecoration(
                  color: theme.scaffoldBackground.withValues(alpha: 0.95),
                  border: Border(
                    top: BorderSide(
                      color: theme.borderSubtle.withValues(alpha: 0.7),
                    ),
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ApplePressable(
                      onTap: _saving ? null : _save,
                      pressedScale: 0.97,
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 240),
                        width: double.infinity,
                        height: 54,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              accent,
                              Color.lerp(accent, const Color(0xFF0F172A), 0.16)!,
                            ],
                          ),
                          borderRadius: BorderRadius.circular(18),
                          boxShadow: [
                            BoxShadow(
                              color: accent.withValues(alpha: 0.30),
                              blurRadius: 16,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: _saving
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2.2,
                                  color: Colors.white,
                                ),
                              )
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    _targetMinutes == null
                                        ? Icons.all_inclusive_rounded
                                        : Icons.bolt_rounded,
                                    size: 19,
                                    color: Colors.white,
                                  ),
                                  const SizedBox(width: 7),
                                  Flexible(
                                    child: Text(
                                      _targetMinutes == null
                                          ? 'Keep Open-Ended'
                                          : 'Set Daily Goal',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                      ),
                    ),
                    if (existingTarget != null) ...[
                      const SizedBox(height: 4),
                      TextButton(
                        onPressed: _saving
                            ? null
                            : () async {
                                HapticFeedback.lightImpact();
                                setState(() => _targetMinutes = null);
                                await _save();
                              },
                        child: Text(
                          'Clear daily goal',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: theme.mutedText,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
