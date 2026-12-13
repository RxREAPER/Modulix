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
- Locally recorded time logs and their outbox UPSERT commit together, using a
  stable log ID. This includes late-reviewed sessions whose study timestamp is
  older than the incremental cursor. The upload sets remote `created_at` to
  delivery time so another device's incremental pull can discover it, while
  the separate study timestamp remains unchanged for analytics. Clearing focus
  history removes pending focus UPSERTs; other outbox mutations are retained.
  Project attribution has a per-user backfill and a nullable column.
- Compile-time rollout flags are `TASKS_CLOUD_SYNC_ENABLED` and
  `PROJECT_FOCUS_CLOUD_ENABLED`; installed debug build CKPT-200 enables both.
- Acquire sync lock before network awaits; block sync during restore/recovery.
  Retry is bounded/exponential; sign-out cancels pending retry/debounce.
- Incremental cursors represent sync start, not finish. Paginate without
  silently truncating records. Realtime echoes must not create write loops.
- Provider-triggered sync uses the provider's container for imperative reads;
  reading the triggering provider through its own Ref creates a self-dependency.
- Compare profile preferences, aggregate fields and daily-task payload contents
  before writing. JSON object key order, set order, fresh object identity and
  matching timestamps do not constitute local changes. Task order still matters.
- Before dispatch, compact only identical pending, untried UPSERT snapshots for
  profiles, editions and legacy daily tasks, ignoring their transport updated_at.
  Keep the newest identical copy. Distinct edits, owner/edition scopes, deletes,
  malformed payloads, in-flight rows, retries and failed/DLQ rows remain intact.
  The transaction reads 500-row keyset pages and retains at most 500 comparison
  values; it does not load an unbounded legacy queue or change SQLite schema.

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
