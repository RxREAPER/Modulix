# Daily desk tasks: separate persistence boundary

`daily_tasks_provider.dart` and `daily_desk_task.dart` still implement a separate
SharedPreferences-backed task system, with `screens/daily_tasks/` and
`widgets/task_setup_sheet.dart`. Do not confuse these IDs or completion sets with
SQLite `task_items`. The `/daily-tasks` route redirects to the current Tasks Hub; the legacy store remains for compatibility.

The provider loads before mutations, maintains completed/deleted IDs and date
history, rolls unfinished work over at the study-day boundary and clones recurring
completed tasks for the new day. Focus minutes and completed blocks are separate
from binary task completion. Modern reorder callbacks already provide the final
insertion index; do not apply a second downward-move index adjustment.

Persistence writes modern and legacy preference keys and enqueues `daily_tasks`
cloud state through SyncService. Cloud completion uses timestamps, history uses
max counts, deletions win over stale task lists. Tombstones are bounded to 100
in this legacy implementation: this is different from task_records' durable
tombstones and remains a long-offline resurrection risk to assess before claiming
unlimited deletion history.

Tests: `domain2_home_tasks_test.dart`, `domain7_backup_privacy_test.dart`, daily
task/provider tests and cloud resilience tests. Device checks: add/reorder/edit,
complete/uncomplete, recurring rollover and focus credit on temporary tasks.
Do not silently migrate this store into SQLite Tasks without an explicit
compatibility/data migration plan.

At the owner’s request, retired history through 2026-12-05 is removed from
local preferences, backup restores and sync; a server trigger prevents old
clients from restoring those dates. Later history and task data remain intact.
