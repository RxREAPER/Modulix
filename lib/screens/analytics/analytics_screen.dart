import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../models/project_analytics.dart';
import '../../models/task_analytics.dart';
import '../../models/focus_analytics.dart';
import '../../models/progress_activity.dart';
import '../../models/task_item.dart';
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
import '../../widgets/curriculum/subject_sketch_icon.dart';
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
              dailyFocusSeries: focusAvailable ? focusReview.dailySeconds(7) : const [],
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

class _ProgressCardHeader extends StatelessWidget {
  final String title;
  final String actionLabel;
  final IconData? icon;
  final Color? iconAccent;

  const _ProgressCardHeader({
    required this.title,
    required this.actionLabel,
    this.icon,
    this.iconAccent,
  });

  @override
  Widget build(BuildContext context) {
    final tint = iconAccent ?? AppTheme.accentPrimary;
    final isDark = AppTheme.current.isDark;
    final titleRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Container(
            width: 30,
            height: 30,
            decoration: BoxDecoration(
              color: tint.withValues(alpha: isDark ? 0.22 : 0.12),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, size: 16, color: tint),
          ),
          const SizedBox(width: 10),
        ],
        Flexible(
          child: Text(
            title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.sectionHeading(),
          ),
        ),
      ],
    );
    final actionRow = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Text(
            actionLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.cardSubtitle(
              color: tint,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(width: 2),
        Icon(Icons.chevron_right_rounded, size: 18, color: tint),
      ],
    );

    final textScale = MediaQuery.textScalerOf(context).scale(1).clamp(1.0, 2.0);
    if (textScale > 1.35) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          titleRow,
          const SizedBox(height: 6),
          actionRow,
        ],
      );
    }
    return Row(
      children: [
        Expanded(child: titleRow),
        const SizedBox(width: 10),
        Flexible(child: actionRow),
      ],
    );
  }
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
    final accent = AppTheme.accentPrimary;
    final review = state == null ? null : ProjectAnalytics.fromState(state!);
    final preview = review == null
        ? const <ProjectReview>[]
        : review.previewProjects.take(2).toList();
    final accents = state == null
        ? const <String, Color>{}
        : analyticsProjectAccents(state!.projects);
    final leadAccent = preview.isNotEmpty
        ? (accents[preview.first.project.id] ??
            parseProjectHexColor(preview.first.project.colorHex))
        : accent;
    final totalTasks = review?.total ?? 0;

    return _ProgressFlagshipShell(
      accent: leadAccent,
      showSheen: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onOpenAll,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: _ProgressCardHeader(
                icon: Icons.folder_copy_outlined,
                iconAccent: leadAccent,
                title: 'Projects',
                actionLabel: 'View all projects',
              ),
            ),
          ),
          if (review != null && totalTasks > 0) ...[
            const SizedBox(height: 12),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 800),
              curve: Curves.easeOutCubic,
              builder: (context, anim, _) => ClipRRect(
                borderRadius: BorderRadius.circular(5),
                child: SizedBox(
                  height: 6,
                  child: Stack(
                    children: [
                      Container(
                        color: AppTheme.inkForeground
                            .withValues(alpha: isDark ? 0.10 : 0.07),
                      ),
                      Row(
                        children: [
                          for (final item in review.projects)
                            if (item.completed > 0)
                              Expanded(
                                flex: math.max(
                                    1,
                                    ((item.completed / totalTasks) * 100 * anim)
                                        .round()),
                                child: Container(
                                  margin: const EdgeInsets.only(right: 2),
                                  color: accents[item.project.id] ??
                                      parseProjectHexColor(
                                          item.project.colorHex),
                                ),
                              ),
                          if (review.remaining > 0)
                            Expanded(
                              flex: math.max(
                                  1,
                                  ((review.remaining / totalTasks) * 100)
                                      .round()),
                              child: const SizedBox.shrink(),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (hasError)
            Text(
              'Project review is temporarily unavailable',
              style: AppTypography.cardTitle(fontSize: 14),
            )
          else if (review == null)
            Text(
              'Loading your review…',
              style: AppTypography.cardTitle(fontSize: 14),
            )
          else if (preview.isEmpty) ...[
            Text(
              'Start your next study project',
              style: AppTypography.cardTitle(fontSize: 14),
            ),
            const SizedBox(height: 4),
            Text(
              'Group syllabus topics or checklists under a clear goal.',
              style: AppTypography.cardSubtitle(fontSize: 12),
            ),
            const SizedBox(height: 10),
            TextButton.icon(
              onPressed: onCreateProject,
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                minimumSize: const Size(0, 34),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Create a project'),
            ),
          ] else
            Column(
              children: [
                for (var i = 0; i < preview.length; i++) ...[
                  if (i > 0) const SizedBox(height: 10),
                  _ProjectPreviewRow(
                    review: preview[i],
                    accent: accents[preview[i].project.id] ??
                        parseProjectHexColor(preview[i].project.colorHex),
                    onTap: () => onOpenProject(preview[i].project.id),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _ProjectPreviewRow extends StatelessWidget {
  final ProjectReview review;
  final Color accent;
  final VoidCallback onTap;

  const _ProjectPreviewRow({
    required this.review,
    required this.accent,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final stateLabel = review.previewStateLabel;
    final isUrgent = review.attentionLevel == 0;
    final isDueSoon = !review.isComplete &&
        review.daysUntilDeadline != null &&
        review.daysUntilDeadline! >= 0 &&
        review.daysUntilDeadline! <= 3;
    final badgeColor = isUrgent
        ? TasksTheme.priorityP1
        : isDueSoon
            ? accent
            : AppTheme.mutedText;

    return Semantics(
      button: true,
      label: '${review.project.displayName}, $stateLabel',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Color.lerp(
              AppTheme.cardBackground,
              accent,
              isDark ? 0.14 : 0.06,
            ),
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: accent.withValues(alpha: isDark ? 0.24 : 0.14),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: accent.withValues(alpha: isDark ? 0.22 : 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: review.project.subjectId?.isNotEmpty == true
                          ? SubjectSketchIcon(
                              subjectId: review.project.subjectId!,
                              size: 20,
                              color: accent,
                            )
                          : Icon(Icons.menu_book_rounded,
                              size: 17, color: accent),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      review.project.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.cardTitle(fontSize: 14.5),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3.5),
                    decoration: BoxDecoration(
                      color: badgeColor
                          .withValues(alpha: isDark ? 0.20 : 0.10),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      stateLabel,
                      style: AppTypography.cardSubtitle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: badgeColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 2),
                  Icon(Icons.chevron_right_rounded,
                      size: 16, color: accent.withValues(alpha: 0.78)),
                ],
              ),
              if (review.total > 0) ...[
                const SizedBox(height: 10),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.0, end: review.progress.clamp(0.0, 1.0)),
                  duration: const Duration(milliseconds: 680),
                  curve: Curves.easeOutCubic,
                  builder: (context, val, _) => ClipRRect(
                    borderRadius: BorderRadius.circular(5),
                    child: LinearProgressIndicator(
                      value: val,
                      minHeight: 5,
                      color: accent,
                      backgroundColor: accent.withValues(alpha: 0.16),
                    ),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 6),
                Text(
                  'No tasks yet',
                  style: AppTypography.cardSubtitle(fontSize: 11.5),
                ),
              ],
            ],
          ),
        ),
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
    final accent = AppTheme.accentPrimary;
    final latestCompleted = review?.latestCompleted;
    final nextScheduled = review?.nextScheduled;
    final hasRows = latestCompleted != null || nextScheduled != null;
    final scheduledTotal = review?.scheduledToday.length ?? 0;
    final scheduledDone = review == null
        ? 0
        : review!.scheduledToday.where((t) => t.isCompleted).length;

    return _ProgressFlagshipShell(
      accent: accent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onOpenDailyTasks,
            borderRadius: BorderRadius.circular(12),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: _ProgressCardHeader(
                icon: Icons.task_alt_rounded,
                iconAccent: accent,
                title: 'Tasks',
                actionLabel: 'View task activity',
              ),
            ),
          ),
          if (scheduledTotal > 0) ...[
            const SizedBox(height: 12),
            TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.0, end: 1.0),
              duration: const Duration(milliseconds: 760),
              curve: Curves.easeOutCubic,
              builder: (context, anim, _) {
                final count = scheduledTotal.clamp(1, 12);
                final litCount = scheduledTotal <= 12
                    ? scheduledDone
                    : ((scheduledDone / scheduledTotal) * count).round();
                return Row(
                  children: [
                    for (var i = 0; i < count; i++) ...[
                      if (i > 0) const SizedBox(width: 4),
                      Expanded(
                        child: Container(
                          height: i < litCount ? 8 : 6,
                          decoration: BoxDecoration(
                            color: i < litCount
                                ? accent.withValues(alpha: 0.3 + 0.7 * anim)
                                : AppTheme.inkForeground
                                    .withValues(alpha: isDark ? 0.11 : 0.07),
                            borderRadius: BorderRadius.circular(4),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ],
          const SizedBox(height: 14),
          if (hasError)
            Text(
              'Task review is temporarily unavailable',
              style: AppTypography.cardTitle(fontSize: 14),
            )
          else if (state == null || review == null)
            Text(
              'Loading task review…',
              style: AppTypography.cardTitle(fontSize: 14),
            )
          else if (!hasRows)
            InkWell(
              onTap: onOpenDailyTasks,
              borderRadius: BorderRadius.circular(12),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'No tasks scheduled today',
                      style: AppTypography.cardTitle(fontSize: 14),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Tap to review recent completions and upcoming tasks.',
                      style: AppTypography.cardSubtitle(fontSize: 12),
                    ),
                  ],
                ),
              ),
            )
          else
            Column(
              children: [
                if (latestCompleted != null)
                  _TaskPreviewRow(
                    icon: Icons.check_rounded,
                    iconColor: accent,
                    prefix: 'Finished',
                    task: latestCompleted,
                    state: state!,
                    trailingText: DateFormat('d MMM')
                        .format(latestCompleted.completedAt!),
                    isCompletedRow: true,
                    onTap: () => onOpenTask(latestCompleted.id),
                  ),
                if (latestCompleted != null && nextScheduled != null)
                  const SizedBox(height: 10),
                if (nextScheduled != null)
                  _TaskPreviewRow(
                    icon: review!.isNextScheduledOverdue
                        ? Icons.flag_outlined
                        : Icons.radio_button_unchecked_rounded,
                    iconColor: review!.isNextScheduledOverdue
                        ? TasksTheme.priorityP1
                        : accent,
                    prefix: review!.isNextScheduledOverdue
                        ? 'Overdue'
                        : 'Up next',
                    task: nextScheduled,
                    state: state!,
                    trailingText: _dueBadge(
                      nextScheduled,
                      state!.dayStartHour,
                      review!.now ?? DateTime.now(),
                    ),
                    isOverdue: review!.isNextScheduledOverdue,
                    onTap: () => onOpenTask(nextScheduled.id),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  String _dueBadge(TaskItem task, int dayStartHour, DateTime now) {
    if (task.isDueToday(dayStartHour, now)) return 'Today';
    if (task.isDueTomorrow(dayStartHour, now)) return 'Tomorrow';
    if (task.dueDate == null) return '';
    return DateFormat('d MMM').format(task.dueDate!);
  }
}

class _TaskPreviewRow extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String prefix;
  final TaskItem task;
  final TasksHubState state;
  final String trailingText;
  final bool isCompletedRow;
  final bool isOverdue;
  final VoidCallback onTap;

  const _TaskPreviewRow({
    required this.icon,
    required this.iconColor,
    required this.prefix,
    required this.task,
    required this.state,
    required this.trailingText,
    this.isCompletedRow = false,
    this.isOverdue = false,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final project =
        task.projectId == null ? null : state.projectById(task.projectId!);
    final subtitle = project == null
        ? null
        : '${project.displayName}${project.isArchived ? ' · Archived' : ''}';
    return Semantics(
      button: true,
      label: '$prefix: ${task.title}',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: AppTheme.inkForeground
                .withValues(alpha: isDark ? 0.06 : 0.035),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isOverdue
                  ? TasksTheme.priorityP1.withValues(alpha: isDark ? 0.30 : 0.20)
                  : AppTheme.inkForeground
                      .withValues(alpha: isDark ? 0.08 : 0.05),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  color: iconColor.withValues(alpha: isDark ? 0.20 : 0.11),
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: 16, color: iconColor),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$prefix: ${task.title}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.cardTitle(
                        fontSize: 13.5,
                        color: isCompletedRow
                            ? AppTheme.mutedText
                            : AppTheme.inkForeground,
                        fontWeight:
                            isCompletedRow ? FontWeight.w500 : FontWeight.w600,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 1.5),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.cardSubtitle(fontSize: 11),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailingText.isNotEmpty) ...[
                const SizedBox(width: 8),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                  decoration: BoxDecoration(
                    color: (isOverdue
                            ? TasksTheme.priorityP1
                            : AppTheme.inkForeground)
                        .withValues(alpha: isDark ? 0.14 : 0.06),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    trailingText,
                    style: AppTypography.cardSubtitle(
                      fontSize: 10.5,
                      color: isOverdue
                          ? TasksTheme.priorityP1
                          : AppTheme.mutedText,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
              const SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded,
                  size: 16, color: AppTheme.mutedText),
            ],
          ),
        ),
      ),
    );
  }
}

// ── Focus Quick Stats Card ───────────────────────────────────────────────────
class _FocusDeepWorkCard extends StatelessWidget {
  final bool focusAvailable;
  final bool focusHasError;
  final String focusUnavailableLabel;
  final int todayFocusSecs;
  final int todaySessions;
  final int weekFocusSecs;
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
    required this.dailyFocusSeries,
    required this.activeSessionSecs,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final accent = AppTheme.accentPrimary;
    final hasRecordedToday = focusAvailable && todaySessions > 0;
    final hasActiveSession = activeSessionSecs > 0;
    final peak = dailyFocusSeries.fold<int>(1, (a, b) => b > a ? b : a);

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24),
      child: _ProgressFlagshipShell(
        accent: accent,
        featured: true,
        backgroundOverlay: dailyFocusSeries.isNotEmpty
            ? Positioned.fill(
                child: IgnorePointer(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0.0, end: 1.0),
                    duration: const Duration(milliseconds: 900),
                    curve: Curves.easeOutCubic,
                    builder: (context, anim, _) => CustomPaint(
                      painter: _FocusWaveAccentPainter(
                        accent: accent,
                        anim: anim,
                        isDark: isDark,
                      ),
                    ),
                  ),
                ),
              )
            : null,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ProgressCardHeader(
              icon: Icons.timelapse_rounded,
              iconAccent: accent,
              title: 'Focus',
              actionLabel: 'View focus review',
            ),
            const SizedBox(height: 14),
            if (!focusAvailable)
              Text(
                focusHasError
                    ? 'Focus review is temporarily unavailable'
                    : focusUnavailableLabel,
                style: AppTypography.cardTitle(fontSize: 14),
              )
            else if (!hasRecordedToday) ...[
              Text(
                'No focus recorded today',
                style: AppTypography.cardTitle(fontSize: 15),
              ),
              const SizedBox(height: 4),
              Text(
                weekFocusSecs > 0
                    ? '${AnalyticsScreen._formatDuration(weekFocusSecs)} recorded in the last 7 study days'
                    : 'Start a session or review your study log.',
                style: AppTypography.cardSubtitle(fontSize: 12),
              ),
            ] else ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    AnalyticsScreen._formatDuration(todayFocusSecs),
                    style: AppTypography.metricValue(
                      fontSize: 32,
                      color: AppTheme.inkForeground,
                    ).copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'today · $todaySessions ${todaySessions == 1 ? 'session' : 'sessions'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTypography.cardSubtitle(fontSize: 13),
                    ),
                  ),
                ],
              ),
              if (weekFocusSecs > todayFocusSecs) ...[
                const SizedBox(height: 4),
                Text(
                  '${AnalyticsScreen._formatDuration(weekFocusSecs)} in the last 7 study days',
                  style: AppTypography.cardSubtitle(fontSize: 12),
                ),
              ],
            ],
            if (focusAvailable && dailyFocusSeries.any((s) => s > 0)) ...[
              const SizedBox(height: 14),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0.0, end: 1.0),
                duration: const Duration(milliseconds: 780),
                curve: Curves.easeOutCubic,
                builder: (context, anim, _) => SizedBox(
                  height: 30,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < dailyFocusSeries.length; i++) ...[
                        if (i > 0) const SizedBox(width: 5),
                        Expanded(
                          child: Container(
                            height: dailyFocusSeries[i] == 0
                                ? 3
                                : ((6 + 22 * (dailyFocusSeries[i] / peak)) *
                                        anim)
                                    .clamp(3.0, 28.0),
                            decoration: BoxDecoration(
                              gradient: dailyFocusSeries[i] == 0
                                  ? null
                                  : LinearGradient(
                                      begin: Alignment.topCenter,
                                      end: Alignment.bottomCenter,
                                      colors: [
                                        i == dailyFocusSeries.length - 1
                                            ? Color.lerp(
                                                accent, Colors.white, 0.25)!
                                            : accent.withValues(alpha: 0.65),
                                        accent.withValues(alpha: 0.22),
                                      ],
                                    ),
                              color: dailyFocusSeries[i] == 0
                                  ? AppTheme.inkForeground
                                      .withValues(alpha: isDark ? 0.10 : 0.07)
                                  : null,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            if (hasActiveSession) ...[
              const SizedBox(height: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: accent.withValues(alpha: isDark ? 0.20 : 0.10),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: accent.withValues(alpha: isDark ? 0.30 : 0.18),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6.5,
                      height: 6.5,
                      decoration: BoxDecoration(
                        color: accent,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Text(
                        'Active session: ${AnalyticsScreen._formatDuration(activeSessionSecs)} (unsaved)',
                        style: AppTypography.cardSubtitle(
                          fontSize: 11.5,
                          color: accent,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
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

/// Shared CKPT-264 theme-harmonious tinted-glass shell for Progress hub cards.
class _ProgressFlagshipShell extends StatelessWidget {
  final Color accent;
  final Widget child;
  final bool featured;
  final bool showSheen;
  final Widget? backgroundOverlay;

  const _ProgressFlagshipShell({
    required this.accent,
    required this.child,
    this.featured = false,
    this.showSheen = false,
    this.backgroundOverlay,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final base = AppTheme.cardBackground;
    final top = Color.lerp(
        base, accent, featured ? (isDark ? 0.22 : 0.10) : (isDark ? 0.12 : 0.045))!;
    final bottom = isDark
        ? Color.lerp(base, Colors.black, featured ? 0.16 : 0.10)!
        : Color.lerp(base, accent, featured ? 0.03 : 0.01)!;

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        border: Border.all(
          color: featured
              ? accent.withValues(alpha: isDark ? 0.30 : 0.20)
              : AppTheme.inkForeground
                  .withValues(alpha: isDark ? 0.11 : 0.075),
          width: 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: (featured ? accent : Colors.black)
                .withValues(alpha: isDark ? 0.20 : 0.055),
            blurRadius: featured ? 24 : 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(23),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [top, bottom],
            ),
          ),
          child: Stack(
            children: [
              // Ambient corner halo
              Positioned(
                top: -40,
                right: -30,
                child: IgnorePointer(
                  child: Container(
                    width: 140,
                    height: 140,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          accent.withValues(alpha: isDark ? 0.22 : 0.11),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (backgroundOverlay != null) backgroundOverlay!,
              if (showSheen)
                Positioned.fill(
                  child: IgnorePointer(
                    child: TweenAnimationBuilder<double>(
                      tween: Tween(begin: -1.4, end: 1.8),
                      duration: const Duration(milliseconds: 950),
                      curve: Curves.easeOutCubic,
                      builder: (context, x, _) => DecoratedBox(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment(x - 0.35, -1.0),
                            end: Alignment(x + 0.35, 1.0),
                            colors: [
                              Colors.transparent,
                              Colors.white
                                  .withValues(alpha: isDark ? 0.06 : 0.18),
                              Colors.transparent,
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              Material(
                color: Colors.transparent,
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: child,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FocusWaveAccentPainter extends CustomPainter {
  final Color accent;
  final double anim;
  final bool isDark;

  _FocusWaveAccentPainter({
    required this.accent,
    required this.anim,
    required this.isDark,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, size.height * 0.72)
      ..cubicTo(
        size.width * 0.28,
        size.height * (0.56 - 0.08 * anim),
        size.width * 0.62,
        size.height * (0.86 - 0.10 * anim),
        size.width,
        size.height * 0.58,
      );
    final fill = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      fill,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            accent.withValues(alpha: isDark ? 0.14 : 0.07),
            Colors.transparent,
          ],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = accent.withValues(alpha: (isDark ? 0.22 : 0.14) * anim)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.4,
    );
  }

  @override
  bool shouldRepaint(covariant _FocusWaveAccentPainter old) =>
      old.anim != anim || old.accent != accent;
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
