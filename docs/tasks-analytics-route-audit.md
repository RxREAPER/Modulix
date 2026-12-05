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

The owner explicitly authorized deleting the retired Daily Tasks history for all
accounts. The cleanup filters history through 2026-12-05 locally, on restore and
sync, and uses a server trigger to reject re-uploads of those old dates while
preserving later dates. Current task records, completion IDs, curriculum progress
and focus logs are not targeted. Offline devices keep their local copy until they
run the updated app; existing external backup files are not modified, but restore
filters their retired history. A read-only audit found four hosted rows, zero
legacy task items and twelve history dates; the connected phone had zero legacy
task items and three history dates. Production cleanup was applied and verified: zero retired dates remain and a
digest of unrelated legacy row fields matched before and after.
