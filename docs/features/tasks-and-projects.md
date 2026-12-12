# Tasks and Projects

## Ownership and persistence

Models are `task_item.dart` and `task_project.dart`. `tasks_hub_provider.dart`
owns SQLite-backed tasks/projects and derived Today, Tomorrow, Week, overdue,
completed and archived buckets. UI owners are `screens/tasks/`,
`screens/projects/projects_hub_screen.dart`, and `widgets/planner/`.
Home and Progress consume this state; they do not own separate project records.

Task/project writes use `DatabaseService`. SQLite v7 triggers transactionally
write `task_sync_dirty` for inserts, edits and deletions. Cloud replication uses
`TaskSyncService` and `task_records`, gated by `TASKS_CLOUD_SYNC_ENABLED` and the
active-device lock. A provider refresh by itself is not proof of a durable save.
CRUD publishes optimistic state and rolls back on database errors; preserve this.

## Product flow and contracts

- Today tasks should be quick to add. Project creation separately chooses From
  library or My own plan, then subject and relevant project options.
- Library-based projects own unit-linked tasks; custom projects own user tasks.
  Match completion with curriculum through provider APIs, not UI-only flags.
- Project review/edit/archive/delete share the same project ID. Display its
  subject name using the established subject metadata and artwork.
- Date buckets use `MetricsService` and `dayStartHour`; completed-at drives
  history, due-at drives scheduling. Estimate minutes are not actual focus time.
- Archiving is not deletion. Analytics distinguish active totals and historical
  completions. Confirm intended visibility before changing archived filtering.
- Project focus comes from `TimeLog.projectId` on a bound task. A subject match
  alone must never attribute a generic focus session to a project.
- Remote deletions are durable tombstones. A normal stale local edit must not
  resurrect them; explicit backup restore is the controlled exception.

## Logic verification anchors

`project_workflow_integration_test.dart`, `project_analytics_test.dart`,
`project_setup_picker_test.dart`, `projects_hub_and_completed_tasks_test.dart`,
`tasks_hub_test.dart`, `tasks_hub_circadian_hardening_test.dart` and task-sync tests cover different parts of this
flow. See actual suite results in `../FEATURE_VERIFICATION.md`.

Device pass: create a uniquely named temporary project, edit name/deadline,
create/reschedule/complete/reopen a task, bind focus, inspect Progress, archive
and restore, then delete only temporary records. Simulate app connectivity
failure and verify pending changes drain on recovery. Keep a pretest backup and
compare original cloud record hashes after cleanup. Two real devices are needed
to validate ownership takeover and cross-device convergence end to end.

Home's Today card and the Today task page display the linked project's display
name beneath the task. The timer picker offers search across Today and all
unfinished standalone or active-project tasks, retaining the task ID for logs.

Home Today shows standalone tasks. The Home Projects section gives each active
project its own panel with subject artwork, project initials, an accent strip,
progress and a direct link to the project. Each panel previews
up to three unfinished tasks, prioritizing today's study day and showing newer
tasks first within that day. Each Home project and project detail has an inline
entry. It saves through Tasks Hub with the current study day and the project ID
from the source screen. Manual project tasks carry no curriculum module ID.
Home and project task rows prepare the existing task in Focus and wait for Start.

The main Tasks Hub offers inline creation for the current study day. Its Today
view shows overdue and due tasks, tasks completed this study day, and a single
Upcoming list for the rest of the current seven-day window. Completion is
grouped by completion timestamp. The Completed view retains its Today,
Yesterday and Past 7 Days sections. Home, the Projects list and project detail
use the same project identity header and accent assignment.

Module tasks display their curriculum video number and exact duration when the
recorded edition's video can be resolved. Older untagged tasks use the active
edition. Their row shows the scheduled study day, and Home keeps them under
their project rather than its standalone Today card. Deadline pace is calculated
from civil calendar days and schedule dates advance by calendar day.
