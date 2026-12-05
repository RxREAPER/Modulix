import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../models/task_item.dart';
import '../../models/project_analytics.dart';
import '../../models/task_analytics.dart';
import '../../models/focus_analytics.dart';
import '../../models/progress_activity.dart';
import '../../models/user_rank.dart';
import '../../providers/app_state_provider.dart';
import '../../providers/tasks_hub_provider.dart';
import '../../providers/time_log_provider.dart';
import '../../providers/leaderboard_provider.dart';
import '../../services/metrics_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/heatmap_calendar.dart';
import '../../widgets/profile/profile_customization.dart';
import '../../widgets/animations/page_entrance.dart';
import '../../widgets/animations/rolling_digit_text.dart';
import '../../widgets/animations/apple_pressable.dart';
import '../../services/tour/app_tour_controller.dart';
import '../../widgets/errors/app_error_state_view.dart';
import '../../widgets/loading/app_shimmer.dart';
import '../../widgets/analytics/animated_trophy.dart';

class AnalyticsScreen extends ConsumerWidget {
  const AnalyticsScreen({super.key});

  static String _formatDuration(int seconds) =>
      FocusAnalytics.formatDuration(seconds);

  static Map<String, int> _aggregateDailyCompleted(
    Map<String, dynamic> completedItems, [
    int dayStartHour = 5,
  ]) {
    final map = <String, int>{};
    for (final val in completedItems.values) {
      DateTime? dt;
      if (val is String && val.isNotEmpty) {
        dt = DateTime.tryParse(val);
      } else if (val is Map && val['date'] != null) {
        dt = DateTime.tryParse(val['date'].toString());
      }
      if (dt != null && !dt.isAfter(DateTime.now())) {
        final key = MetricsService.todayKey(dayStartHour, dt.toLocal());
        map[key] = (map[key] ?? 0) + 1;
      }
    }
    return map;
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
    final tasksHub = ref.watch(tasksHubProvider);
    final tasksHubState = tasksHub.hasError ? null : tasksHub.valueOrNull;
    final leaderboardState = ref.watch(leaderboardProvider);
    final dailyStanding = leaderboardState.userDailyStanding;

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
    final totalFocusSecs = focusReview.totalSeconds;

    // Tasks and the detail page use the same Tasks Hub review.
    final taskReview =
        tasksHubState == null ? null : TaskAnalytics.fromState(tasksHubState);
    final scheduled = taskReview?.scheduledToday ?? const <TaskItem>[];
    final totalTasks = scheduled.length;
    final doneTasks = scheduled.where((task) => task.isCompleted).length;
    final pendingTasks = totalTasks - doneTasks;
    final double tasksProgress = totalTasks > 0 ? doneTasks / totalTasks : 0.0;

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
      body: FadeSlideEntrance(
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
              onTap: () => context.push('/analytics/plan-insights'),
            ),

            const SizedBox(height: 18),

            // 2. Today's Focus Tasks Section (Reference Image 1 soft pastel pills)
            _TodayFocusTasksSection(
              key: TourTargetRegistry.keyFor(TourTargetId.analyticsTasksHub),
              available: tasksHubState != null,
              hasError: tasksHub.hasError,
              tasksProgress: tasksProgress,
              totalTasks: totalTasks,
              doneTasks: doneTasks,
              pendingTasks: pendingTasks,
              overdueCount: taskReview?.overdue.length ?? 0,
              onOpenDailyTasks: () =>
                  context.push('/analytics/tasks-analytics'),
            ),

            const SizedBox(height: 18),

            // 3. Focus & Deep Work Quick Stats Card
            _FocusDeepWorkCard(
              key: TourTargetRegistry.keyFor(TourTargetId.analyticsFocusHub),
              focusAvailable: focusAvailable,
              focusUnavailableLabel: focusUnavailableLabel,
              todayFocusSecs: todayFocusSecs,
              todaySessions: todayFocusSessions,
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
            ),

            const SizedBox(height: 18),

            // ── 19-Subject Mastery & Completion Breakdown ───────────────────
            _SubjectMasteryHeroBanner(
              onTap: () => context.push('/analytics/subject-mastery'),
            ),
          ],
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

class _ProjectsProgressCard extends StatelessWidget {
  const _ProjectsProgressCard(
      {super.key,
      required this.state,
      required this.hasError,
      required this.onTap});
  final TasksHubState? state;
  final bool hasError;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final review = state == null ? null : ProjectAnalytics.fromState(state!);
    final total = review?.total ?? 0;
    final done = review?.completed ?? 0;
    final insight = review == null
        ? (hasError
            ? 'Project review is temporarily unavailable'
            : 'Loading your review…')
        : review.projects.isEmpty
            ? 'Start your next study project'
            : review.overdue > 0
                ? '${review.overdue} overdue ${review.overdue == 1 ? 'task needs' : 'tasks need'} attention'
                : review.needsSetup > 0
                    ? '${review.needsSetup} ${review.needsSetup == 1 ? 'project needs' : 'projects need'} a first task'
                    : review.remaining == 0
                        ? 'All project tasks are complete'
                        : '${review.remaining} ${review.remaining == 1 ? 'task' : 'tasks'} left to move forward';
    Widget metric(String value, String label) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(value, style: AppTypography.metricValue(fontSize: 23)),
              const SizedBox(height: 3),
              Text(label, style: AppTypography.cardSubtitle(fontSize: 11))
            ]);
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
                  border: Border.all(color: AppTheme.borderLight)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                          child: Text('Projects',
                              style: AppTypography.sectionHeading())),
                      if (total > 0)
                        Text('$done/$total done',
                            style: AppTypography.cardMeta()),
                      const SizedBox(width: 8),
                      Icon(Icons.chevron_right_rounded,
                          color: AppTheme.mutedText)
                    ]),
                    const SizedBox(height: 12),
                    Text(insight, style: AppTypography.cardTitle(fontSize: 14)),
                    if (review != null && review.projects.isNotEmpty) ...[
                      const SizedBox(height: 18),
                      Wrap(spacing: 30, runSpacing: 14, children: [
                        metric('${review.projects.length}', 'Active projects'),
                        metric('${review.completedLastSevenDays}',
                            'Done in 7 days'),
                        metric('${review.remaining}', 'Tasks left'),
                      ]),
                    ],
                  ])),
        ));
  }
}

class _TodayFocusTasksSection extends StatelessWidget {
  final bool available;
  final bool hasError;
  final double tasksProgress;
  final int totalTasks;
  final int doneTasks;
  final int pendingTasks;
  final int overdueCount;
  final VoidCallback onOpenDailyTasks;

  const _TodayFocusTasksSection({
    super.key,
    required this.available,
    required this.hasError,
    required this.tasksProgress,
    required this.totalTasks,
    required this.doneTasks,
    required this.pendingTasks,
    required this.overdueCount,
    required this.onOpenDailyTasks,
  });

  @override
  Widget build(BuildContext context) => _ProgressInsightCard(
        title: 'Tasks',
        detail: !available
            ? (hasError
                ? 'Task review is temporarily unavailable'
                : 'Loading task review…')
            : totalTasks == 0
                ? 'No tasks scheduled today'
                : '$doneTasks of $totalTasks scheduled tasks complete',
        supporting: overdueCount == 0
            ? (pendingTasks > 0 ? '$pendingTasks remaining today' : null)
            : '$overdueCount overdue${pendingTasks > 0 ? ' · $pendingTasks remaining today' : ''}',
        progress: totalTasks == 0 ? null : tasksProgress,
        onTap: onOpenDailyTasks,
      );
}

class _ProgressInsightCard extends StatelessWidget {
  const _ProgressInsightCard(
      {required this.title,
      required this.detail,
      required this.supporting,
      required this.progress,
      required this.onTap});
  final String title;
  final String detail;
  final String? supporting;
  final double? progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
        color: AppTheme.cardBackground,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: AppTheme.borderLight)),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: Text(title,
                        style: AppTheme.headingStyle(fontSize: 21))),
                Icon(Icons.chevron_right_rounded, color: AppTheme.mutedText),
              ]),
              const SizedBox(height: 8),
              Text(detail,
                  style: TextStyle(
                      color: AppTheme.inkForeground,
                      fontSize: 13,
                      fontWeight: FontWeight.w600)),
              if (supporting != null) ...[
                const SizedBox(height: 4),
                Text(supporting!,
                    style: TextStyle(color: AppTheme.mutedText, fontSize: 12)),
              ],
              if (progress != null) ...[
                const SizedBox(height: 14),
                ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                        value: progress!.clamp(0.0, 1.0),
                        minHeight: 4,
                        color: AppTheme.accentPrimary,
                        backgroundColor:
                            AppTheme.accentPrimary.withValues(alpha: 0.12))),
              ],
            ]),
          ),
        ),
      );
}

// ── Focus & Deep Work Quick Stats Card ───────────────────────────────────────
class _FocusDeepWorkCard extends StatelessWidget {
  final bool focusAvailable;
  final String focusUnavailableLabel;
  final int todayFocusSecs;
  final int todaySessions;
  final VoidCallback onTap;

  const _FocusDeepWorkCard({
    super.key,
    required this.focusAvailable,
    required this.focusUnavailableLabel,
    required this.todayFocusSecs,
    required this.todaySessions,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = AppTheme.current.isDark;
    final displayDuration =
        !focusAvailable ? '—' : AnalyticsScreen._formatDuration(todayFocusSecs);

    return ApplePressable(
      onTap: onTap,
      pressedScale: 0.98,
      borderRadius: BorderRadius.circular(24),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(24),
          gradient: LinearGradient(
            colors: isDark
                ? [
                    const Color(0xFF0F172A),
                    const Color(0xFF1E1B4B),
                  ]
                : [
                    const Color(0xFF1E293B),
                    const Color(0xFF0F172A),
                  ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          border: Border.all(
            color: Colors.white.withValues(alpha: isDark ? 0.08 : 0.12),
            width: 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF0F172A).withValues(alpha: 0.25),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top row: label and review link
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                    child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Icon(
                        Icons.timer_outlined,
                        color: Color(0xFF67E8F9),
                        size: 15,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Flexible(
                        child: Text(
                      'Focus & Pomodoro Log',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.5,
                        color: Colors.white.withValues(alpha: 0.85),
                      ),
                    )),
                  ],
                )),
                const Icon(Icons.arrow_outward_rounded,
                    color: Color(0xFF67E8F9), size: 20),
              ],
            ),

            const SizedBox(height: 14),

            // Big Bold Time Display
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  displayDuration,
                  style: const TextStyle(
                    fontSize: 34,
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.5,
                    color: Colors.white,
                    height: 1.0,
                  ),
                ),
                const SizedBox(width: 10),
                Text(
                  !focusAvailable
                      ? focusUnavailableLabel
                      : todaySessions > 0
                          ? '$todaySessions session${todaySessions == 1 ? '' : 's'}'
                          : '0 sessions today',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: Colors.white.withValues(alpha: 0.60),
                  ),
                ),
              ],
            ),
          ],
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

/// Distinct, non-card special edition box for the Focus Leaderboard Arena.
class _FocusLeaderboardSpecialBox extends StatelessWidget {
  final UserStanding dailyStanding;
  final VoidCallback onTap;

  const _FocusLeaderboardSpecialBox({
    required this.dailyStanding,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ApplePressable(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFF0F172A), // Deep Slate 900
              Color(0xFF1E1B4B), // Royal Indigo 950
              Color(0xFF020617), // Midnight Slate 950
            ],
            stops: [0.0, 0.55, 1.0],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: const Color(0xFF6366F1).withValues(alpha: 0.55),
            width: 1.4,
          ),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF6366F1).withValues(alpha: 0.22),
              blurRadius: 16,
              offset: const Offset(0, 5),
            ),
            BoxShadow(
              color: const Color(0xFFF59E0B).withValues(alpha: 0.10),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Live Feature Indicator & Trophy
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                    child: Row(
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: const BoxDecoration(
                        color: Color(0xFF10B981), // Emerald pulse
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Color(0xFF10B981),
                            blurRadius: 6,
                            spreadRadius: 1.5,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Flexible(
                        child: Text(
                      'FOCUS LEADERBOARD',
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 11.0,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.3,
                        color: Color(0xFF38BDF8), // Electric cyan
                      ),
                    )),
                  ],
                )),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CheerfulAnimatedTrophy(
                      rank: dailyStanding.rank > 0 && dailyStanding.rank <= 3
                          ? dailyStanding.rank
                          : 1,
                      size: 28,
                    ),
                    const SizedBox(width: 8),
                    Icon(
                      Icons.arrow_forward_ios_rounded,
                      size: 13,
                      color: Colors.white.withValues(alpha: 0.45),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Middle: Metrics Dashboard (3-Column Vault Grid)
            Row(
              children: [
                // Daily Rank
                Expanded(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                        width: 0.8,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'DAILY RANK',
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: Colors.white.withValues(alpha: 0.5),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          dailyStanding.rank > 0
                              ? '#${dailyStanding.rank}'
                              : '—',
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 19,
                            fontWeight: FontWeight.w900,
                            color: Color(0xFFFBBF24), // Vibrant gold
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Career Level
                Expanded(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                        width: 0.8,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'CAREER TIER',
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: Colors.white.withValues(alpha: 0.5),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          dailyStanding.level.shortCode,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFFE2E8F0),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),

                // Studied Time
                Expanded(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(9),
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.08),
                        width: 0.8,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'TODAY',
                          style: TextStyle(
                            fontSize: 8.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.5,
                            color: Colors.white.withValues(alpha: 0.5),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          dailyStanding.formattedDuration,
                          style: const TextStyle(
                            fontFamily: 'monospace',
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF38BDF8),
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
      ),
    );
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
