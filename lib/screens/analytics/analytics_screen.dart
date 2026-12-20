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

  const _ProgressCardHeader({
    required this.title,
    required this.actionLabel,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 4,
        children: [
          Text(title, style: AppTypography.sectionHeading()),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  actionLabel,
                  style: AppTypography.cardSubtitle(
                    color: AppTheme.accentPrimary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded,
                  size: 18, color: AppTheme.accentPrimary),
            ],
          ),
        ],
      ),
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
    final review = state == null ? null : ProjectAnalytics.fromState(state!);
    final preview =
        review == null ? const <ProjectReview>[] : review.previewProjects.take(2).toList();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onOpenAll,
            borderRadius: BorderRadius.circular(10),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 2),
              child: _ProgressCardHeader(
                title: 'Projects',
                actionLabel: 'View all projects',
              ),
            ),
          ),
          const SizedBox(height: 12),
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
                  if (i > 0)
                    Divider(
                        height: 16,
                        color: AppTheme.borderLight.withValues(alpha: 0.7)),
                  _ProjectPreviewRow(
                    review: preview[i],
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
  final VoidCallback onTap;

  const _ProjectPreviewRow({required this.review, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final hex = review.project.colorHex.replaceAll('#', '');
    final parsed = hex.length == 6 ? int.tryParse('FF$hex', radix: 16) : null;
    final dotColor = parsed == null ? AppTheme.accentPrimary : Color(parsed);
    final stateLabel = review.previewStateLabel;
    final isUrgent = review.attentionLevel == 0;
    final isDueSoon = !review.isComplete &&
        review.daysUntilDeadline != null &&
        review.daysUntilDeadline! >= 0 &&
        review.daysUntilDeadline! <= 3;

    return Semantics(
      button: true,
      label: '${review.project.displayName}, $stateLabel',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: dotColor,
                      shape: BoxShape.circle,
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
                  const SizedBox(width: 10),
                  Text(
                    stateLabel,
                    style: AppTypography.cardSubtitle(
                      fontSize: 12,
                      fontWeight:
                          isUrgent || isDueSoon ? FontWeight.w600 : FontWeight.w500,
                      color: isUrgent
                          ? TasksTheme.priorityP1
                          : isDueSoon
                              ? AppTheme.accentPrimary
                              : AppTheme.mutedText,
                    ),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right_rounded,
                      size: 16, color: AppTheme.mutedText),
                ],
              ),
              if (review.total > 0) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: LinearProgressIndicator(
                    value: review.progress,
                    minHeight: 4,
                    color: dotColor,
                    backgroundColor: dotColor.withValues(alpha: 0.14),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 4),
                Padding(
                  padding: const EdgeInsets.only(left: 18),
                  child: Text(
                    'No tasks yet',
                    style: AppTypography.cardSubtitle(fontSize: 11.5),
                  ),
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
    final latestCompleted = review?.latestCompleted;
    final nextScheduled = review?.nextScheduled;
    final hasRows = latestCompleted != null || nextScheduled != null;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.cardBackground,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderLight),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onOpenDailyTasks,
            borderRadius: BorderRadius.circular(10),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 2),
              child: _ProgressCardHeader(
                title: 'Tasks',
                actionLabel: 'View task activity',
              ),
            ),
          ),
          const SizedBox(height: 12),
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
              borderRadius: BorderRadius.circular(10),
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
                    icon: Icons.check_circle_outline_rounded,
                    iconColor: AppTheme.accentPrimary,
                    prefix: 'Finished',
                    task: latestCompleted,
                    state: state!,
                    trailingText: DateFormat('d MMM')
                        .format(latestCompleted.completedAt!),
                    isCompletedRow: true,
                    onTap: () => onOpenTask(latestCompleted.id),
                  ),
                if (latestCompleted != null && nextScheduled != null)
                  Divider(
                      height: 16,
                      color: AppTheme.borderLight.withValues(alpha: 0.7)),
                if (nextScheduled != null)
                  _TaskPreviewRow(
                    icon: review!.isNextScheduledOverdue
                        ? Icons.flag_outlined
                        : Icons.radio_button_unchecked_rounded,
                    iconColor: review!.isNextScheduledOverdue
                        ? TasksTheme.priorityP1
                        : AppTheme.mutedText,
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
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(icon, size: 17, color: iconColor),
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
                        fontSize: 14,
                        color: isCompletedRow
                            ? AppTheme.mutedText
                            : AppTheme.inkForeground,
                        fontWeight:
                            isCompletedRow ? FontWeight.w500 : FontWeight.w600,
                      ),
                    ),
                    if (subtitle != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTypography.cardSubtitle(fontSize: 11.5),
                      ),
                    ],
                  ],
                ),
              ),
              if (trailingText.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  trailingText,
                  style: AppTypography.cardSubtitle(
                    fontSize: 11.5,
                    color: isOverdue ? TasksTheme.priorityP1 : AppTheme.mutedText,
                    fontWeight: isOverdue ? FontWeight.w600 : FontWeight.w500,
                  ),
                ),
              ],
              const SizedBox(width: 4),
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(Icons.chevron_right_rounded,
                    size: 16, color: AppTheme.mutedText),
              ),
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
    required this.activeSessionSecs,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final hasRecordedToday = focusAvailable && todaySessions > 0;
    final hasActiveSession = activeSessionSecs > 0;

    return Material(
      color: AppTheme.cardBackground,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppTheme.borderLight),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const _ProgressCardHeader(
                title: 'Focus',
                actionLabel: 'View focus review',
              ),
              const SizedBox(height: 12),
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
                        fontSize: 30,
                        color: AppTheme.inkForeground,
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
                  const SizedBox(height: 6),
                  Text(
                    '${AnalyticsScreen._formatDuration(weekFocusSecs)} in the last 7 study days',
                    style: AppTypography.cardSubtitle(fontSize: 12),
                  ),
                ],
              ],
              if (hasActiveSession) ...[
                const SizedBox(height: 10),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: AppTheme.accentPrimary.withValues(alpha: 0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Active session: ${AnalyticsScreen._formatDuration(activeSessionSecs)} (unsaved)',
                    style: AppTypography.cardSubtitle(
                      fontSize: 11.5,
                      color: AppTheme.accentPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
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
