# Feature Run 6 — Settings, Cloud Sync Resilience & Data Sovereignty Audit

## Overview & Execution Context
- **Run ID:** `RUN-06-SETTINGS-SYNC`
- **Associated Checkpoint:** `[CKPT-155]`
- **Scope:** Complete forensic audit and hardening of Settings, Cloud Sync Resilience, Single-Active-Device Lock, Dead-Letter Queue (DLQ), Authoritative JSON Backup/Restore, and Strict Ecosystem Invariants (zero in-app downloads, AppMetadata single source of truth).
- **Verification Environment:** Linux / Flutter 3.41+ / Physical OnePlus CPH2691 (`ba009d81`, Android 16 / API 36, 1264x2780 @ 560dpi).

---

## Forensic Audit Ledger: Settings, Cloud Sync & Data Sovereignty

| Screen / Feature | Component / File | Holy Grail Standard | Previous Status | Hardened Implementation | Verification Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Outbox Queue Lifecycle & DLQ** | `lib/services/database_service.dart`<br>`lib/services/sync_service.dart` | Durable SQLite Linear-style outbox queue (`sync_outbox`). Poison pills failing 5 times must transition to Dead-Letter Queue (`status = 'failed'`) and be masked from pending sync dispatch loops. | ✅ Implemented. | ✅ Verified & Hardened. Poison pills isolated, in-flight transactions masked, table-lock tracking validated. | Verified (`settings_sync_data_sovereignty_test.dart`) |
| **Single-Active-Device Lock** | `lib/services/sync_service.dart`<br>`lib/screens/settings/account_settings_screen.dart` | Only one device actively pushes mutations to Supabase per user account. When claimed by another device, local syncing is paused (`SyncStatus.pausedStandby`) until student taps "Make This Device Active". | ✅ Implemented. | ✅ Verified & Hardened. Standby state halts debounced background push loops, preventing split-brain corruption. | Verified (`settings_sync_data_sovereignty_test.dart`) |
| **Cross-Account Storage Purge** | `lib/services/sync_service.dart`<br>`lib/services/database_service.dart`<br>`lib/services/storage_service.dart` | Zero data leakage when signing in with a different account on a shared device. Full atomic database purge (`resetAllDatabases()`) and storage wipe (`StorageService.clear()`). | ✅ Implemented. | ✅ Verified & Hardened. Outbox, task items, projects, and time logs wiped atomically. Cursors cleared on sign-out. | Verified (`settings_sync_data_sovereignty_test.dart`) |
| **Authoritative JSON Backup & Restore** | `lib/services/backup_service.dart`<br>`lib/screens/settings/data_privacy_screen.dart` | Complete student data sovereignty. JSON export includes `app_state`, `time_logs`, `daily_tasks`, and `tasks_hub` (projects and items). Restore validates schema version, handles newer versions defensively, and restores atomically. | ✅ Implemented. | ✅ Verified & Hardened. Tasks Hub projects & items included in JSON and restored in SQLite transaction. Future schema rejection tested. | Verified (`settings_sync_data_sovereignty_test.dart`) |
| **Ecosystem Single Source of Truth** | `lib/config/app_metadata.dart`<br>`lib/screens/settings/about_screen.dart` | Version, build number, repo, support emails, and website URL must be read strictly from `AppMetadata`. | ✅ Implemented. | ✅ Verified. `AboutScreen.websiteUrl` and `AboutScreen.appVersion` bind directly to `AppMetadata`. | Verified (`settings_sync_data_sovereignty_test.dart`) |
| **Strict No In-App Downloads Policy** | `lib/screens/settings/about_screen.dart`<br>`lib/services/update_service.dart` | App updates and links must redirect exclusively to `https://modulix.pages.dev` via external browser launch (`LaunchMode.externalApplication`). Zero internal package installers. | ✅ Implemented. | ✅ Verified & Hardened. Tested and compliant with ecosystem security rules. | Verified (`settings_sync_data_sovereignty_test.dart`) |

---

## Test Verification Summary
- **Static Analysis:** `dart analyze lib/` -> **0 errors, 0 warnings** (100% clean).
- **Targeted Unit & Logic Tests:**
  - `test/settings_sync_data_sovereignty_test.dart` (**14/14 passed**)
- **Consolidated 6-Cluster Regression Suite:**
  - `test/clinical_analytics_widgets_test.dart`
  - `test/analytics_streak_theme_test.dart`
  - `test/focus_timer_deep_work_hardening_test.dart`
  - `test/tasks_hub_circadian_hardening_test.dart`
  - `test/curriculum_edition_hardening_test.dart`
  - `test/home_study_desk_hardening_test.dart`
  - `test/settings_sync_data_sovereignty_test.dart`
  - **Total:** **48/48 passed (100% green)**.
- **Included Checkpoint:** `[CKPT-155]` registered in `lib/config/app_metadata.dart` and `docs/BUILD_CHECKPOINTS.md`.
