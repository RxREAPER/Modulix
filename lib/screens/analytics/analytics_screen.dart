import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/project_analytics.dart';
import '../../models/task_analytics.dart';
import '../../models/focus_analytics.dart';
import '../../models/progress_activity.dart';
import '../../models/user_rank.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/focus_timer_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../providers/time_log_provider.dart';
import '../../providers/leaderboard_provider.dart';
import '../../providers/personalization_provider.dart';
import '../../services/metrics_service.dart';
import '../../theme/app_theme.dart';
import '../../theme/tasks_theme.dart';
import '../../widgets/analytics/analytics_kit.dart';
import '../../widgets/animations/filmic_metal_mesh_background.dart';
import '../../widgets/heatmap_calendar.dart';
import '../../widgets/profile/profile_customization.dart';
import '../../widgets/animations/page_entrance.dart';
import '../../widgets/animations/rolling_digit_text.dart';
import '../../widgets/animations/apple_pressable.dart';
import '../../services/tour/app_tour_controller.dart';
import '../../widgets/errors/app_error_state_view.dart';
import '../../widgets/loading/app_shimmer.dart';
import 'analytics_navigation.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  static String _formatDuration(int seconds) =>
      FocusAnalytics.formatDuration(seconds);

  static Map<String, int> _aggregateDailyCompleted(
    Map<String, dynamic> completedItems, [
    int dayStartHour = 5,
  ]) {
    return ProgressActivity.datedCompletions(completedItems, dayStartHour);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(appThemeDataProvider);
    final appStateAsync = ref.watch(appStateProvider);
    final timeLogs = ref.watch(timeLogsProvider);
    final focusLoad = ref.watch(focusLogsReadyProvider);
    final focusAvailable = focusLoad.hasValue;
    final focusUnavailableLabel =
        focusLoad.hasError ? 'Focus unavailable' : 'Loading focus…';
    final liveTimer = ref.watch(focusTimerProvider);
    final tasksHub = ref.watch(tasksHubProvider);
    final tasksHubState = tasksHub.hasError ? null : tasksHub.valueOrNull;
    final leaderboardState = ref.watch(leaderboardProvider);
    final dailyStanding = leaderboardState.userDailyStanding;
    final profile = ref.watch(personalizationProvider).valueOrNull;
    final preferredDays =
        (profile?.preferredStudyDays ?? const [1, 2, 3, 4, 5, 6, 7]).toSet();

    final appState = appStateAsync.value;

    if (appStateAsync.isLoading) {
      return Scaffold(
        backgroundColor: AppTheme.paperBackground,
        body: const SafeArea(child: AnalyticsSkeletonView()),
      );
    }

    if (appStateAsync.hasError) {
      return Scaffold(
        backgroundColor: AppTheme.paperBackground,
        body: SafeArea(
          child: AppErrorStateView(
            error: appStateAsync.error,
            stackTrace: appStateAsync.stackTrace,
            onRetry: () => ref.refresh(appStateProvider),
          ),
        ),
      );
    }

    if (appState == null) {
      return Scaffold(
        backgroundColor: AppTheme.paperBackground,
        body: const SafeArea(child: AnalyticsSkeletonView()),
      );
    }

    final edition = appState.currentEdition;
    final now = DateTime.now();
    final qbankDays = _aggregateDailyCompleted(
        edition.completedQBanks, appState.dayStartHour);
    final noteDays =
        _aggregateDailyCompleted(edition.completedNotes, appState.dayStartHour);
    final focusReview =
        FocusAnalytics.fromLogs(timeLogs, appState.dayStartHour, now: now);
    final activity = ProgressActivity.fromRecords(
        videoHistory: edition.dailyHistory,
        qbanks: qbankDays,
        notes: noteDays,
        logs: focusReview.logs,
        tasks: tasksHubState?.tasks ?? const [],
        dayStartHour: appState.dayStartHour,
        now: now);
    final streak = MetricsService.computeStreak(activity.streakDays,
        dayStartHour: appState.dayStartHour, now: now);
    final streakAvailable = focusAvailable && tasksHubState != null;

    // Focus totals use the same recorded sessions as Focus review. The live
    // timer is not a saved session yet and must not be counted twice.
    final todayFocusSecs = focusReview.todaySeconds;
    final todayFocusSessions = focusReview.todayLogs.length;
    final weekFocusSecs = focusReview.secondsInDays(7);
    final totalFocusSecs = focusReview.totalSeconds;

    // Tasks and the detail page use the same Tasks Hub review.
    final taskReview =
        tasksHubState == null ? null : TaskAnalytics.fromState(tasksHubState);

    final bool isColdStart = focusAvailable &&
        timeLogs.isEmpty &&
        totalFocusSecs == 0 &&
        streak.current == 0 &&
        edition.dailyHistory.isEmpty;

    return Scaffold(
      backgroundColor: AppTheme.paperBackground,
      appBar: AppBar(
        backgroundColor: AppTheme.paperBackground,
        elevation: 0,
        centerTitle: false,
        title: Text(
          'Progress',
          style: AppTheme.headingStyle(
            fontSize: 28,
            fontWeight: FontWeight.w700,
            color: AppTheme.inkForeground,
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 16),
            child: ProfileAvatar(
              size: 42,
              colorId: appState.avatarColorId,
              iconId: appState.avatarIconId,
              doctorName: appState.doctorName,
              onTap: () => context.go('/settings?from=/analytics'),
            ),
          ),
        ],
      ),
      body: FilmicMetalMeshBackground(
        child: FadeSlideEntrance(
        durationMs: 180,
        slideY: 10.0,
        child: ListView(
          physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics()),
          padding: EdgeInsets.fromLTRB(
              20, 8, 20, MediaQuery.paddingOf(context).bottom + 100.0),
          children: [
            if (isColdStart)
              _AnalyticsColdStartBanner(
                onStartSession: () => context.push('/timer'),
              ),

            // ── ZONE 1: Editorial Momentum Header (Non-card, breathless) ───
            _HeroMomentumHeader(
              streakCurrent: streak.current,
              streakBest: streak.best,
              streakAvailable: streakAvailable,
              focusAvailable: focusAvailable,
              focusUnavailableLabel: focusUnavailableLabel,
              todayFocusSecs: todayFocusSecs,
              todaySessions: todayFocusSessions,
              onTapFocus: () => context.push('/analytics/focus-analytics'),
            ),

            const SizedBox(height: 18),

            // ── Focus Leaderboard Arena Banner ─────────────────────────────
            _FocusLeaderboardSpecialBox(
              dailyStanding: dailyStanding,
              onTap: () => context.push('/analytics/leaderboard'),
            ),

            const SizedBox(height: 22),

            _ProjectsProgressCard(
              key: TourTargetRegistry.keyFor(TourTargetId.analyticsModuleHub),
              state: tasksHubState,
              hasError: tasksHub.hasError,
              onOpenAll: () => context.push('/analytics/plan-insights'),
              onOpenProject: (projectId) =>
                  AnalyticsNavigation.openProjectInsights(context, projectId),
              onCreateProject: () => context.push('/projects'),
            ),

            const SizedBox(height: 18),

            _TodayFocusTasksSection(
              key: TourTargetRegistry.keyFor(TourTargetId.analyticsTasksHub),
              state: tasksHubState,
              review: taskReview,
              hasError: tasksHub.hasError,
              onOpenDailyTasks: () =>
                  context.push('/analytics/tasks-analytics'),
              onOpenTask: (taskId) =>
                  AnalyticsNavigation.openTaskDetails(context, taskId),
            ),

            const SizedBox(height: 18),

            _FocusDeepWorkCard(
              key: TourTargetRegistry.keyFor(TourTargetId.analyticsFocusHub),
              focusAvailable: focusAvailable,
              focusHasError: focusLoad.hasError,
              focusUnavailableLabel: focusUnavailableLabel,
              todayFocusSecs: todayFocusSecs,
              todaySessions: todayFocusSessions,
              weekFocusSecs: weekFocusSecs,
              dailyFocusSeries:
                  focusAvailable ? focusReview.dailySeconds(7) : const [],
              priorWeekFocusSecs: focusAvailable
                  ? focusReview.secondsInWindow(days: 7, offsetDays: 7)
                  : 0,
              dailyTargetMins: profile?.dailyFocusTargetMins,
              activeSessionSecs: liveTimer.sessionActive
                  ? liveTimer.focusSecondsElapsed
                  : 0,
              onTap: () => context.push('/analytics/focus-analytics'),
            ),

            const SizedBox(height: 24),

            // ── Consistency Matrix Section ─────────────────────────────────
            NeetConsistencyMatrix(
              dailyVideos: edition.dailyHistory,
              dailyQBanks: qbankDays,
              dailyNotes: noteDays,
              dailyFocusSecs: focusAvailable ? activity.focusSeconds : null,
              dailyTasks:
                  tasksHubState == null ? null : activity.completedTasks,
              dayStartHour: appState.dayStartHour,
              accentColor: AppTheme.accentPrimary,
              weeksCount: 14,
              preferredStudyDays: preferredDays,
              dailyTargetMins: profile?.dailyFocusTargetMins,
              isSelfStudyEdition: appState.isSelfStudyEdition,
            ),

            const SizedBox(height: 18),

            // ── 19-Subject Mastery & Completion Breakdown ───────────────────
            _SubjectMasteryHeroBanner(
              onTap: () => context.push('/analytics/subject-mastery'),
            ),
          ],
        ),
      ),
      ),
    );
  }
}

class _AnalyticsColdStartBanner extends StatelessWidget {
  final VoidCallback onStartSession;
  const _AnalyticsColdStartBanner({required this.onStartSession});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppTheme.cardWhite,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppTheme.accentPrimary.withValues(alpha: 0.35),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: AppTheme.accentPrimary.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Flexible(
                  child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.accentSubtle,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.insights_rounded,
                      size: 13,
                      color: AppTheme.accentPrimary,
                    ),
                    const SizedBox(width: 5),
                    Flexible(
                        child: Text(
                      'Welcome to Progress',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppTheme.accentPrimary,
                      ),
                    )),
                  ],
                ),
              )),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Ready for your first session?',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppTheme.inkForeground,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Start a focus session or create a project to track your progress.',
            style: TextStyle(
              fontSize: 13.0,
              fontWeight: FontWeight.w400,
              color: AppTheme.mutedText,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 16),
          ApplePressable(
            pressedScale: 0.97,
            onPressed: onStartSession,
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: AppTheme.accentPrimary,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.accentPrimary.withValues(alpha: 0.25),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.play_arrow_rounded,
                    size: 18,
                    color: AppTheme.onAccent,
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                      child: Text(
                    'Start First Focus Session',
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.onAccent,
                    ),
                  )),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Zone 1: Editorial Momentum Header ─────────────────────────────────────────
class _HeroMomentumHeader extends StatelessWidget {
  final bool focusAvailable;
  final String focusUnavailableLabel;
  final bool streakAvailable;
  final int streakCurrent;
  final int streakBest;
  final int todayFocusSecs;
  final int todaySessions;
  final VoidCallback onTapFocus;

  const _HeroMomentumHeader({
    required this.focusAvailable,
    required this.focusUnavailableLabel,
    required this.streakAvailable,
    required this.streakCurrent,
    required this.streakBest,
    required this.todayFocusSecs,
    required this.todaySessions,
    required this.onTapFocus,
  });

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.textScalerOf(context).scale(1) > 1.3) {
      return Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: AppTheme.cardWhite,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppTheme.borderLight),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('STUDY STREAK',
              style: AppTypography.metricLabel(color: AppTheme.mutedText)),
          Text(streakAvailable ? '$streakCurrent days active' : '—',
              style: AppTypography.metricValue(
                  fontSize: 24, color: AppTheme.inkForeground)),
          Text(streakAvailable ? 'Record: $streakBest days' : 'Record: —',
              style: AppTypography.cardSubtitle(color: AppTheme.mutedText)),
          const SizedBox(height: 16),
          ApplePressable(
              onTap: onTapFocus,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("TODAY'S FLOW",
                      style:
                          AppTypography.metricLabel(color: AppTheme.mutedText)),
                  Text(
                      focusAvailable
                          ? AnalyticsScreen._formatDuration(todayFocusSecs)
                          : '—',
                      style: AppTypography.metricValue(
                          fontSize: 24, color: AppTheme.inkForeground)),
                  Text(
                      focusAvailable
                          ? '$todaySessions session${todaySessions == 1 ? '' : 's'}'
                          : focusUnavailableLabel,
                      style: AppTypography.cardSubtitle(
                          color: AppTheme.mutedText)),
                ],
              )),
        ]),
      );
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: AppTheme.cardWhite,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: AppTheme.borderLight.withValues(alpha: 0.7),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          // Left: Streak counter
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const _LiveFlameBadge(color: Color(0xFFF97316), size: 16),
                    const SizedBox(width: 6),
                    Text(
                      'STUDY STREAK',
                      style: AppTypography.metricLabel(
                        fontSize: 10.0,
                        letterSpacing: 0.8,
                        color: AppTheme.mutedText,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    if (streakAvailable)
                      RollingDigitText.count(
                          count: streakCurrent,
                          style: AppTypography.metricValue(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.inkForeground))
                    else
                      Text('—',
                          style: AppTypography.metricValue(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.inkForeground)),
                    const SizedBox(width: 5),
                    Text(
                      'DAYS ACTIVE',
                      style: AppTypography.metricLabel(
                        fontSize: 10.0,
                        letterSpacing: 0.5,
                        color: AppTheme.mutedText,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Text(
                      'RECORD',
                      style: AppTypography.cardSubtitle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w700,
                        color: const Color(0xFFEAB308),
                      ),
                    ),
                    Text(
                      streakAvailable ? ': $streakBest DAYS' : ': —',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.cardSubtitle(
                        fontSize: 10.5,
                        color: const Color(0xFFEAB308),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            width: 1,
            height: 48,
            color: AppTheme.borderLight.withValues(alpha: 0.8),
          ),
          const SizedBox(width: 16),
          // Right: Today's Focus Flow
          Expanded(
            child: ApplePressable(
              onTap: onTapFocus,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.timer_outlined,
                        size: 16,
                        color: AppTheme.accentPrimary,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'TODAY\'S FLOW',
                        style: AppTypography.metricLabel(
                          fontSize: 10.0,
                          letterSpacing: 0.8,
                          color: AppTheme.mutedText,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    focusAvailable
                        ? AnalyticsScreen._formatDuration(todayFocusSecs)
                        : '—',
                    style: AppTypography.metricValue(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AppTheme.inkForeground,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    focusAvailable
                        ? '$todaySessions session${todaySessions == 1 ? '' : 's'}'
                        : focusUnavailableLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTypography.cardSubtitle(
                      fontSize: 10.5,
                      color: AppTheme.mutedText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Reusable living kinetic stage card matching [HomeFocusStageModule] —
/// breathing radial nebula, flowing dual harmonic waves, floating ambient motes,
/// optional diagonal glass sheen, rotating orbital core, and circular arrow orb.
/// Runs continuously at 60fps on devices; freezes to a crisp frame in headless
/// widget tests so `pumpAndSettle()` always resolves cleanly.
class _LivingHubStage extends StatefulWidget {
  final Color accent;
  final Color secondary;
  final String label;
  final String? eyebrowSuffix;
  final String readout;
  final String? subtitle;
  final bool active;
  final bool showSheen;
  final int coreKind; // 0 = radar (Focus), 1 = orbital beads (Projects), 2 = check pulse (Tasks)
  final IconData coreIcon;
  final VoidCallback onTap;
  final Widget? footer;
  final List<Color>? orbColors;

  const _LivingHubStage({
    required this.accent,
    required this.secondary,
    required this.label,
    this.eyebrowSuffix,
    required this.readout,
    this.subtitle,
    this.active = false,
    this.showSheen = false,
    required this.coreKind,
    required this.coreIcon,
    required this.onTap,
    this.footer,
    this.orbColors,
  });

  @override
  State<_LivingHubStage> createState() => _LivingHubStageState();
}

class _LivingHubStageState extends State<_LivingHubStage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool get _isTestEnv =>
      WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3800),
      value: _isTestEnv ? 0.25 : 0.0,
    );
    if (!_isTestEnv) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final accent = widget.accent;
    final secondary = widget.secondary;
    final baseCard = AppTheme.cardBackground;
    final surfaceTop = Color.lerp(baseCard, accent, isDark ? 0.24 : 0.10)!;
    final surfaceBottom = isDark
        ? Color.lerp(baseCard, Colors.black, 0.22)!
        : Color.lerp(baseCard, secondary, 0.045)!;
    final ink = AppTheme.inkForeground;
    final muted = AppTheme.mutedText;

    return ApplePressable(
      onTap: widget.onTap,
      pressedScale: 0.978,
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [surfaceTop, surfaceBottom],
          ),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: accent.withValues(
              alpha: widget.active ? 0.52 : (isDark ? 0.30 : 0.22),
            ),
            width: widget.active ? 1.4 : 1.1,
          ),
          boxShadow: [
            BoxShadow(
              color: accent.withValues(
                alpha: widget.active ? 0.24 : (isDark ? 0.18 : 0.10),
              ),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(27),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final t = _controller.value;
              final pulse = 0.5 + 0.5 * math.sin(t * 2 * math.pi);
              final sheenX = -1.6 + t * 3.2;

              return Stack(
                children: [
                  // Breathing radial nebula glow
                  Positioned(
                    left: -38,
                    top: -42,
                    child: IgnorePointer(
                      child: Container(
                        width: 190 + pulse * 22,
                        height: 190 + pulse * 22,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              accent.withValues(
                                alpha: (isDark ? 0.26 : 0.15) + pulse * 0.06,
                              ),
                              secondary.withValues(
                                alpha: isDark ? 0.10 : 0.05,
                              ),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Secondary corner aura
                  Positioned(
                    right: -46,
                    bottom: -44,
                    child: IgnorePointer(
                      child: Container(
                        width: 150 + (1 - pulse) * 18,
                        height: 150 + (1 - pulse) * 18,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: RadialGradient(
                            colors: [
                              secondary.withValues(
                                alpha: (isDark ? 0.18 : 0.09) +
                                    (1 - pulse) * 0.04,
                              ),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),

                  // Dual living harmonic waves along bottom edge
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    height: 44,
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _HubDualWavePainter(
                          t: t,
                          accent: accent,
                          secondary: secondary,
                          amplitude: widget.active ? 9.0 : 5.2,
                          isDark: isDark,
                        ),
                      ),
                    ),
                  ),

                  // Floating ambient luminous motes
                  Positioned.fill(
                    child: IgnorePointer(
                      child: CustomPaint(
                        painter: _HubMotesPainter(
                          t: t,
                          accent: accent,
                          secondary: secondary,
                          isDark: isDark,
                        ),
                      ),
                    ),
                  ),

                  // Subtle moving diagonal glass sheen
                  if (widget.showSheen)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment(sheenX - 0.35, -1.0),
                              end: Alignment(sheenX + 0.35, 1.0),
                              colors: [
                                Colors.transparent,
                                Colors.white
                                    .withValues(alpha: isDark ? 0.055 : 0.16),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),

                  // Content
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 18, 18, 18),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            // 58x58 Kinetic Core Medallion
                            SizedBox(
                              width: 58,
                              height: 58,
                              child: CustomPaint(
                                painter: _HubCorePainter(
                                  t: t,
                                  kind: widget.coreKind,
                                  accent: accent,
                                  secondary: secondary,
                                  active: widget.active,
                                  orbColors: widget.orbColors,
                                ),
                                child: Center(
                                  child: Container(
                                    width: 26,
                                    height: 26,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [accent, secondary],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: accent.withValues(alpha: 0.45),
                                          blurRadius: 9 + pulse * 5,
                                        ),
                                      ],
                                    ),
                                    child: Icon(
                                      widget.coreIcon,
                                      size: 15,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 2,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Container(
                                        width: 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: accent,
                                          boxShadow: [
                                            BoxShadow(
                                              color: accent.withValues(
                                                  alpha: 0.55),
                                              blurRadius: 5 + pulse * 3,
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        widget.label,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: 0.9,
                                          color: muted,
                                        ),
                                      ),
                                      if (widget.eyebrowSuffix != null)
                                        Text(
                                          widget.eyebrowSuffix!,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 10.5,
                                            fontWeight: FontWeight.w700,
                                            color: accent,
                                          ),
                                        ),
                                    ],
                                  ),
                                  const SizedBox(height: 3),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      widget.readout,
                                      style: AppTheme.headingStyle(
                                        fontSize: 30,
                                        fontWeight: FontWeight.w700,
                                        color: ink,
                                        letterSpacing: -0.5,
                                        height: 1.04,
                                      ).copyWith(
                                        fontFeatures: const [
                                          FontFeature.tabularFigures()
                                        ],
                                      ),
                                    ),
                                  ),
                                  if (widget.subtitle != null) ...[
                                    const SizedBox(height: 2),
                                    Text(
                                      widget.subtitle!,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: muted,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(width: 10),
                            // Subtle circular arrow orb (exact Home Focus match)
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: accent.withValues(
                                    alpha: isDark ? 0.22 : 0.12),
                                border: Border.all(
                                  color: accent.withValues(
                                      alpha: isDark ? 0.36 : 0.24),
                                ),
                              ),
                              child: Icon(
                                Icons.arrow_forward_rounded,
                                size: 18,
                                color: isDark ? Colors.white : accent,
                              ),
                            ),
                          ],
                        ),
                        if (widget.footer != null) ...[
                          const SizedBox(height: 16),
                          widget.footer!,
                        ],
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _HubCorePainter extends CustomPainter {
  final double t;
  final int kind;
  final Color accent;
  final Color secondary;
  final bool active;
  final List<Color>? orbColors;

  const _HubCorePainter({
    required this.t,
    required this.kind,
    required this.accent,
    required this.secondary,
    required this.active,
    this.orbColors,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final c = Offset(size.width / 2, size.height / 2);
    final r1 = size.width / 2 - 2;
    final r2 = r1 - 8;
    final angle = t * 2 * math.pi;

    canvas.drawCircle(
      c,
      r1,
      Paint()
        ..color = accent.withValues(alpha: 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
    canvas.drawCircle(
      c,
      r2,
      Paint()
        ..color = secondary.withValues(alpha: 0.24)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    if (kind == 0) {
      // Exact Home Focus radar sweep + counter-arc
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r1),
        angle,
        active ? math.pi * 0.95 : math.pi * 0.60,
        false,
        Paint()
          ..shader = SweepGradient(
            colors: [secondary.withValues(alpha: 0.0), accent],
            transform: GradientRotation(angle),
          ).createShader(Rect.fromCircle(center: c, radius: r1))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.8
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r2),
        -angle * 1.4,
        math.pi * 0.45,
        false,
        Paint()
          ..color = secondary.withValues(alpha: 0.68)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round,
      );
    } else if (kind == 1) {
      // Projects: counter-rotating sweeps + orbiting project jewel beads
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r1),
        angle,
        math.pi * 0.55,
        false,
        Paint()
          ..color = accent.withValues(alpha: 0.78)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r2),
        -angle,
        math.pi * 0.65,
        false,
        Paint()
          ..color = secondary.withValues(alpha: 0.65)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.8
          ..strokeCap = StrokeCap.round,
      );
      final dots = orbColors != null && orbColors!.isNotEmpty
          ? orbColors!.take(3).toList()
          : [accent, secondary, Colors.white];
      for (var i = 0; i < dots.length; i++) {
        final a = angle + (i * 2 * math.pi / dots.length);
        final r = i.isEven ? r1 : r2;
        final pos = Offset(c.dx + math.cos(a) * r, c.dy + math.sin(a) * r);
        canvas.drawCircle(
          pos,
          4.2,
          Paint()
            ..color = dots[i].withValues(alpha: 0.35)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
        );
        canvas.drawCircle(pos, 2.5, Paint()..color = dots[i]);
      }
    } else {
      // Tasks: 8-notch pulsing rhythm ring + sweeping progress arc
      for (var i = 0; i < 8; i++) {
        final a = -math.pi / 2 + i * (math.pi / 4);
        final wave = 0.4 + 0.6 * math.sin(angle - i * 0.7).abs();
        final p1 = Offset(c.dx + math.cos(a) * (r1 - 3),
            c.dy + math.sin(a) * (r1 - 3));
        final p2 = Offset(c.dx + math.cos(a) * (r1 + 1.5),
            c.dy + math.sin(a) * (r1 + 1.5));
        canvas.drawLine(
          p1,
          p2,
          Paint()
            ..color = accent.withValues(alpha: 0.30 + 0.60 * wave)
            ..strokeWidth = 2.0
            ..strokeCap = StrokeCap.round,
        );
      }
      canvas.drawArc(
        Rect.fromCircle(center: c, radius: r2),
        angle,
        math.pi * 0.85,
        false,
        Paint()
          ..shader = SweepGradient(
            colors: [secondary.withValues(alpha: 0.0), accent],
            transform: GradientRotation(angle),
          ).createShader(Rect.fromCircle(center: c, radius: r2))
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HubCorePainter old) =>
      old.t != t ||
      old.active != active ||
      old.accent != accent ||
      old.kind != kind;
}

class _HubDualWavePainter extends CustomPainter {
  final double t;
  final Color accent;
  final Color secondary;
  final double amplitude;
  final bool isDark;

  const _HubDualWavePainter({
    required this.t,
    required this.accent,
    required this.secondary,
    required this.amplitude,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final phase = t * 2 * math.pi;

    Path buildWave(double midFrac, double freq1, double freq2, double sign) {
      final path = Path()..moveTo(0, size.height);
      final midY = size.height * midFrac;
      for (double x = 0; x <= size.width; x += 6) {
        final norm = x / size.width;
        final y = midY +
            math.sin(norm * math.pi * freq1 + phase * sign) * amplitude * 0.6 +
            math.cos(norm * math.pi * freq2 - phase * sign) * amplitude * 0.4;
        path.lineTo(x, y);
      }
      return path
        ..lineTo(size.width, size.height)
        ..close();
    }

    canvas.drawPath(
      buildWave(0.56, 3.6, 2.0, -1.0),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            secondary.withValues(alpha: isDark ? 0.14 : 0.08),
            accent.withValues(alpha: isDark ? 0.08 : 0.04),
            Colors.transparent,
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      buildWave(0.68, 4.2, 2.2, 1.0),
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.centerLeft,
          end: Alignment.centerRight,
          colors: [
            accent.withValues(alpha: isDark ? 0.24 : 0.13),
            secondary.withValues(alpha: isDark ? 0.16 : 0.08),
            accent.withValues(alpha: 0.03),
          ],
        ).createShader(Offset.zero & size),
    );
  }

  @override
  bool shouldRepaint(covariant _HubDualWavePainter old) =>
      old.t != t || old.amplitude != amplitude || old.accent != accent;
}

class _HubMotesPainter extends CustomPainter {
  final double t;
  final Color accent;
  final Color secondary;
  final bool isDark;

  const _HubMotesPainter({
    required this.t,
    required this.accent,
    required this.secondary,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const seeds = [
      (0.18, 0.25, 2.1),
      (0.42, 0.62, 1.8),
      (0.68, 0.38, 2.3),
      (0.84, 0.72, 1.6),
      (0.55, 0.18, 1.9),
    ];
    for (var i = 0; i < seeds.length; i++) {
      final (bx, by, r) = seeds[i];
      final drift = (t + i * 0.21) % 1.0;
      final x = size.width * (bx + math.sin(drift * 2 * math.pi + i) * 0.03);
      final y = size.height * (by - drift * 0.22 + 0.11);
      final alpha = math.sin(drift * math.pi) * (isDark ? 0.42 : 0.28);
      final c = i.isEven ? accent : secondary;
      canvas.drawCircle(
        Offset(x, y),
        r,
        Paint()..color = c.withValues(alpha: alpha.clamp(0.0, 1.0)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _HubMotesPainter old) =>
      old.t != t || old.accent != accent;
}

class _ProjectsProgressCard extends StatelessWidget {
  const _ProjectsProgressCard({
    super.key,
    required this.state,
    required this.hasError,
    required this.onOpenAll,
    required this.onOpenProject,
    required this.onCreateProject,
  });

  final TasksHubState? state;
  final bool hasError;
  final VoidCallback onOpenAll;
  final ValueChanged<String> onOpenProject;
  final VoidCallback onCreateProject;

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final review = state == null ? null : ProjectAnalytics.fromState(state!);
    final activeProjects = review?.projects ?? const <ProjectReview>[];
    final prioritized = review?.prioritizedProjects ?? const <ProjectReview>[];
    final urgent = prioritized.where((p) => !p.isComplete).firstOrNull;
    final accents = state == null
        ? const <String, Color>{}
        : analyticsProjectAccents(state!.projects);
    final leadAccent = urgent != null
        ? (accents[urgent.project.id] ??
            parseProjectHexColor(urgent.project.colorHex))
        : (activeProjects.isNotEmpty
            ? (accents[activeProjects.first.project.id] ??
                parseProjectHexColor(activeProjects.first.project.colorHex))
            : const Color(0xFF3B82F6));
    final secondary = Color.lerp(leadAccent, const Color(0xFF6366F1), 0.45)!;
    final total = review?.total ?? 0;
    final done = review?.completed ?? 0;
    final hasUrgentAlert = urgent != null && urgent.attentionLevel == 0;
    final orbColors = prioritized
        .take(3)
        .map((p) =>
            accents[p.project.id] ?? parseProjectHexColor(p.project.colorHex))
        .toList();

    final String readout;
    final String? subtitle;
    if (hasError) {
      readout = '—';
      subtitle = 'Project review is temporarily unavailable';
    } else if (review == null) {
      readout = '…';
      subtitle = 'Loading your review…';
    } else if (activeProjects.isEmpty) {
      readout = '0 active';
      subtitle = 'Start your next study project';
    } else {
      readout = total > 0 ? '$done/$total' : '${activeProjects.length} active';
      if (urgent != null) {
        subtitle = urgent.project.displayName;
      } else {
        subtitle = 'All projects complete';
      }
    }

    return _LivingHubStage(
      accent: leadAccent,
      secondary: secondary,
      label: 'Projects',
      eyebrowSuffix: urgent?.previewStateLabel,
      readout: readout,
      subtitle: subtitle,
      active: hasUrgentAlert,
      showSheen: true,
      coreKind: 1,
      coreIcon: Icons.layers_rounded,
      orbColors: orbColors,
      onTap: urgent != null && activeProjects.length == 1
          ? () => onOpenProject(urgent.project.id)
          : onOpenAll,
      footer: hasError || review == null
          ? null
          : activeProjects.isEmpty
              ? TextButton.icon(
                  onPressed: onCreateProject,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 30),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  icon: const Icon(Icons.add_rounded, size: 17),
                  label: const Text('Create a project'),
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Sleek single proportional segmented completion ribbon (no nested boxes)
                    if (total > 0)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(5),
                        child: SizedBox(
                          height: 7,
                          child: Stack(
                            children: [
                              Container(
                                color: AppTheme.inkForeground
                                    .withValues(alpha: isDark ? 0.12 : 0.08),
                              ),
                              Row(
                                children: [
                                  for (final item in activeProjects)
                                    if (item.completed > 0)
                                      Expanded(
                                        flex: math.max(
                                            1,
                                            (item.completed * 100 ~/ total)),
                                        child: Container(
                                          margin:
                                              const EdgeInsets.only(right: 2),
                                          color: accents[item.project.id] ??
                                              parseProjectHexColor(
                                                  item.project.colorHex),
                                        ),
                                      ),
                                  if (review.remaining > 0)
                                    Expanded(
                                      flex: math.max(
                                          1,
                                          (review.remaining * 100 ~/ total)),
                                      child: const SizedBox.shrink(),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    // Bare color-dot chips (zero box clutter; tappable into Project Insights)
                    Wrap(
                      spacing: 14,
                      runSpacing: 6,
                      children: [
                        for (final item in prioritized.take(3))
                          InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () => onOpenProject(item.project.id),
                            child: Padding(
                              padding: const EdgeInsets.symmetric(vertical: 2),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(
                                    width: 7,
                                    height: 7,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: accents[item.project.id] ??
                                          parseProjectHexColor(
                                              item.project.colorHex),
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  ConstrainedBox(
                                    constraints:
                                        const BoxConstraints(maxWidth: 160),
                                    child: Text(
                                      item.project.displayName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w600,
                                        color: AppTheme.inkForeground
                                            .withValues(alpha: 0.85),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
    );
  }
}

class _TodayFocusTasksSection extends StatelessWidget {
  final TasksHubState? state;
  final TaskAnalytics? review;
  final bool hasError;
  final VoidCallback onOpenDailyTasks;
  final ValueChanged<String> onOpenTask;

  const _TodayFocusTasksSection({
    super.key,
    required this.state,
    required this.review,
    required this.hasError,
    required this.onOpenDailyTasks,
    required this.onOpenTask,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final latestCompleted = review?.latestCompleted;
    final nextScheduled = review?.nextScheduled;
    final scheduledTotal = review?.scheduledToday.length ?? 0;
    final scheduledDone = review == null
        ? 0
        : review!.scheduledToday.where((t) => t.isCompleted).length;
    final last7 = review?.completedLastSevenDays ?? 0;
    final prior7 = review?.priorSevenDayCompleted ?? 0;
    final deltaPct =
        prior7 > 0 ? (((last7 - prior7) / prior7) * 100).round() : null;
    final onTime = review?.onTimeRate30d;
    final byDay = review?.completedByDay ?? const <int>[];
    final peakDay = byDay.fold<int>(1, (a, b) => b > a ? b : a);
    const accent = Color(0xFF0D9488);
    const secondary = Color(0xFF06B6D4);

    final String readout;
    final String? subtitle;
    if (hasError) {
      readout = '—';
      subtitle = 'Task review is temporarily unavailable';
    } else if (state == null || review == null) {
      readout = '…';
      subtitle = 'Loading task review…';
    } else if (scheduledTotal == 0) {
      readout =
          review!.completedToday.isNotEmpty ? '${review!.completedToday.length} done' : 'Clear';
      subtitle = 'No tasks scheduled today';
    } else {
      readout = '$scheduledDone/$scheduledTotal';
      if (deltaPct != null && deltaPct != 0) {
        subtitle = '${deltaPct > 0 ? '+' : ''}$deltaPct% vs prior 7d';
      } else if (onTime != null) {
        subtitle = '${(onTime * 100).round()}% on-time · 30d';
      } else {
        subtitle = '$last7 done in 7d';
      }
    }

    final hasWhispers = latestCompleted != null || nextScheduled != null;

    return _LivingHubStage(
      accent: accent,
      secondary: secondary,
      label: 'Tasks',
      eyebrowSuffix: review != null && review!.overdue.isNotEmpty
          ? '${review!.overdue.length} late'
          : null,
      readout: readout,
      subtitle: subtitle,
      coreKind: 2,
      coreIcon: Icons.check_rounded,
      onTap: onOpenDailyTasks,
      footer: (hasError || state == null || review == null)
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Compact 7-day completion bar strip
                if (byDay.any((c) => c > 0)) ...[
                  SizedBox(
                    height: 22,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        for (var i = 0; i < byDay.length; i++) ...[
                          if (i > 0) const SizedBox(width: 5),
                          Expanded(
                            child: Container(
                              height: byDay[i] == 0
                                  ? 3
                                  : (5 + 17 * (byDay[i] / peakDay))
                                      .clamp(4.0, 22.0),
                              decoration: BoxDecoration(
                                gradient: byDay[i] == 0
                                    ? null
                                    : LinearGradient(
                                        begin: Alignment.topCenter,
                                        end: Alignment.bottomCenter,
                                        colors: [
                                          i == byDay.length - 1
                                              ? Color.lerp(
                                                  accent, Colors.white, 0.28)!
                                              : accent.withValues(alpha: 0.72),
                                          secondary.withValues(alpha: 0.26),
                                        ],
                                      ),
                                color: byDay[i] == 0
                                    ? AppTheme.inkForeground.withValues(
                                        alpha: isDark ? 0.12 : 0.08)
                                    : null,
                                borderRadius: BorderRadius.circular(3.5),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (hasWhispers) const SizedBox(height: 10),
                ],
                // Bare whisper text links (zero box-in-box clutter)
                if (latestCompleted != null)
                  _WhisperTaskLink(
                    text: 'Finished: ${latestCompleted.title}',
                    color: AppTheme.mutedText,
                    icon: Icons.check_rounded,
                    onTap: () => onOpenTask(latestCompleted.id),
                  ),
                if (latestCompleted != null && nextScheduled != null)
                  Divider(
                    height: 10,
                    color: AppTheme.inkForeground
                        .withValues(alpha: isDark ? 0.08 : 0.06),
                  ),
                if (nextScheduled != null)
                  _WhisperTaskLink(
                    text:
                        '${review!.isNextScheduledOverdue ? 'Overdue' : 'Up next'}: ${nextScheduled.title}',
                    color: review!.isNextScheduledOverdue
                        ? TasksTheme.priorityP1
                        : AppTheme.inkForeground.withValues(alpha: 0.88),
                    icon: review!.isNextScheduledOverdue
                        ? Icons.flag_outlined
                        : Icons.radio_button_unchecked_rounded,
                    onTap: () => onOpenTask(nextScheduled.id),
                  ),
              ],
            ),
    );
  }
}

class _WhisperTaskLink extends StatelessWidget {
  final String text;
  final Color color;
  final IconData icon;
  final VoidCallback onTap;

  const _WhisperTaskLink({
    required this.text,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Row(
          children: [
            Icon(icon, size: 13.5, color: color),
            const SizedBox(width: 7),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: color,
                ),
              ),
            ),
            Icon(Icons.chevron_right_rounded,
                size: 14, color: color.withValues(alpha: 0.65)),
          ],
        ),
      ),
    );
  }
}

// ── Focus Quick Stats Card (Sibling of HomeFocusStageModule) ─────────────────
class _FocusDeepWorkCard extends StatelessWidget {
  final bool focusAvailable;
  final bool focusHasError;
  final String focusUnavailableLabel;
  final int todayFocusSecs;
  final int todaySessions;
  final int weekFocusSecs;
  final int priorWeekFocusSecs;
  final int? dailyTargetMins;
  final List<int> dailyFocusSeries;
  final int activeSessionSecs;
  final VoidCallback onTap;

  const _FocusDeepWorkCard({
    super.key,
    required this.focusAvailable,
    required this.focusHasError,
    required this.focusUnavailableLabel,
    required this.todayFocusSecs,
    required this.todaySessions,
    required this.weekFocusSecs,
    required this.priorWeekFocusSecs,
    this.dailyTargetMins,
    required this.dailyFocusSeries,
    required this.activeSessionSecs,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    const accent = Color(0xFFF97316);
    final secondary = Color.lerp(accent, const Color(0xFFF43F5E), 0.40)!;
    final hasRecordedToday = focusAvailable && todaySessions > 0;
    final hasActiveSession = activeSessionSecs > 0;
    final targetSecs = (dailyTargetMins ?? 0) * 60;
    final targetHit = targetSecs > 0 && todayFocusSecs >= targetSecs;
    final deltaPct = priorWeekFocusSecs > 0
        ? (((weekFocusSecs - priorWeekFocusSecs) / priorWeekFocusSecs) * 100)
            .round()
        : null;
    final maxSeries = dailyFocusSeries.fold<int>(0, (a, b) => b > a ? b : a);
    final chartMax = math.max(1.0, math.max(maxSeries.toDouble(), targetSecs.toDouble()));

    final String readout;
    final String? subtitle;
    final String? suffix;
    if (!focusAvailable) {
      readout = '—';
      subtitle = focusHasError
          ? 'Focus review is temporarily unavailable'
          : focusUnavailableLabel;
      suffix = null;
    } else if (!hasRecordedToday) {
      readout = weekFocusSecs > 0
          ? AnalyticsScreen._formatDuration(weekFocusSecs)
          : '0m';
      subtitle = weekFocusSecs > 0
          ? (targetSecs > 0
              ? '7d total · ${AnalyticsScreen._formatDuration(targetSecs)}/d goal'
              : '7d total')
          : 'No focus recorded today';
      suffix = hasActiveSession
          ? 'ACTIVE ${AnalyticsScreen._formatDuration(activeSessionSecs)}'
          : null;
    } else {
      readout = AnalyticsScreen._formatDuration(todayFocusSecs);
      if (targetSecs > 0) {
        subtitle =
            'of ${AnalyticsScreen._formatDuration(targetSecs)} · ${AnalyticsScreen._formatDuration(weekFocusSecs)} in 7d';
      } else if (deltaPct != null && deltaPct != 0) {
        subtitle =
            '${deltaPct > 0 ? '+' : ''}$deltaPct% vs prior 7d · $todaySessions ${todaySessions == 1 ? 'session' : 'sessions'}';
      } else {
        subtitle =
            '$todaySessions ${todaySessions == 1 ? 'session' : 'sessions'} · ${AnalyticsScreen._formatDuration(weekFocusSecs)} in 7d';
      }
      suffix = hasActiveSession
          ? 'ACTIVE ${AnalyticsScreen._formatDuration(activeSessionSecs)}'
          : (targetHit ? 'TARGET HIT' : null);
    }

    return _LivingHubStage(
      accent: accent,
      secondary: secondary,
      label: 'Focus',
      eyebrowSuffix: suffix,
      readout: readout,
      subtitle: subtitle,
      active: hasActiveSession || targetHit,
      coreKind: 0,
      coreIcon:
          hasActiveSession ? Icons.graphic_eq_rounded : Icons.play_arrow_rounded,
      onTap: onTap,
      footer: (focusAvailable && dailyFocusSeries.any((s) => s > 0))
          ? SizedBox(
              height: 28,
              child: Stack(
                children: [
                  if (targetSecs > 0)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: (1 - (targetSecs / chartMax).clamp(0.08, 0.92)) * 28,
                      child: Container(
                        height: 1,
                        color: accent.withValues(alpha: isDark ? 0.45 : 0.35),
                      ),
                    ),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < dailyFocusSeries.length; i++) ...[
                        if (i > 0) const SizedBox(width: 5),
                        Expanded(
                          child: Container(
                            height: dailyFocusSeries[i] == 0
                                ? 3
                                : (6 + 22 * (dailyFocusSeries[i] / chartMax))
                                    .clamp(4.0, 28.0),
                            decoration: BoxDecoration(
                              gradient: dailyFocusSeries[i] == 0
                                  ? null
                                  : LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        i == dailyFocusSeries.length - 1
                                            ? Color.lerp(
                                                accent, Colors.white, 0.30)!
                                            : accent.withValues(alpha: 0.72),
                                        secondary.withValues(alpha: 0.28),
                                      ],
                                    ),
                              color: dailyFocusSeries[i] == 0
                                  ? AppTheme.inkForeground
                                      .withValues(alpha: isDark ? 0.12 : 0.08)
                                  : null,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            )
          : null,
    );
  }
}

class _LiveFlameBadge extends StatefulWidget {
  final Color color;
  final double size;

  const _LiveFlameBadge({
    required this.color,
    this.size = 17,
  });

  @override
  State<_LiveFlameBadge> createState() => _LiveFlameBadgeState();
}

class _LiveFlameBadgeState extends State<_LiveFlameBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;
  late final Animation<double> _scale;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _scale = Tween<double>(begin: 0.94, end: 1.08).animate(
      CurvedAnimation(parent: _ctrl, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ScaleTransition(
      scale: _scale,
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: widget.color.withValues(alpha: 0.16),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: widget.color.withValues(alpha: 0.35),
              blurRadius: 6,
              spreadRadius: 1.0,
            ),
          ],
        ),
        child: Icon(
          Icons.local_fire_department_rounded,
          color: widget.color,
          size: widget.size,
        ),
      ),
    );
  }
}

class _FocusLeaderboardSpecialBox extends StatelessWidget {
  final UserStanding dailyStanding;
  final VoidCallback onTap;
  const _FocusLeaderboardSpecialBox(
      {required this.dailyStanding, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final accent = AppTheme.accentPrimary;
    final rank = dailyStanding.rank;
    return ApplePressable(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
              gradient: LinearGradient(colors: [
                AppTheme.cardBackground,
                Color.alphaBlend(
                    accent.withValues(alpha: .12), AppTheme.cardBackground)
              ]),
              border: Border.all(color: AppTheme.cardBorder),
              borderRadius: BorderRadius.circular(24)),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text('Focus leaderboard',
                      style: AppTypography.sectionHeading())),
              Icon(Icons.arrow_outward_rounded, color: accent),
            ]),
            const SizedBox(height: 16),
            Row(children: [
              SizedBox.square(
                  dimension: 76,
                  child: Stack(alignment: Alignment.center, children: [
                    TweenAnimationBuilder<double>(
                        tween: Tween(begin: 0, end: 1),
                        duration: MediaQuery.disableAnimationsOf(context)
                            ? Duration.zero
                            : const Duration(milliseconds: 840),
                        curve: Curves.easeOutCubic,
                        builder: (_, value, __) => Transform.scale(
                            scale: .84 + .16 * value,
                            child: Opacity(
                                opacity: value,
                                child: Container(
                                    decoration: BoxDecoration(
                                        shape: BoxShape.circle,
                                        color: accent.withValues(alpha: .1),
                                        border: Border.all(
                                            color:
                                                accent.withValues(alpha: .55),
                                            width: 2)))))),
                    Padding(
                        padding: const EdgeInsets.all(10),
                        child: FittedBox(
                            child: Text(rank > 0 ? '#$rank' : '—',
                                style:
                                    AppTypography.metricValue(fontSize: 29)))),
                  ])),
              const SizedBox(width: 16),
              Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    Text('Your daily rank',
                        style: AppTypography.sectionHeading()),
                    const SizedBox(height: 4),
                    Text(
                        dailyStanding.mbbsYear != null
                            ? '${dailyStanding.formattedDuration} today · ${dailyStanding.mbbsYear!.tagLabel}'
                            : '${dailyStanding.formattedDuration} today',
                        style: TextStyle(color: AppTheme.mutedText)),
                  ])),
            ]),
          ]),
        ));
  }
}

class _SubjectMasteryHeroBanner extends StatelessWidget {
  final VoidCallback onTap;

  const _SubjectMasteryHeroBanner({required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ApplePressable(
      onTap: onTap,
      pressedScale: 0.98,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: AppTheme.cardWhite,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: AppTheme.accentPrimary.withValues(alpha: 0.25),
            width: 1.2,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppTheme.accentPrimary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.auto_stories_rounded,
                color: AppTheme.accentPrimary,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(
                        'Subject Mastery',
                        style: AppTheme.headingStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppTheme.inkForeground,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppTheme.accentSubtle,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'CURRICULUM',
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                            color: AppTheme.accentPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    'Track individual subject completion, videos, QBank & notes',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.mutedText,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Icon(
              Icons.arrow_forward_ios_rounded,
              size: 14,
              color: AppTheme.mutedText,
            ),
          ],
        ),
      ),
    );
  }
}
