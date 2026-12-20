import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../data/subjects_metadata.dart';
import '../../models/focus_analytics.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/focus_timer_provider.dart';
import '../../providers/time_log_provider.dart';
import '../../theme/app_theme.dart';
import '../../theme/modulix_theme.dart';
import '../animations/apple_pressable.dart';
import '../timer/goal_timer_launcher.dart';

/// Non-permanent top-of-Home reactive session ribbon.
/// Renders ONLY when a timer session is currently active OR the user's very
/// latest completed session occurred within the past 24 hours.
/// Styled as an open, unboxed atmospheric top strip — not an inline card.
class HomeFocusStageModule extends ConsumerWidget {
  final bool compact;

  const HomeFocusStageModule({super.key, this.compact = false});

  static const Duration _recentWindow = Duration(hours: 24);

  String _relativeLabel(DateTime timestamp) {
    final diff = DateTime.now().difference(timestamp);
    if (diff.inMinutes < 1) return 'JUST NOW';
    if (diff.inMinutes < 60) return '${diff.inMinutes}M AGO';
    return '${diff.inHours}H AGO';
  }

  String _fmtDuration(int secs) {
    final h = secs ~/ 3600;
    final m = (secs % 3600) ~/ 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    if (m > 0) return '${m}m';
    return '${secs}s';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = context.modulixTheme;
    final timer = ref.watch(focusTimerProvider);
    final logs = ref.watch(timeLogsProvider);
    final dayStartHour =
        ref.watch(appStateProvider.select((v) => v.valueOrNull?.dayStartHour)) ??
            5;

    final isLive = timer.sessionActive;
    final latest = FocusAnalytics.fromLogs(logs, dayStartHour).logs.firstOrNull;
    final hasRecent = latest != null &&
        DateTime.now().difference(latest.timestamp) <= _recentWindow;

    if (!isLive && !hasRecent) {
      return const SizedBox.shrink();
    }

    final subjectId = isLive ? timer.subjectId : latest!.subjectId;
    final accent = (subjectId.isNotEmpty && subjectId != 'general')
        ? subjectMeta(subjectId).accent
        : AppTheme.accentPrimary;

    final eyebrow = isLive
        ? (timer.isRunning ? 'FOCUSING NOW' : 'SESSION PAUSED')
        : 'JUST STUDIED · ${_relativeLabel(latest!.timestamp)}';
    final title = isLive
        ? (timer.topicTitle.trim().isNotEmpty
            ? timer.topicTitle
            : (timer.subjectName.trim().isNotEmpty
                ? timer.subjectName
                : 'Focus session'))
        : (latest!.topicTitle.trim().isNotEmpty
            ? latest.topicTitle
            : subjectMeta(latest.subjectId).displayName);
    final durationLabel = isLive
        ? _fmtDuration(timer.focusSecondsElapsed)
        : _fmtDuration(latest!.durationSecs);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 12),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            accent.withValues(alpha: theme.isDark ? 0.22 : 0.12),
            accent.withValues(alpha: theme.isDark ? 0.05 : 0.02),
            Colors.transparent,
          ],
          stops: const [0.0, 0.65, 1.0],
        ),
        border: Border(
          top: BorderSide(color: accent.withValues(alpha: 0.18), width: 0.8),
          bottom: BorderSide(color: accent.withValues(alpha: 0.14), width: 0.8),
        ),
      ),
      child: ApplePressable(
        pressedScale: 0.985,
        onTap: () {
          if (isLive) {
            context.go('/timer');
          } else {
            GoalTimerLauncher.launchSolo(
              context,
              ref,
              subjectId: latest!.subjectId == 'general'
                  ? null
                  : latest.subjectId,
              subjectName: latest.subjectId == 'general'
                  ? null
                  : subjectMeta(latest.subjectId).displayName,
            );
          }
        },
        child: Row(
          children: [
            // Pulsing live accent dot
            _LiveAccentOrb(accent: accent, isLive: isLive && timer.isRunning),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '$eyebrow · $durationLabel',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.05,
                      color: accent,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: theme.inkForeground,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(999),
                boxShadow: [
                  BoxShadow(
                    color: accent.withValues(alpha: 0.28),
                    blurRadius: 10,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    isLive ? Icons.open_in_full_rounded : Icons.play_arrow_rounded,
                    size: 14,
                    color: Colors.white,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    isLive ? 'Open' : 'Resume',
                    style: const TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LiveAccentOrb extends StatefulWidget {
  final Color accent;
  final bool isLive;
  const _LiveAccentOrb({required this.accent, required this.isLive});

  @override
  State<_LiveAccentOrb> createState() => _LiveAccentOrbState();
}

class _LiveAccentOrbState extends State<_LiveAccentOrb>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    );
    if (widget.isLive) _controller.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant _LiveAccentOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isLive && !_controller.isAnimating) {
      _controller.repeat(reverse: true);
    } else if (!widget.isLive && _controller.isAnimating) {
      _controller.stop();
      _controller.value = 0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, __) => Container(
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: widget.accent
              .withValues(alpha: 0.14 + _controller.value * 0.16),
        ),
        alignment: Alignment.center,
        child: Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: widget.accent,
            boxShadow: [
              BoxShadow(
                color: widget.accent.withValues(alpha: 0.5),
                blurRadius: 6 + _controller.value * 4,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
