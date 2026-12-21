# Progress, analytics, streaks and leaderboard

## Data paths

`screens/analytics/analytics_screen.dart` composes Progress hub cards using the
living `_LivingHubStage` design (`docs/DESIGN_SYSTEM.md`, `CKPT-271`–`CKPT-272`):
zero nested sub-cards, breathing nebula/waves/motes, and distinct rotating
domain cores. `Projects` shows `done/total` across active projects, the most
urgent project status, a single proportional segmented completion ribbon, and
bare tappable color-dot chips linking to `project_insights_page.dart`
(`/analytics/project/:projectId`) or `projects_analytics_page.dart`
(`/analytics/plan-insights`). `Tasks` shows `scheduledDone/scheduledTotal`,
7-day delta or 30-day on-time rate, a 7-day completion bar strip, and bare
hairline whisper links (`Finished:` / `Up next:`) to
`task_analytics_detail_page.dart` (`/analytics/task/:taskId`) or
`daily_tasks_analytics_page.dart` (`/analytics/tasks-analytics`). `Focus`
shows today's recorded focus total (or 7-day total when `0m` today) against
`personalizationProvider.dailyFocusTargetMins` with 7-day equalizer bars
(separating any live active timer) and opens `focus_timer_analytics_page.dart`
(`/analytics/focus-analytics`). `focus_session_history_page.dart`
(`/analytics/focus-history`) renders minimalist tappable study-day cards (zero
activity-type microanalytics, zero duplicate button rows) with optional
`projectId` and `taskId` filters, clearable filter chips, and zero filter
leakage across entry points.

`models/project_analytics.dart` calculates active project task totals, overdue
work, deadline states (never marking complete projects overdue), recent
recorded activity, and seven study-day completion history. It groups tasks once
by project. `time_log_provider.dart` owns focus records; `projectFocusStatsProvider`
and `projectFocusTotalsProvider` use a single SQL `LEFT JOIN` aggregate matching
`FocusAnalytics.resolvedProjectId` so every session is counted strictly once
even when both `projectId` and `taskId` exist.

`TimeLog.taskId` (SQLite v8 `time_logs.task_id` and backup JSON) records
explicit task binding for future sessions across both custom and module tasks.
`FocusAnalytics.resolvedTaskId` uses `taskId` when present and falls back to
`topicId` only when it matches a known task ID or `topicType == 'task'`.
Historical module-task logs saved prior to `task_id` only carry
`topicId = moduleId` and `projectId`; they are included in Project focus totals
and history without fabricating Task-level links. Supabase migrations `20261220090858` and `20261220091257` added `time_logs.task_id`,
`time_logs.goal_id`, `study_goals`, and `user_personalization` (`daily_focus_target_mins`,
`preferred_study_days`, `chronotype`, `study_style`).

`models/task_analytics.dart` derives scheduled, remaining and overdue active
work plus timestamped completion activity, 30-day on-time rate, prior 7-day
delta, and daily heatmap buckets from Tasks Hub. The task review includes
standalone tasks, while project review counts project-linked work. Archived
tasks are excluded from active totals and included in dated history. The task
review lists dated completions, labeling archived project associations.

Analytics screens share `lib/widgets/analytics/analytics_kit.dart` (tinted-glass
`AnalyticsScaffold` / `AnalyticsSurface`, no top switcher bar, pure animated
bars via `KineticActivityChart` supporting `7D/14D/30D` with zero trend toggle,
tagless `HourlyRhythmCurve`, and distinct heroes: `AnalyticsRadialRing` on Focus,
`PortfolioHorizonBar` on Projects, `TaskChecklistPulse` on Tasks, and
`ProjectProgressRibbon` on Project Insights). `NeetConsistencyMatrix` applies
`preferredStudyDays` grace rest days, `dailyTargetMins` target-met badges, and
`isSelfStudyEdition` metric filtering. Progress and both linked reviews do not
fall back to legacy Daily Tasks.

Project review uses tinted-glass cards colored via `analyticsProjectAccents`
(`ProjectOverviewCard.accentsFor`), `Module`/`Self-Study` tags, pace badges,
and `MiniSparkline`. Pending projects appear before completed ones, ordered by
overdue work/deadline, setup needs and creation time. Empty projects are never
labelled complete. Tapping a card opens the minimalist `ProjectInsightsPage`
with `ProjectProgressRibbon`, 7-day bars, task counts, recorded focus, deadline,
and a single primary CTA reusing the task timer, workspace, and archive actions
without changing task completion records.

`MetricsService` owns study-day/week/month boundaries, syllabus metrics, daily
batch/ETA and streak calculations. `leaderboard_provider.dart` owns authenticated
rank fetch/state. `AnalyticsService` is Firebase event instrumentation, not the
user-facing analytics calculation engine. `BackendMetrics` is debug-only local
performance counters; do not describe either as the other.

Leaderboard lists use returned server rows only; empty and unavailable results
must not create peers or inferred ranks. Rank is shown only when the user appears
in the returned visible top 20; otherwise it is unavailable. The cloud's legacy
`yearly` scale is all-time, not a calendar-year total. Daily, weekly and monthly scores use each member’s configured study-day start
in India time (normally 05:00). Leaderboard reads do not write profile totals.
Scores derive from synced focus logs and a private historical baseline, rather
than editable profile aggregate columns. Logs are device-reported and can be
fabricated; scores are not proof of actual study. Production-backed leaderboard
and presence tests remain disabled until replaced by isolated fixtures.

`CKPT-274`–`CKPT-275` finalized `leaderboard_screen.dart`, `editorial_podium.dart`,
and `personal_standing_dock.dart` per `docs/DESIGN_SYSTEM.md`: unified
`FilmicMetalMeshBackground`, tinted-glass surfaces across light and dark Theme
Studio palettes, floor-grounded `2 | 1 | 3` monolith podium bars with full-column
tap targets, live IST reset countdown, `_MyClimbStrip` (gap behind `#N`),
floating `PersonalStandingDock` with real `gapToTop20Seconds`, `2px` relative
pack bars on ranks `4–20`, and an opaque tinted-glass Entry Inspector bottom
sheet showing strictly real fields. `YearTag` renders beside users when set,
with zero level/rank remnants, zero filter chips, and the former
`CommunityNamesStrip` removed completely.

## Progress consistency audit (pending device verification)

The Focus review, Progress overview and project attribution use saved positive,
non-future focus records. An active session is shown separately until saved.
The focus review displays exact durations, a selected-period total and active-day
indicator, and a three-session preview and a separate searchable history page grouped by study day.
The timeline uses lazy rendering and never deletes records. It links to the task
and project reviews; a linked session opens its project where available. The
Progress streak and consistency matrix combine dated video, QBank, notes, focus
and task activity, using the configured local study-day boundary. Subject review
includes QBank items stored in ordinary chapters and distinguishes unavailable
curriculum from an empty syllabus. Historical focus without a project ID remains
unattributed; it is not reconstructed from task titles.

Leaderboard periods use the server's India-time boundary, which can differ from
local Progress days while travelling. Leaderboard data can lag until offline
sessions sync, and client-reported sessions are not tamper-proof. The owner
chose to retain both offline and online sessions in rankings after review of
that limitation. Streak reminders use the same dated video, QBank, notes, focus and task
activity as Progress. They schedule seven dated one-shot alerts, skipping the
current study day when it already has activity and replenishing the horizon
when the app opens or records change. Alerts stop after seven days without an
app refresh. The Android plugin recalculates the first firing for a recurring
time-only alarm, so a later first date alone cannot safely skip today.

## Invariants and edge cases

- Use completion timestamps for historical completions. Ignore future completion
  times and report old records without timestamps rather than inventing dates.
- Project active totals and history across archived projects have different
  scopes. Make UI labels reflect those scopes.
- Project focus includes only explicitly attributed logs. General subject study
  stays outside project totals; old logs are not guessed into projects.
- Zero tasks/zero time must produce empty states, not NaN, infinity or fake 100%.
- Use configured study-day boundaries consistently, including before 05:00,
  week/month transitions, timezone changes and streak reset.
- Local focus totals, profile aggregates, RPC credit and leaderboard totals must
  not double count the same log. Server totals may include another device's logs.

Tests: `task_analytics_test.dart`, `task_review_navigation_test.dart`,
`project_analytics_test.dart`, `progress_analytics_backend_rules_test.dart`,
`progress_overhaul_test.dart`, `metrics_service_test.dart`, `leaderboard_test.dart`,
`domain4_pacing_engine_test.dart`, `domain6_analytics_sheets_test.dart` and analytics
widget tests. Device review needs before/after values from an actual temporary
task/focus session. A navigable analytics link alone is not analytics verification.
