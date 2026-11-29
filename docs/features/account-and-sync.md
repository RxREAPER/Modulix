# Account, cloud synchronization and recovery

## Ownership

`AuthService` wraps Supabase auth. Native Google developer error 10 falls back to
external-browser OAuth; cancellation/network errors do not. Auth state, rather
than launching a browser, determines successful login. Allowlist
`modulix://login-callback` in Supabase; never store credentials in these docs.

`SyncService` coordinates auth changes, single-active-device ownership, outbox,
incremental pulls, retry and Realtime. `TaskSyncService` owns task_records. All UI
mutations first persist locally through owning providers. Preserve account-switch
purging, standby behavior and failed-outbox/DLQ controls.

## Persistence contracts

- Profile, edition and daily-desk-task writes use SQLite `sync_outbox`; stranded
  in-flight entries become pending when the database reopens.
- Tasks/Projects use SQLite v7 dirty triggers with revisions. Acknowledge only
  the uploaded revision; concurrent edits must stay pending. Remote apply runs
  transactionally with dirty triggers suppressed and skips locally dirty rows.
- Cloud task tombstones prevent stale resurrection. Restore's explicit
  `allow_restore` is the exception. Pull projects before tasks and skip orphans.
- Time logs use incremental cursors, stable IDs and RPC/outbox idempotency.
  Project attribution has a per-user backfill and a nullable column.
- Compile-time rollout flags are `TASKS_CLOUD_SYNC_ENABLED` and
  `PROJECT_FOCUS_CLOUD_ENABLED`; installed debug build CKPT-199 enables both.
- Acquire sync lock before network awaits; block sync during restore/recovery.
  Retry is bounded/exponential; sign-out cancels pending retry/debounce.
- Incremental cursors represent sync start, not finish. Paginate without
  silently truncating records. Realtime echoes must not create write loops.

## Hosted contract and checks

Supabase migrations under `supabase/migrations/` are the schema history.
November 29 migrations add project focus attribution and owner-scoped
task_records, then restrict authenticated grants to DML (no TRUNCATE).
Ownership/RLS verification is distinct from a UI login test.

Tests: `task_cloud_sync_test.dart`, `task_sync_tracking_test.dart`, `cloud_sync_resilience_test.dart`,
`backend_sync_auth_security_test.dart`, Google fallback tests and new edition
comparison regression. Live upload of the original four projects/two tasks was
verified in CKPT-199. This does not establish full two-device convergence.
Test deletion, archive, conflict, pending recovery and account boundaries using
isolated data; never bypass the active-device lock to make a test pass.
