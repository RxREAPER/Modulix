# Backend optimization implementation

## November 30 resumed verification

CKPT-202 adds content comparisons for profiles, study aggregates and normalized
daily tasks, and uses container reads when sync is triggered from a provider.
A device check exposed over 66,000 legacy duplicate profile/edition snapshots.
Bounded duplicate compaction removed 66,115 identical pending untried snapshots,
preserving distinct edits and retry/DLQ/deletion state. The queue then drained.
An untouched 20-second device sample showed zero sync attempts and zero task
requests. Offline project/task creation uploaded on reconnect; offline deletion
later produced hosted empty-payload tombstones. These are single-phone observations,
not evidence for two-device conflicts or a long battery benchmark. The fixes are
hot-reloaded Dart changes and are not in the existing APK yet.

## Data and synchronization

App-state saves are serialized, errors propagate, and clearing waits for queued saves. Profile and active-edition changes are compared before outbox mutations are queued. Focus logs are committed before observers are notified.

Save bursts coalesce pending state while completing every caller. Debug-only `BackendMetrics.snapshot` exposes startup storage/first-frame time, state-write count/bytes/duration, sync duration, task/focus request counts and focus-upload bytes. These counters contain no user identifiers or content and are not sent anywhere.

SQLite v6 adds nullable focus-log project attribution and a project/timestamp index. SQLite v7 installs transactional mutation triggers for all task/project writes, including bulk creation, archive changes, curriculum completion, backup restoration and deletion. Dirty revisions prevent an upload acknowledgement from erasing a newer local edit. Remote application suppresses those triggers within its transaction. Account database reset clears dirty tracking.

Task sync retains deletions as cloud tombstones, uploads local mutations, then pulls project and task records in stable ID pages of 500. The existing active-device lease gates entry. Restart recovers stranded in-flight outbox rows. Sync locks are acquired before connectivity checks. Retries use bounded exponential backoff and stop on sign-out.

Remote tombstones take precedence over stale offline edits. An explicit backup restore marks its records with a one-time local override so a deliberate restoration can revive them; successful upload clears that intent with the acknowledged dirty revision.

## Analytics and background work

New task-bound focus logs carry project IDs; old logs remain unattributed. Project totals are calculated by SQLite and the analytics query provider is disposed when unused. Project review groups tasks once instead of scanning the entire task list for each project. Pending-count refresh is debounced with pushes. The timer stops its UI ticker while inactive and reconciles elapsed wall time on resume; native alerts remain scheduled.

## Backup recovery

Backup sections and time-log shapes are validated before replacement. Time-log replacement uses one transaction. Restore excludes concurrent cloud sync and concurrent restores. A durable journal snapshots the relevant SQLite tables and application preferences before changes; failure or the next startup rolls back from this journal. The journal is removed only after restoration finishes. Successful restore clears incremental cursors before scheduling sync so old restored sessions are uploaded.

## Measurements and validation

On the development host, a synthetic SQLite dataset of 100,000 focus logs across 100 projects returned identical totals with a project/date filter: approximately 34 ms for a full scan and 1 ms with the project/timestamp index. EXPLAIN changed from SCAN to indexed SEARCH. This is a single synthetic measurement, not a phone performance guarantee.

Both additive cloud migrations were applied to local PGlite PostgreSQL. Owner read/write, cross-user read isolation, rejected cross-user insertion and retained deletion tombstones passed. Existing timer/project/backup tests and a dedicated SQLite dirty-tracking test were run; consult the checkpoint ledger for final results.

## Rollout and remaining gates

Cloud migrations were deployed on 2026-11-29: `20261129142023_project_focus_attribution`, `20261129142029_tasks_projects_sync`, and `20261129142122_harden_task_records_grants`. Live verification confirmed the nullable attribution column, indexes, row-level security and owner policy. The final migration removes inherited anonymous privileges and client TRUNCATE/TRIGGER permissions. Existing clients remain compatible.

The debug APK built and installed on 2026-11-29 has `PROJECT_FOCUS_CLOUD_ENABLED=true` and `TASKS_CLOUD_SYNC_ENABLED=true` compiled in. Keep these dart-defines on future builds that should use the deployed backend. Projects and tasks use the existing single-active-device workflow; arbitrary simultaneous writers are not supported.

On 2026-11-29 the connected Oppo CPH2691 was attached with both rollout flags true and hot restarted. SQLite reported version 7, six tracking triggers, four dirty projects and two dirty tasks. One debug hot-restart sample measured 319,807 microseconds for local storage startup and 1,363,777 microseconds to the first frame. This is not a cold-start/release benchmark or a before/after comparison.

Google native sign-in exposed an existing ApiException 10 configuration error. Browser OAuth fallback was added; the user added `modulix://login-callback` to Supabase's redirect allowlist and completed login. Live cloud verification then confirmed four projects and two tasks under one owner, matching the phone's migration tracking counts. The matching debug APK was installed with data preserved; its SHA-256 is `a74db53fb22c9c30fcfa48897cf38caf0a1423e4d9e2f10180f087b2e8c49f9a`.

Background alerts, battery/network measurements and a two-device round trip remain unverified. The restore journal is intentionally retained if recovery cannot complete, allowing the next startup to retry; storage exhaustion must be resolved before recovery can finish.
