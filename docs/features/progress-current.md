# Progress, analytics, streaks and leaderboard

## Data paths

`screens/analytics/analytics_screen.dart` composes Progress cards. Detail pages
cover project review, focus, task history, subject mastery and leaderboard.
`models/project_analytics.dart` calculates active project task totals, overdue
work and seven study-day completion history. It groups tasks once by project.
`time_log_provider.dart` owns focus records; project totals use SQL grouping and
an auto-disposed provider watching time-log changes, not repeated full Dart scans.

Project review uses the existing AppTypography, TasksTheme surfaces and subject
sketch artwork. Progress shows task totals and the most relevant project insight.
The review overview shows seven study-day completions, remaining active work and
lifetime focus attributed to active projects. Pending projects appear before
completed ones, ordered by overdue work/deadline, setup needs and creation time.
Empty projects are never labelled complete. Tapping a card opens a scrollable
insights sheet with actual task counts, recorded focus, deadline, a suggested
daily task pace where applicable, and the next task or completed task titles.
Actions reuse the existing task timer, quick-add and project routes; completed
projects can be archived without changing task completion records.

`MetricsService` owns study-day/week/month boundaries, syllabus metrics, daily
batch/ETA and streak calculations. `leaderboard_provider.dart` owns authenticated
rank fetch/state. `AnalyticsService` is Firebase event instrumentation, not the
user-facing analytics calculation engine. `BackendMetrics` is debug-only local
performance counters; do not describe either as the other.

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

Tests: `project_analytics_test.dart`, `progress_analytics_backend_rules_test.dart`,
`progress_overhaul_test.dart`, `metrics_service_test.dart`, `leaderboard_test.dart`,
`domain4_pacing_engine_test.dart`, `domain6_analytics_sheets_test.dart` and analytics
widget tests. Device review needs before/after values from an actual temporary
task/focus session. A navigable analytics link alone is not analytics verification.
