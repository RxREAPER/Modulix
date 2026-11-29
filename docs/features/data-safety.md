# Backup, restore, privacy and data deletion

## Storage owners

`StorageService` serializes/coalesces preference app-state saves and propagates
write failures. SQLite `DatabaseService` is version 7: v6 added project focus
attribution, v7 added task dirty tracking. Preserve WAL, foreign keys, legacy
database migration, indexes and additive upgrades.

`BackupService` exports app state, time logs, daily desk tasks and task hub rows
as schema-versioned JSON, with compressed cloud snapshots in user-vaults.
`RestoreJournal` stores a durable pre-restore snapshot of local tables and
modulix_/flowmd_ preferences, excluding auth credentials. Startup recovers an
interrupted restore before providers load; pending recovery keeps sync blocked.

## Restore contract

Validate sections before writes, exclude concurrent sync/restore, journal before
overwrite, replace time logs transactionally, refresh providers and reset
incremental cursors only on successful restore. Explicit restored task upserts
can override remote tombstones; ordinary edits cannot. Journal recovery restores
the prior dirty queue/outbox as well as visible data, including interrupted sends.
Do not call an export/import round trip verified unless the actual resulting
sections/IDs match; a valid JSON document alone is insufficient.

## Deletion boundaries and known limits

Settings Data & Privacy can clear focus logs/reset progress. Account cleanup in
`AuthService.purgeRemoteDataAndAccount` deletes user cloud rows and local stores,
then signs out. It must include task_records now that Projects sync exists.
Its current name is broader than its implementation: it does not itself call an
admin API to delete the Supabase Auth identity. Hosted Auth identity deletion and
storage failure behavior need a separate verified contract; do not claim full
account erasure solely because this method returns true.

Tests: `backup_service_test.dart`, `restore_journal_test.dart`,
`storage_save_queue_test.dart`, `database_optimization_test.dart`,
`domain7_backup_privacy_test.dart`, cloud/auth security and migration tests.
Run destructive restore, reset and account deletion on isolated fixtures/accounts,
not the user's connected installation. Private QA backups belong outside Git.
