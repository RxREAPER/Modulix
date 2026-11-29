# Modulix feature reference

Reviewed against source on 2026-11-29. Start here and `../WORKING_CONTEXT.md`
before changing a feature. These are implementation references, not a claim that
every device scenario has passed. The verification ledger is
`../FEATURE_VERIFICATION.md`; backend rollout details are in
`../BACKEND_OPTIMIZATION.md`.

| Feature | Current reference | Main owner |
| --- | --- | --- |
| Startup, onboarding, navigation, Home and clock | [App shell](app-shell.md) | `main.dart`, `app.dart`, `screens/home/`, `quick_start_provider.dart` |
| Today, Tomorrow, Week, completion and task editing | [Tasks and Projects](tasks-and-projects.md) | `tasks_hub_provider.dart` |
| Library/custom projects, review, archive, curriculum linkage | [Tasks and Projects](tasks-and-projects.md) | `screens/projects/`, `screens/tasks/project_page.dart` |
| Curriculum editions, subjects, chapters, video/QBank/notes completion | [Library](library-current.md) | `app_state_provider.dart`, `syllabus_provider.dart` |
| Focus modes, task binding, background timing, audio and alarms | [Focus](focus-current.md) | `focus_timer_provider.dart`, Android alarm receiver |
| Daily desk tasks and recurring rollover (separate legacy store) | [Daily tasks](daily-tasks-current.md) | `daily_tasks_provider.dart` |
| Progress, project review metrics, streaks, focus and leaderboard | [Progress](progress-current.md) | `metrics_service.dart`, `project_analytics.dart`, `time_log_provider.dart` |
| Sign-in, cloud sync, single-device ownership and recovery | [Account and sync](account-and-sync.md) | `auth_service.dart`, `sync_service.dart`, `task_sync_service.dart` |
| Backup, restore, privacy and deletion | [Data safety](data-safety.md) | `backup_service.dart`, `restore_journal.dart`, `database_service.dart` |
| Appearance, profile, reminders, guides, updates and web portal | [Settings and ecosystem](settings-and-ecosystem.md) | `screens/settings/`, `theme/`, `modulix_landing_page/` |

## How to maintain this context

For each change, update the affected reference with the owner, data path,
invariants and remaining risks. Record exact checks in the verification ledger;
keep source review, automated tests, device interaction and hosted-cloud checks
distinct. Do not copy credentials, private backups, access tokens or user profile
contents into documentation. Recheck routes in `lib/app.dart` before reconnecting
an old screen: retained source files do not establish an active product flow.

Older feature documents remain useful historical detail but their status banners
take precedence over their original descriptions.
