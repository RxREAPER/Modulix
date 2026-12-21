# Modulix cross-agent handoff

This file helps Codex, Gemini, Antigravity, and other coding agents resume work.
Read `AGENTS.md`, `docs/WORKING_CONTEXT.md`, the feature index and
`docs/FEATURE_VERIFICATION.md` before feature work. Inspect the current code,
`git status --short`, and `git worktree list`: this note can become stale.

## Latest release — `v1.41.0+146` (`CKPT-276`, 2026-12-21)

- Published `v1.41.0+146` across Flutter (`lib/config/app_metadata.dart`, `pubspec.yaml`), `README.md`, `CHANGELOG.md`, `modulix_landing_page` (`https://modulix.pages.dev`), GitHub `origin/main`, and GitHub Release `v1.41.0` (`modulix-v1.41.0.apk`, signed with upload keystore v2 scheme and both cloud flags enabled via updated `tool/release.sh`).
- Prior temporary "Do not `git push origin main`" hold is lifted per explicit user request.
- Pre-existing unstaged WIP files (`lib/screens/onboarding/*`, `lib/screens/timer/focus_timer_screen.dart`, `docs/WORKING_CONTEXT.md`, `docs/features/app-shell.md`, `test/widget_test.dart`, `assets/*`, `docs/AGENT_LIVE_STATUS.md`, `supabase/.temp/`) remain intentionally unstaged and untouched in git.

## Coordination

- See `docs/AGENT_LIVE_STATUS.md` for an automatically refreshed Git status.
  It records file names and the latest commit, not the purpose of edits or test
  results. Agents still need to update this handoff with those details.

- Update this file after each meaningful change and before stopping or handing off.
  Keep it concise; link to the verification ledger and checkpoints for detail.
- Preserve all existing uncommitted and untracked files. Do not reset, clean, stage,
  or commit another agent's work without coordinating ownership.
- For simultaneous edits, use separate worktrees with clearly assigned tasks.
  Worktrees start from a commit; uncommitted changes need an explicit safe handoff.
  Integrate completed work deliberately and resolve conflicts with current code.
- Assign one owner at a time for the connected phone, Flutter debug session,
  backend and shared deployment operations. Check actual process and device state;
  do not rely on old session IDs or assume an agent is still running.
- Do not put credentials, personal data, or private backup contents in this file.

## Current design language & Progress work — 2026-12-21

- Canonical design rules now live in `docs/DESIGN_SYSTEM.md` and are linked from both repo `AGENTS.md` and `/home/safi/SAFI/AGENTS.md` (`CKPT-273`). `docs/features/progress-current.md` is updated to match `CKPT-267`–`CKPT-272`.
- Debug APK `df89b8b4a651346feeb23cc38be5f1f85a43014c9fc4790686464e7b2a33401e` (`245M`, `CKPT-267`–`CKPT-269`) was installed and cleanly launched (`PID=19108`, zero runtime/overflow/Supabase errors) on Oppo `CPH2691` (`ba009d81`).
- `CKPT-270`–`CKPT-272` upgraded the 3 main Progress hub cards (`_LivingHubStage`: breathing nebula/waves/motes, distinct rotating orbital cores, zero nested boxes) and were hot-restarted live on Oppo (`Restarted application in 18,894ms`); pending next APK build.

## Current personalization & leaderboard work — 2026-12-20

CKPT-255..257 shipped MBBS academic context (`MbbsYear`, `TargetExam`, optional
`targetExamDate`), `Self-Study` edition notice, complete removal of leaderboard
level tags (`RankBadge`/`UserLevel`) replaced by `YearTag`, temporary no-end-date
`StudyGoal`s + zero-friction Solo Study (`Just study`, SQLite v9, no activity
microanalytics), and the backend-backed Adaptive Study Style Engine (`StudyStyleStudioScreen`,
dynamic `HomeScreen` composition, SQLite v10, Supabase migrations
`20261220090511`, `20261220090858`, and `20261220091257`).

CKPT-258 redesigned Study Goal (`GoalTargetDial` + `GoalSubjectDeck`),
Profile Edit MBBS/Exam (`MbbsJourneySelector` + `TargetExamDeck`), and stripped
`StudyStyleStudioScreen` down to a pure animated Study Orientation showcase
(backend/DB schema preserved). Zero-screenshot verification passed (`0` lint
issues, `11/11` tests including `360px @ 2×` overflow checks).

- **Left untouched:** Uncommitted onboarding WIP files (`lib/screens/onboarding/*`,
  `docs/WORKING_CONTEXT.md`, `docs/features/app-shell.md`, `test/widget_test.dart`,
  `assets/images/catalogue-*.webp`). `lib/screens/timer/focus_timer_screen.dart`
  is left unstaged because it contains both the onboarding `preview` WIP diff and
  the two Phase 2 hooks (`noteOverride` + `selectGoalTarget`).
- **Device verified (2026-12-20):** Debug APK (`245M`, SHA-256 `eadc8a2d…`, both cloud defines enabled) installed over wired USB on Oppo `CPH2691` (`ba009d81`). SQLite migrated `v8 → v10` preserving `4` projects, `22` tasks, and `22` time logs; `study_goals`, `personalization_state`, `personalization_snapshot`, `track_study_goals_*` triggers, and `time_logs.{task_id,goal_id}` confirmed. Home adaptive banner (`Try Planner First?`), `StudyGoal` card, `ProfileEditScreen`, `StudyStyleStudioScreen`, `SyllabusEditionScreen` (`Self-Study` notice), `LeaderboardScreen` (zero levels/chips), and `TaskPickerSheet` (`[Just study] [Set goal]` strip) visually verified with zero Flutter/SQLite/Sync errors.
- **Open / Pending:** Minor polish items noted on device (style card 2-line blurb ellipsis truncation; `Edition 8` `"Activate"` pill wrap); pushing local commit `2f98cc6` to `origin/main`; deploying `modulix_landing_page`; optional RLS decision for pre-existing `modulix_private.leaderboard_offsets`; next phase is the architecture/data-model spec and new onboarding setup flow.

## Current onboarding work — 2026-12-14

CKPT-254 replaces the five-slide flow with a study desk, an opening atlas
edition picker, and three first activities. See the app-shell reference and
the verification ledger. The device uses Settings → Feature Tour for replay.

## Previous handoff

- **Updated:** 2026-12-13 (Antigravity session — Progress redesign & v1.40.0+145 release).
- **Project:** `/home/safi/Downloads/modulix main project`, branch `main`
  (`v1.40.0+145`, Build `CKPT-253`).
- **Completed:** Redesigned Progress overview cards (`Projects`, `Tasks`, `Focus`)
  in `lib/screens/analytics/analytics_screen.dart` (with wrapping `2×` headers);
  added `ProjectInsightsPage`, `TaskAnalyticsDetailPage`,
  `FocusSessionHistoryPage`, and `AnalyticsNavigation`; wired
  `/analytics/project/:projectId`, `/analytics/task/:taskId`, and
  `/analytics/focus-history` in `lib/app.dart`; added `TimeLog.taskId` (SQLite
  v8 `time_logs.task_id`, backup JSON, `FocusTimerNotifier`) and unified
  single-count project/task attribution; updated `v1.40.0+145` across Flutter,
  web portal (`constants.ts`), README, debug Oppo APK, GitHub Release, and
  Cloudflare Pages.
- **Verification:** `flutter analyze --no-pub --no-fatal-infos` clean (0 issues);
  full `flutter test` (`617` passed, `12` skipped) + post-fix `18/18` Progress
  tests passed. Connected Oppo `CPH2691` (`ba009d81`) updated to debug APK
  `v1.40.0+145` (`adb install -r`); SQLite upgraded v7 -> v8 preserving `3`
  projects, `21` tasks, and `22` logs (`13h 13m 23s`), and Progress/detail/history
  flows verified against local records.
- **Open / Pending:** Light-theme device inspection remains open. Cloud
  `time_logs` sync omits `task_id` until a Supabase schema migration adds that
  column.
- **Note for next agent:** Preserve existing untracked screenshots/assets in
  `assets/`, `docs/AGENT_LIVE_STATUS.md`, and `supabase/.temp/`.

## Copy this prompt into another agent

> Work on Modulix at `/home/safi/Downloads/modulix main project`. First read
> `AGENTS.md`, `docs/AGENT_HANDOFF.md`, `docs/WORKING_CONTEXT.md`, and
> `docs/FEATURE_VERIFICATION.md`. Check Git status and existing worktrees.
> Preserve existing changes, coordinate shared resources, and update the handoff
> after meaningful work. My task is: [describe the task].
