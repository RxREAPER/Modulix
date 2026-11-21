# Feature Run 8: Per-User Auth Identity, Cloud Sync Beta Positioning & Live Auth-Powered Leaderboard

## Overview & Execution Context
- **Run ID:** `RUN-09-AUTH-LEADERBOARD-BETA-SYNC`
- **Associated Checkpoint:** `[CKPT-158]`
- **Scope:** Complete architectural refinement and user experience alignment:
  1. **Per-User Authentication as Core Identity:** Robust logins (Email, Magic Link, Google OAuth) binding doctors to their genuine profiles and study statistics.
  2. **Cloud Sync as Explicit "Beta Preview":** Transparent positioning of multi-device synchronization as an experimental preview in active development, reassuring students that local offline-first SQLite storage and JSON backups are their primary rock-solid storage.
  3. **Live Auth-Powered Leaderboard:** Direct synchronization of verified focus sessions to remote Supabase profiles (`record_focus_session`), enabling authentic global rankings against medical colleagues with interactive sign-in banners for guest users.
- **Verification Environment:** Linux / Flutter 3.41+ / Supabase Cloud Postgres / Physical OnePlus CPH2691 (`ba009d81`).

---

## 1. Product Architectural Refinement

### A. Per-User Authentication as Core Identity
- Every doctor possesses a distinct authenticated identity (`user_id`, email, doctor name, avatar character, and avatar color).
- Unauthenticated users remain 100% functional in local storage mode without artificial blockers on timers, tasks, or curriculum progress.

### B. Cloud Sync Repositioned as "Beta Preview (In Development)"
- **Settings Home (`SettingsScreen`):**
  - Account entry card rebadged with high-visibility `BETA` pill tag.
  - Subtitle explicitly declares storage mode: `Connected` vs `Local SQLite Storage (Guest)`.
- **Account Settings (`AccountSettingsScreen`):**
  - Added a prominent `Cloud Sync (Beta Preview)` informational card.
  - Explains that Modulix is designed offline-first: all notes, tasks, and timer logs live securely in local SQLite on this phone.
  - Recommends local JSON export (`Settings > Data & Privacy > Export Data`) as the primary reliable backup method.
  - Rebadged manual sync trigger to `Sync Now (Beta Preview)`.
- **Sync Diagnostics (`SyncDiagnosticsSheet`):**
  - Rebadged header with `BETA` pill tag.

### C. Live Auth-Powered Global Leaderboard
- **Focus Time Accumulation (`record_focus_session`):**
  - When an authenticated student completes study sessions in Focus Timer or logs focus time, `TimeLogsNotifier.logTime()` now invokes Supabase's `record_focus_session` RPC in the background.
  - The RPC atomically updates `daily_study_secs`, `weekly_study_secs`, `monthly_study_secs`, and `total_study_secs` on `public.profiles`.
  - It records `session_id` into the `recorded_focus_sessions` idempotency ledger, preventing double-counting.
- **Automatic Leaderboard Reactivity:**
  - `LeaderboardNotifier` listens to `timeLogsProvider`: whenever study time is logged or cleared, the leaderboard automatically re-evaluates standings.
  - Offline-to-online study time reconciliation ensures that previously recorded local focus time is synced to Supabase when the user is authenticated.
- **Leaderboard Screen UI (`LeaderboardScreen`):**
  - *Guest Users:* A clean, elegant callout banner: *"Compete on Global Leaderboard — Sign in to post your verified study hours live"* with a direct `[Sign In]` button.
  - *Authenticated Users:* A verified green capsule: *"Global Ranking Active • Signed in as [email]"* with verified checkmark.

---

## 2. Test Verification Ledger

| Pillar / Suite | Invariants Tested | Tests | Result |
| :--- | :--- | :---: | :---: |
| **Pillar 1 & 2: Client Auth Lifecycle** | GoTrue session, token refresh, shared device wipe | 3 / 3 | ✅ PASS |
| **Pillar 3: Single-Active-Device Lock** | Lease lock, standby pause, device reclamation | 3 / 3 | ✅ PASS |
| **Pillar 4: Durable Outbox & DLQ** | Transaction masking, 5-retry DLQ isolation, clean purge | 4 / 4 | ✅ PASS |
| **Pillar 5: Delta Sync & Zero Mocks** | Tombstone defense, LWW conflict resolution, zero dummy data | 3 / 3 | ✅ PASS |
| **Pillar 6: Auth Leaderboard & Beta Sync** | Auth-powered standing, reactive time log updates, duration formatting | 2 / 2 | ✅ PASS |
| **Consolidated Backend Suite** | `test/backend_sync_auth_security_test.dart` | **15 / 15** | **100% PASS** |
| **Consolidated Full Regression** | All 9 Hardening & Integration Suites | **73 / 73** | **100% PASS** |
| **Static Analysis** | `dart analyze lib/ test/` | — | **0 Errors, 0 Warnings** |

---

## 3. Git Checkpoint Verification
- **Commit:** `checkpoint(auth): per-user auth identity, beta sync positioning, and live auth-powered leaderboard [CKPT-158]`
