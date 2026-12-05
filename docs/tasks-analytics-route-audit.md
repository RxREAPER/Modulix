# Tasks analytics and route audit — December 2026

Progress now derives its task card and task review from Tasks Hub records. The
review separates scheduled status from timestamped completion activity and
excludes archived projects from today's scheduled and overdue totals; seven-day
history includes their dated completions. Project review counts project-linked
activity, while task review also includes standalone work. Neither treats task
estimates as recorded focus time.

## Reachable flows reviewed

- Home quick-start: target completion already watches Tasks Hub; its action now
  opens Tasks. Home and onboarding still describe daily scheduling, which is a
  supported workflow.
- Library and project screens: current project routes remain; old `/plan` and
  `/module-tasks` links already redirect to Projects. Curriculum completion still
  updates the legacy store as a compatibility bridge.
- Tasks and Progress: `/daily-tasks` and the unreferenced old `/planner` route
  now redirect to Tasks. Progress no longer substitutes the legacy store when
  Tasks Hub is empty. Project and task review link to each other and current
  screens.
- Timer: its picker reads Tasks Hub, despite a legacy tab label. The tab now says
  Today. Timer completion still calls the legacy provider for previously bound
  sessions and curriculum compatibility.
- Settings and guides: corrected the old desk-pad instructions and links. The
  legacy module-queue reminder controls were removed because the notification
  service cancels that briefing; the stored preference remains for compatibility.
- Legacy screen implementations and the old study-plan analytics implementation
  remain source-only; direct public routes point at the current workflow.

## Legacy records and safety

Daily Tasks is not just a page: `daily_tasks_provider.dart`, curriculum video
updates, timer completion, backup/restore, outbox, realtime and cloud hydration
still use its records and tombstones. The user permitted deleting old records,
but blanket deletion or a one-time purge for every account would risk active
cross-device and curriculum behavior. No legacy records were deleted in this
change. A separately scoped account-specific cleanup must preserve tombstones,
offline edits, backup restoration and linked curriculum state before deletion.

Read-only audit: the connected phone had zero legacy task items and three
legacy history dates. The hosted legacy table had four account rows, zero task
items and twelve history dates in aggregate. History merges by maximum, so
clearing only the hosted values would allow offline copies to restore them.
No local or hosted legacy data was deleted.
