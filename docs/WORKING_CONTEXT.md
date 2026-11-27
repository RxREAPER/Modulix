# Modulix Working Context

> **Purpose:** the concise, code-first context to read before changing Modulix.  
> **Reviewed:** 2026-11-27 | **Repository state:** clean | **Release line:** `1.39.0+144` | **Active ledger checkpoint:** `CKPT-176`

## What this repository contains

Modulix is an offline-first Android study companion for NEET-PG, INI-CET, and USMLE preparation. It has three deployable concerns in one repository:

| Concern | Location | Runtime / responsibility |
| --- | --- | --- |
| Mobile client | `lib/`, `android/`, `ios/`, `web/`, `linux/` | Flutter/Dart Android app; the product source of truth |
| Marketing and account portal | `modulix_landing_page/` | React 18, TypeScript, Vite, Tailwind, Cloudflare Pages |
| Backend contract | `supabase/migrations/` | Supabase PostgreSQL schema, RLS, RPCs, Realtime configuration |

The mobile client is substantial: **76,154 Dart lines** under `lib/`, with **15,185 test lines** in **76 test files**. The portal contains **4,235 lines** of TypeScript/TSX/CSS. Large generated files, APKs, build output, media, and static syllabus payloads are not application logic and should not be edited during ordinary feature work.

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

The main shell has stateful branches for `/`, `/curriculum`, `/analytics`, and `/settings`. Root pages include `/tasks`, `/projects`, `/timer`, `/plan`, `/module-tasks`, `/daily-tasks`, and `/planner`. Route parameters and timer prefill are defined only in `lib/app.dart`; change callers and route tests together.

## Persistence and cloud contract

Two local persistence mechanisms coexist intentionally:

| Store | Owner | Contents |
| --- | --- | --- |
| SharedPreferences | `StorageService`, `AppStateNotifier`, `DailyTasksNotifier` | app-state JSON, curriculum completion/plan/profile values, daily tasks/history, lightweight settings and cursors |
| SQLite `modulix.db` | `DatabaseService` | `time_logs`, `task_projects`, `task_items`, `sync_outbox`, `metadata` |

`DatabaseService` is schema version **5**. It enables foreign keys and WAL, bounds cache memory to roughly 2 MB, creates task indexes, migrates legacy `flowmd.db` and legacy time-log preferences, and serializes initialization through a `Completer`.

`SyncService` listens to auth changes, protects against account crossover by wiping local data on a different sign-in, puts profile/edition/daily-task mutations into `sync_outbox`, retries cloud mutations, marks poison entries failed after five retries, uses a single-active-device lease, and can consume Supabase Realtime events. Do not add a direct remote write from UI code: mutate the provider/service that owns local persistence so the outbox and conflict handling remain involved.

`BackupService` exports/restores app state, time logs, daily-task data, and task hub rows. Restore is intentionally authoritative locally, refreshes providers, then queues an authenticated full sync.

## Complete source map

### Core and configuration

- `main.dart`, `app.dart`, `widgetbook.dart`
- `config/app_metadata.dart`, `config/supabase_config.dart`
- `theme/app_theme.dart`, `theme/app_typography.dart`, `theme/modulix_theme.dart`, `theme/tasks_theme.dart`

### Models, providers, services, and bundled data

- Models: `app_state.dart`, `daily_desk_task.dart`, `plan_task_filter.dart`, `syllabus.dart`, `task_item.dart`, `task_project.dart`, `time_log.dart`, `timer_theme.dart`, `user_rank.dart`
- Providers: `app_state_provider.dart`, `auth_provider.dart`, `curriculum_sort_provider.dart`, `daily_tasks_provider.dart`, `focus_timer_provider.dart`, `leaderboard_provider.dart`, `quick_start_provider.dart`, `syllabus_provider.dart`, `sync_provider.dart`, `tasks_hub_provider.dart`, `time_log_provider.dart`
- Services: `alarm_clock_service.dart`, `ambient_audio_service.dart`, `analytics_service.dart`, `auth_service.dart`, `backup_service.dart`, `battery_optimization_service.dart`, `crash_reporting_service.dart`, `database_service.dart`, `error_translator_service.dart`, `metrics_service.dart`, `network_resilience_service.dart`, `notification_service.dart`, `storage_service.dart`, `study_presence_service.dart`, `sync_service.dart`, `tour/app_tour_controller.dart`, `update_service.dart`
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

Supabase migrations `001`–`012` are chronological and must remain append-only. They establish profile, edition, time-log, daily-task, leaderboard, deletion-request, Realtime, and single-device-lock behavior. Any backend change requires a new numbered migration and a review of RLS and RPC grants; do not edit an applied migration in place.

## Test and delivery workflow

1. Start with `git status --short`, `AGENTS.md`, this file, `docs/ECOSYSTEM.md`, and the relevant feature specification under `docs/features/` or `docs/FEATURE_RUN_*.md`.
2. Trace the user-visible screen through its provider, model, local persistence, sync enqueue path, and tests before editing.
3. For a small UI/text/style change, run `flutter analyze`. For a feature, crash fix, schema, provider, sync, auth, or timer change, run `flutter test`, `flutter analyze`, and a debug APK/device verification. For portal-only work, run `npm run lint` and `npm run build` in `modulix_landing_page/`.
4. Add a checkpoint to `docs/BUILD_CHECKPOINTS.md` and commit as `checkpoint(<category>): <summary>`. An APK build consolidates pending checkpoints into the manifest.
5. Only release through `./tool/release.sh <version> "<summary>"`; it is the intended version/release orchestration path.

### Current verification status

On 2026-11-27, `flutter analyze` could not start in this environment: the installed Flutter is Snap-packaged and Snap lacks the required host capability (`cap_dac_override`). This is an execution-environment block, not an analyzer result. CI installs Flutter 3.47.4 and remains the reliable automated quality gate until the local SDK is repaired.

## Known context and maintenance debt

- `docs/ARCHITECTURE.md` is an older snapshot. It describes SharedPreferences-only storage and an obsolete route map; use the current code, this document, and `docs/ECOSYSTEM.md` for persistence and sync decisions.
- Several prose files retain the old filesystem location `antigravity/flowmd_flutter`; the canonical working tree is `/home/safi/Downloads/modulix main project`.
- `README.md` still prints `CKPT-144`, while `AppMetadata.checkpoint` is `CKPT-176`; this is documentation drift, not a runtime version mismatch.
- `tool/release.sh` currently hardcodes `+144` when it updates `pubspec.yaml`. Review that behavior before the next release to avoid a non-incrementing Android version code.
- `app_metadata.dart`, `pubspec.yaml`, and portal `constants.ts` currently agree on version `1.39.0`; never bump one manually.

