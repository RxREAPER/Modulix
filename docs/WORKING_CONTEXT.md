# Modulix Working Context

> **Purpose:** the concise, code-first context to read before changing Modulix.  
> **Reviewed:** 2026-12-04 | **Release line:** `1.39.0+144` | **Installed debug build:** source commit `3a67779`, including CKPT-215–232 UI/audio and Progress changes; backend migrations CKPT-206 and CKPT-210–214 deployed separately
>
> Read [the feature index](features/README.md) for current feature contracts and
> [the verification ledger](FEATURE_VERIFICATION.md) for evidence and open checks.

## Progress redesign

CKPT-253 redesigns the Progress `Projects`, `Tasks`, and `Focus` overview cards
as calm previews and adds dedicated pushable `ProjectInsightsPage`
(`/analytics/project/:projectId`), `TaskAnalyticsDetailPage`
(`/analytics/task/:taskId`), and filtered `FocusSessionHistoryPage`
(`/analytics/focus-history?projectId=...&taskId=...`). `TimeLog` and SQLite v8
(`time_logs.task_id`) record explicit task attribution for future sessions while
preserving existing history without guessing. See `features/progress-current.md`
and `FEATURE_VERIFICATION.md` for details and pending device checks.

## Inline task entry

CKPT-241 restores task creation through an inline entry on Home and active custom
projects. The source screen supplies the project and current study day. Home and
project task rows prepare Focus with the selected task and wait for Start.

## Focus Timer background gallery

CKPT-236 changes the timer picker to preview scenes before applying them. See the Focus reference and verification ledger.

## Focus sessions — review and transitions

Focus setup links standalone, project and module tasks, and offers session-scoped
automatic breaks and focus. A finished set stays available for explicit review;
only the user's completion choice marks its target complete. Focus is saved on
review using stable, study-day-aware records. See `features/focus-current.md` for
recovery behavior, older-anchor limits and notification constraints.

## Latest debug build

The user authorized a debug APK; source `3a67779` was built with both cloud
flags and installed on the connected Oppo without clearing data. It includes
CKPT-221–232. Progress, Focus review and session history opened after install.
See the latest manifest in `BUILD_CHECKPOINTS.md` for hash and outstanding checks.

## Current task review work

CKPT-221–225 replace the old task analytics page and Progress legacy fallback
with Tasks Hub metrics and remove retired legacy history. Source `0054d9e` is
live on the phone via hot restart; the installed APK is still `86453e9`. The user
requested no APK build until they say so. See [the route audit](tasks-analytics-route-audit.md) for
legacy dependencies, deletion constraints and remaining verification.

## Analytics visual preview

CKPT-226–227 redesign both analytics reviews and are live on the connected phone
via Flutter attach and hot reload. The installed APK is unchanged; do not build
one until the user asks. See the verification ledger for checks and limitations.

## What this repository contains

Modulix is an offline-first Android study companion for NEET-PG, INI-CET, and USMLE preparation. It has three deployable concerns in one repository:

| Concern | Location | Runtime / responsibility |
| --- | --- | --- |
| Mobile client | `lib/`, `android/`, `ios/`, `web/`, `linux/` | Flutter/Dart Android app; the product source of truth |
| Marketing and account portal | `modulix_landing_page/` | React 18, TypeScript, Vite, Tailwind, Cloudflare Pages |
| Backend contract | `supabase/migrations/` | Supabase PostgreSQL schema, RLS, RPCs, Realtime configuration |

Large generated files, APKs, build output, media, and static syllabus payloads are not application logic and should not be edited during ordinary feature work. Use the current tree for file/line counts; old audit counts are not current coverage evidence.

## Non-negotiable invariants

1. **Local-first:** a study action must persist locally without a network connection. Cloud sync is optional and asynchronous.
2. **No data-destructive migrations:** never drop or rename production SQLite columns. Bump `DatabaseService` schema version and add an incremental `onUpgrade` migration.
3. **No in-app APK downloads:** update UI sends users to `AppMetadata.websiteUrl` in the external browser.
4. **Single-active-device sync:** preserve lease acquisition, the SQLite outbox, tombstones, retry/DLQ behavior, and account-change local-data purge.
5. **Study-day boundary:** use `MetricsService` / the configured `dayStartHour` (normally 05:00), never calendar midnight, for daily tasks, streaks, pace, and analytics.
6. **Version ownership:** use `AppMetadata` in Flutter UI. A release changes `pubspec.yaml`, `lib/config/app_metadata.dart`, and `modulix_landing_page/src/lib/constants.ts` through `./tool/release.sh`.
7. **UI tour rules:** tour dialogue must stay short, never cover its highlighted control, and must not use emojis or confetti.

## Startup, navigation, and feature boundaries

`lib/main.dart` establishes the error boundary, caps image cache at 25 MB / 100 entries, initializes `StorageService` and SQLite in parallel, and backgrounds notifications, auth, Firebase analytics/crash reporting, and database optimization. `lib/app.dart` owns the `GoRouter`, transitions, theme bridge, app lifecycle resume behavior, notification-tap routing, and persistent mini timer.

| Product area | Primary files | State/data it owns |
| --- | --- | --- |
| Onboarding and global settings | `models/app_state.dart`, `providers/app_state_provider.dart`, `services/storage_service.dart` | Profile, edition, plan, syllabus completion maps, theme, reminders, day boundary |
| Curriculum | `data/subjects_metadata.dart`, `data/syllabus_*.dart`, `models/syllabus.dart`, `providers/syllabus_provider.dart`, `screens/curriculum/` | Static syllabus editions, subject/chapter browsing, unit progress and bulk completion |
| Focus timer | `providers/focus_timer_provider.dart`, `screens/timer/`, `widgets/timer/`, `services/alarm_clock_service.dart` | Pomodoro/count-up/module modes, wall-clock recovery, notifications, ambient sound, `TimeLog` creation |
| Daily desk tasks | `models/daily_desk_task.dart`, `providers/daily_tasks_provider.dart`, `screens/daily_tasks/`, `widgets/task_setup_sheet.dart` | SharedPreferences-backed daily tasks, completion history, tombstones, 05:00 rollover |
| Tasks and projects | `models/task_item.dart`, `models/task_project.dart`, `providers/tasks_hub_provider.dart`, `screens/tasks/`, `screens/projects/` | SQLite `task_items` / `task_projects`, module and self-study tracks |
| Analytics and leaderboard | `services/metrics_service.dart`, `services/analytics_service.dart`, `providers/time_log_provider.dart`, `providers/leaderboard_provider.dart`, `screens/analytics/` | Local aggregates, pace/streak math, optional authenticated leaderboard |
| Account, sync, backup, privacy | `services/auth_service.dart`, `services/sync_service.dart`, `services/backup_service.dart`, `services/database_service.dart`, `screens/auth/`, `screens/settings/` | Supabase auth/sync, backup restore, local schema, diagnostics, data erasure |

The main shell has stateful branches for `/`, `/curriculum`, `/analytics`, and `/settings`. Root pages include `/tasks`, `/projects`, `/timer`, `/daily-tasks`, and `/planner`. `/plan` and `/module-tasks` redirect to Projects; retained legacy screens are not active product entry points. Route parameters and timer prefill are defined in `lib/app.dart`; change callers and route tests together.

## Persistence and cloud contract

Two local persistence mechanisms coexist intentionally:

| Store | Owner | Contents |
| --- | --- | --- |
| SharedPreferences | `StorageService`, `AppStateNotifier`, `DailyTasksNotifier` | app-state JSON, curriculum completion/plan/profile values, daily tasks/history, lightweight settings and cursors |
| SQLite `modulix.db` | `DatabaseService` | `time_logs`, `task_projects`, `task_items`, `task_sync_dirty`, `sync_outbox`, `metadata` |

`DatabaseService` is schema version **7**. Version 6 adds nullable project focus attribution and an index; version 7 transactionally tracks task/project dirty revisions and deletion tombstones through SQLite triggers. It enables foreign keys and WAL, bounds cache memory, migrates legacy stores and serializes initialization. Remote task apply suppresses triggers and preserves concurrent local edits.

`SyncService` listens to auth changes, protects against account crossover by wiping local data on a different sign-in, puts profile/edition/daily-task mutations into `sync_outbox`, retries cloud mutations, marks poison entries failed after five retries, uses a single-active-device lease, and can consume Supabase Realtime events. Do not add a direct remote write from UI code: mutate the provider/service that owns local persistence so the outbox and conflict handling remain involved.

`TaskSyncService` replicates Projects/Tasks through owner-scoped `task_records` with durable tombstones, revision-aware acknowledgements, paginated pulls and project-before-task apply. `TASKS_CLOUD_SYNC_ENABLED` and `PROJECT_FOCUS_CLOUD_ENABLED` are enabled in the installed debug build. Preserve the active-device lock. Project focus totals use explicit log attribution and SQL grouping. The CKPT-201 review refinement is included in the installed APK.

`StorageService` serializes/coalesces app-state saves and propagates failures. `BackupService` validates sections and journals local state before restore; `RestoreJournal` recovers interrupted writes before providers/auth start. Recovery includes dirty/outbox state but excludes auth credentials. A pending recovery blocks sync. Explicit backup restore may intentionally restore task records otherwise protected by remote tombstones.

CKPT-202 resumes feature verification and handles an observed legacy outbox
backlog. Sync compares profile, study aggregate and normalized daily-task values
before writes; provider entry points use container reads. The dispatcher compacts
identical pending untried snapshot UPSERTs with bounded memory while preserving
distinct values and all retry/DLQ/deletion operations. It removed 66,115 identical
snapshots on the QA phone; the queue subsequently drained. CKPT-202 is included
in the installed debug APK. See the verification ledger for exact integration evidence.

CKPT-205 removes invented leaderboard standings, CKPT-206 revokes unsafe
client TRUNCATE grants on six legacy tables, and CKPT-207 adds a visibly marked
sample-name strip outside rankings. Eleven confirmed test profiles are hidden
from the hosted leaderboard. CKPT-210 limits direct profile reads to owners and
uses a public leaderboard projection. Score integrity remains a release blocker;
see the verification ledger before further backend changes.

CKPT-208 further softens the Home mesh, CKPT-209 wraps the reset text and
CKPT-210 improves greeting contrast. They are included in the installed debug
APK. All five Home palettes were inspected in the live session and Academic was
restored; an incoming-call overlay prevented the final post-install visual check.

CKPT-211 deploys input checks and per-profile serialization for the focus RPC;
CKPT-212 removes client TRIGGER privileges on six legacy tables. CKPT-213 makes
leaderboard scores derive from synced time logs and a protected historical offset,
so direct profile counter updates do not change standings. Study sessions remain
client-reported and can be fabricated. A real-device offline/online round trip
and isolated PostgreSQL concurrency checks passed, with test data removed.
CKPT-214 optimizes query boundaries; synthetic local load checks passed, while
production load measurement remains pending. See the verification ledger.

## Complete source map

### Core and configuration

- `main.dart`, `app.dart`, `widgetbook.dart`
- `config/app_metadata.dart`, `config/supabase_config.dart`
- `theme/app_theme.dart`, `theme/app_typography.dart`, `theme/modulix_theme.dart`, `theme/tasks_theme.dart`

### Models, providers, services, and bundled data

- Models: `app_state.dart`, `daily_desk_task.dart`, `plan_task_filter.dart`, `project_analytics.dart`, `syllabus.dart`, `task_item.dart`, `task_project.dart`, `time_log.dart`, `timer_theme.dart`, `user_rank.dart`
- Providers: `app_state_provider.dart`, `auth_provider.dart`, `curriculum_sort_provider.dart`, `daily_tasks_provider.dart`, `focus_timer_provider.dart`, `leaderboard_provider.dart`, `quick_start_provider.dart`, `syllabus_provider.dart`, `sync_provider.dart`, `tasks_hub_provider.dart`, `time_log_provider.dart`
- Services: `alarm_clock_service.dart`, `ambient_audio_service.dart`, `analytics_service.dart`, `auth_service.dart`, `backup_service.dart`, `backend_metrics.dart`, `battery_optimization_service.dart`, `crash_reporting_service.dart`, `database_service.dart`, `edition_sync_comparison.dart`, `error_translator_service.dart`, `metrics_service.dart`, `network_resilience_service.dart`, `notification_service.dart`, `restore_journal.dart`, `storage_service.dart`, `study_presence_service.dart`, `sync_service.dart`, `task_sync_service.dart`, `tour/app_tour_controller.dart`, `update_service.dart`
- Bundled syllabus/data: `data/subjects_metadata.dart`, `data/syllabus_marrow8.dart`, `data/syllabus_marrow65.dart`, `data/syllabus_qbank.dart`. These are generated/static payloads: preserve identifiers because progress maps key off them.

### Screens

- `screens/home/home_screen.dart`
- `screens/onboarding/onboarding_screen.dart`, `onboarding_pages.dart`, `onboarding/widgets/onboarding_illustrations.dart`
- `screens/curriculum/{curriculum_screen,subject_screen,chapter_screen,module_tasks_screen,subject_analytics_screen}.dart`
- `screens/analytics/{analytics_screen,study_plan_analytics_page,focus_timer_analytics_page,daily_tasks_analytics_page,subject_mastery_analytics_page,leaderboard_screen}.dart`
- `screens/timer/{focus_timer_screen,fullscreen_timer_screen}.dart`
- `screens/tasks/{tasks_hub_screen,today_page,tomorrow_page,this_week_page,completed_tasks_screen,project_page}.dart`
- `screens/projects/projects_hub_screen.dart`; `screens/daily_tasks/daily_tasks_screen.dart`; `screens/plan/plan_screen.dart`; `screens/planner/{planner_screen,plan_tomorrow_sheet}.dart`; `screens/auth/auth_screen.dart`
- `screens/settings/` holds account, about, privacy, guide, profile, theme, syllabus, notification, preference and sync-diagnostic pages plus six small explanatory animation widgets.

### Widgets

Widget folders are feature-scoped: `widgets/analytics/`, `animations/`, `brand/`, `curriculum/`, `errors/`, `feedback/`, `loading/`, `nav/`, `onboarding/`, `planner/`, `profile/`, `tasks/`, `timer/`, and `tour/`. Top-level widgets compose shared UI: task setup, study desk clock/card, navigation, progress/streak/rank/heatmap, discovery, sync badge, timer sheet, and video tile. Keep domain mutations out of leaf widgets; invoke a provider or service instead.

## Portal and backend

The portal uses hash routes in `modulix_landing_page/src/App.tsx`: `#/`, `#/privacy`, `#/terms`, `#/copyright`, `#/account`, and `#/updates`. `src/lib/supabase.ts` owns browser authentication, profile editing, export, and deletion-request calls. Sections are presentation; `components/account/` contains the account/data-deletion flow. `src/lib/constants.ts` is the web release metadata source.

Supabase migrations are append-only, including timestamped November 29 project-focus/task-sync/grant-hardening migrations. They establish profile, edition, time-log, task records, daily-task, leaderboard, deletion-request, Realtime and single-device-lock behavior. Create new timestamped migrations and review RLS plus grants; never edit applied history in place.

## Test and delivery workflow

1. Start with `git status --short`, `AGENTS.md`, this file, `docs/ECOSYSTEM.md`, and the relevant feature specification under `docs/features/` or `docs/FEATURE_RUN_*.md`.
2. Trace the user-visible screen through its provider, model, local persistence, sync enqueue path, and tests before editing.
3. Follow `AGENTS.md` scope rules: small fixes use analysis and hot reload through the active debug session. New features/large changes require the suite, analysis and a debug build/device check. Avoid redundant APK rebuilds on this PC. Tests need local sockets, so sandbox socket denial is an environment failure requiring the normal escalated test command. Use `--no-pub` when dependencies are unchanged. For portal-only work, run its lint/build checks.
4. Add a checkpoint to `docs/BUILD_CHECKPOINTS.md` and commit as `checkpoint(<category>): <summary>`. An APK build consolidates pending checkpoints into the manifest.
5. Only release through `./tool/release.sh <version> "<summary>"`; it is the intended version/release orchestration path.

### Current verification status

The old Snap Flutter capability block is resolved: local Flutter is
`/home/safi/develop/flutter/bin/flutter`, version 3.47.4. Local tests, analysis,
debug builds and USB attachment have run successfully. Current evidence belongs
in `FEATURE_VERIFICATION.md`, not in stale environment warnings. Browser OAuth
fallback works after the user added the callback URL in Supabase; do not infer
that Android's native Google certificate registration has also been repaired.

## Current Progress audit (CKPT-229)

Focus review and the Progress/Tasks/Projects/Subject/leaderboard data paths were
updated; CKPT-230 also surfaces task/project database read failures; see `features/progress-current.md` and `FEATURE_VERIFICATION.md` for
semantics and verification. The user explicitly deferred APK builds. Existing
installed debug APK remains CKPT-220; a live preview is not a persisted build.
Leaderboard sessions remain client-reported and historic project attribution
cannot be inferred. Streak reminders use shared study activity and a rolling
seven-day schedule in source; scheduled alarms appeared on the connected phone,
but delivery remains unverified. A successful live hot restart previewed Progress,
Task, Project, Focus, Leaderboard and Subject Mastery; this does not update the
installed APK.

## Focus review (CKPT-232)

The Focus review adds a selected-period focus total and active-day indicator.
Session history has a three-item preview and a separate searchable, lazily rendered
study-day history page, preserving the complete history and project links. The user continues to defer
building or installing an APK.

## Known context and maintenance debt

### Compact handoff — next session

- Current project: `/home/safi/Downloads/modulix main project`; branch `main`.
  Read this file, `AGENTS.md`, feature index and `FEATURE_VERIFICATION.md` first.
- User wants existing Modulix fonts/icons/design preserved, little clutter, and
  hot reload for small Dart changes. Slow 4 GB PC: avoid duplicate compilers,
  full test reruns and repeated APK builds. Builds requested by the user are debug.
- Completed: seven-area backend implementation documented in
  `BACKEND_OPTIMIZATION.md`; deployed task/project sync migrations and OAuth
  fallback; feature references; automatic pause → break → resume; CKPT-201 review
  redesign; CKPT-202 sync/queue fixes and resumed device checks above.
- Installed binary is debug `1.39.0+144` from source commit `86453e9`, with
  CKPT-215–220; both cloud dart-defines are enabled. Hosted migrations through
  CKPT-214 are separate. The last short device idle sample predates this install.
- CKPT-220 removes quick mixes and fills short keyboard quiet gaps; installed APK SHA-256 is `5d14375afbcfc26592f8bc5b006f3a8b3f85e048335f7e90ee8f3118b3d365fc`. User reported previous audio sounded fine; listening to the adjusted keyboard remains open. See `FEATURE_VERIFICATION.md`.
- Latest checks: offline and online focus logs synced exactly once into the leaderboard; temporary records were removed. Force-stop/relaunch restored an active timer. CKPT-215 leaderboard wording is included in the installed APK. Audible playback, two-device takeover, isolated-account switching, long-term Doze and production load remain unverified.
- Next priorities: investigate startup auth/sync readiness (mount can precede
  background Auth initialization); cold launch/session and process-kill recovery;
  audio playback and light/dark/settings checks; locked-screen timer delivery;
  isolated backup/restore and account-switch checks; two-device convergence and
  longer network/battery measurements. Do not erase this connected account.
- Known product gaps: native Google certificate registration still needs repair
  (browser fallback works); app-data cleanup does not erase the Auth identity;
  legacy daily deletion IDs bounded at 100; portal export pagination and account
  cache races need verification. Portal audit changes are not deployed.
- Phone Oppo CPH2691, serial `ba009d81`; debug attachment may disconnect when
  backgrounded. Check current VM/session state afresh; old ports/session IDs are
  not reliable. Temporary offline QA records are deleted/tombstoned; lecture,
  QBank and Notes checks restored. Test alarm notification cleared. Private
  backups are inside the app sandbox; do not export credentials or broad data.

- `docs/ARCHITECTURE.md` is an older snapshot. It describes SharedPreferences-only storage and an obsolete route map; use the current code, this document, and `docs/ECOSYSTEM.md` for persistence and sync decisions.
- Several prose files retain the old filesystem location `antigravity/flowmd_flutter`; the canonical working tree is `/home/safi/Downloads/modulix main project`.
- `README.md` still prints `CKPT-144`, while `AppMetadata.checkpoint` is `CKPT-176`; this is documentation drift, not a runtime version mismatch.
- `tool/release.sh` currently hardcodes `+144` when it updates `pubspec.yaml`. Review that behavior before the next release to avoid a non-incrementing Android version code.
- `app_metadata.dart`, `pubspec.yaml`, and portal `constants.ts` currently agree on version `1.39.0`; never bump one manually.

