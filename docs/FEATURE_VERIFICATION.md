# CKPT-253 & v1.40.0+145 Progress redesign, full suite, and Oppo APK build

Full `flutter analyze --no-pub --no-fatal-infos` passed with zero issues. Full
`flutter test` passed `617` checks (`12` skipped isolated-backend integration
tests) and flagged `1` narrow-screen large-text overflow in
`progress_matrix_integration_test.dart`; extracting `_ProgressCardHeader` with
`Wrap` in `lib/screens/analytics/analytics_screen.dart` resolved it (`18/18`
passing checks in `progress_matrix_integration_test.dart`,
`progress_redesign_test.dart`, and `progress_overhaul_test.dart` plus clean
`flutter analyze`). Prior targeted run across all 15 analytics/attribution suites
(`68` tests) also passed.

Debug APK `v1.40.0+145` (`226,465,931` bytes, SHA-256
`37460746f37a3660a14ac25ddbc9bc0b4c3bb9f69adf7e3188e3087dd03e7bbf`, v2 signer
`0e03f07b2c43284d53413be31eb313b110f3971a1d5b30df60200a440b0bb0e9`, with both
`TASKS_CLOUD_SYNC_ENABLED=true` and `PROJECT_FOCUS_CLOUD_ENABLED=true`) was
installed onto Oppo `CPH2691` (`ba009d81`) via `adb install -r` and cold
launched. Local SQLite upgraded cleanly from `user_version=7` to
`user_version=8` (`time_logs.task_id` present), preserving all `3` projects,
`21` tasks, and `22` focus logs, and Progress launched cleanly with dark theme.

Pre-install interactive verification via `flutter attach` on `ba009d81` also
verified Progress cards, `Focus & Pomodoro Log`, `Project review`, `Project
insights`, `Task review`, `Task details`, project/task-filtered `Session
history` (`Clear` reset), and five-level Android Back navigation against the
same local dataset (`47,603s` / `13h 13m 23s` all-time, `12h 20m 34s` in 7D).
Remaining open: light-theme visual inspection on device and Supabase `time_logs`
`task_id` cloud schema migration.

---

# CKPT-249 Tasks page refinement

Scoped analysis and 21 task/project workflow tests passed. The Tasks widget
suite additionally verifies that a failed deletion leaves the task visible and
reports the error. Hot reloaded and visually inspected the Tasks page on Oppo;
the list and completion controls were not exercised against live records.

---

# CKPT-248 module scheduling device review

On the Oppo, read-only inspection of the local task database and UI matched
two module projects with a pace of two videos per study day. At 03:20 on
December 13, the configured 05:00 boundary made December 12 the current study
day. Both Home project cards and the Tasks page showed each project's first
two videos as Today and the next videos as Tomorrow. One project detail page
also showed the correct video numbers, exact durations and days. The Tasks
Upcoming list showed later video tasks with their associated project names.
No task records were changed during this review.

---

# CKPT-247 Module project task scheduling

Scoped analysis, 21 task/project tests and six project setup/workflow tests
passed. Tests cover a two-video daily pace, deadline scheduling, completion
preservation, today-first project preview, edition metadata and duration.
Hot reloaded on the Oppo and inspected an existing module project. Its project
card showed videos 57 and 58 as Today and 59 as Tomorrow with durations. Home
Today remained limited to standalone tasks. No project data was changed on the
device. Missing or unavailable curriculum metadata does not invent a video
number or duration.

---

# CKPT-246 Home clock and Tasks day view

Scoped analysis and 31 targeted tests passed. Clock widget tests check long
navigation gaps, background/resume, minute wrap, reduced motion, 24-hour time
and a narrow layout with large text. Startup tests render Home through the app
router. Task widget tests check matching overdue and open row dimensions,
current-day completions, history, and the three-task project preview with today
first. On the connected Oppo, Flutter hot restart loaded the changes. The Home
clock rendered after returning from Tasks. The Tasks page displayed open work
followed by completed-today items, and Completed retained Today, Yesterday and
Past 7 Days. An overdue row was not available for visual inspection.

---

# CKPT-245 Tasks entry and project identity

Eleven task, project and workflow tests passed. The Tasks Hub test verified that
adding in Tomorrow saves a standalone task for the next configured study day.
Hot reloaded on the Oppo, opened a Home project to check the matching detail
header, and opened the inline Tasks editor. No task was saved on the phone.

---

# CKPT-244 Home project card accents

Scoped analysis and eight Home and project widget tests passed. Hot reloaded on
the Oppo and reopened the Home project card. The phone showed one active project.
The Home widget test exercised a list of three active projects.

---

# CKPT-243 Home Projects panels

Scoped analysis and eight project and Home widget tests passed. The new Home
Projects section was hot reloaded on the Oppo. Its project header, progress,
three task rows and add action were visible. Tapping the header opened the
matching project detail.

---

# CKPT-242 Home task grouping

Scoped analysis and 10 task and project tests passed. The Home widget test
checked section membership, excluded archived projects and saved through the
third project's editor. Hot reload succeeded on the Oppo. Opened the new writing
line from a Home project without creating a device task.

---

# CKPT-241 Inline task creation

Scoped analysis and the project workflow, task widget and focus rules checks
passed. The Oppo required a hot restart because HomeTasksCard gained state.
Opened the inline task field on Home on the phone. The widget test exercised
saving into a project and Today. No task was saved on the phone.

---

# CKPT-240 Task composer removal

Scoped analysis and eight task/project workflow tests passed. The removal was hot
reloaded on the connected phone. Creating or editing tasks through the removed
composer is unavailable pending a replacement. No APK was built.

---

# CKPT-239 Task project selector removal

Scoped analysis and eight task/project widget tests passed. The change was hot
reloaded on the connected phone. Existing task project IDs remain intact.
No APK was built.

---

# CKPT-238 Task composer and focus target

Scoped analysis and 11 existing project, task editing and focus attribution tests
passed. The composer and target picker opened on the Oppo after hot reload. The
compact final composer opened with no date controls. Creating a real task and
finishing a timer session were not performed on the user's device. APK pending.

---

# CKPT-237 Task and focus connections

Scoped analysis passed. Twelve existing task, project workflow and focus attribution
tests passed. The updated Home, Today and timer picker require device verification.
No APK was built for this checkpoint.

---

# Debug APK — December 5 Progress and Focus update

Debug APK from source `3a67779` was built with both cloud flags, passed archive
and v2 signature verification, and was installed over the existing app on the
Oppo without clearing data. Progress, Focus review and the separate session
history opened with existing records. See the build manifest for the artifact
hash and remaining verification limits.

---

# CKPT-232 Focus review and session history

The Focus review now shows a selected-period total and an active-day ring. Three
recent entries lead to a separate searchable history page, grouped by study day
and rendered lazily. Each entry uses recorded duration, timestamp, activity and
available subject, chapter and project details; unrecorded start times are not
inferred. Focused tests passed for older-session search, details, project links,
storage errors and large text. Analysis passed, and the full suite passed 579
tests with 12 isolated-backend skips. The page was hot reloaded and opened on
the Oppo; no APK was built or installed.

---

# CKPT-231 streak reminder and leaderboard review

Focused tests exercise dated reminders, study-day rollover, DST, actual SQLite
activity and platform-channel scheduling after task completion and saved focus.
Seven one-shot alerts are replenished on app use; they stop after a week without
refresh. On the connected Oppo, the updated source was hot restarted and Android
reported the scheduled one-shot alarms; actual Android/OEM delivery remains
unverified.
A full-suite run exposed an unhandled shared database-initialization error; the
fix, concurrent-failure test and backup/sync regressions passed. The final full
suite passed 579 tests with 12 isolated-backend skips, and analysis passed. No
APK was built.

Read-only production checks found owner-only RLS for profiles and time logs,
anonymous access to the public leaderboard RPC but not the credit RPC, and no
non-positive, future-dated or over-24-hour rows among 87 stored sessions at the
time of inspection. This does not authenticate study: client-reported offline
sessions can still be fabricated. The owner chose to retain offline and online
sessions in the leaderboard with this limitation. Existing scores and logs were
not changed.

---

# CKPT-230 task and project read errors

SQLite failure fixtures verified that missing task or project storage produces an
error rather than zero records. Both reviews expose retry, and the Progress
summary displays unavailable instead of perpetual loading. Tasks Hub and review
navigation checks passed. The full suite passed 572 tests with 12 isolated-backend
skips; static analysis passed. The updated reviews opened on the connected phone;
the storage-failure and retry states were not induced on the user's live data.
No APK was built.

---

# CKPT-229 Progress audit — December 5, 2026

Focused checks cover actual SQLite focus/project totals and timer attribution,
repeated finish calls, study-day and India-time leaderboard boundaries,
completion history, future/duplicate records, load failures, subject QBank
fallback, matrix activity, and large-text Focus, Subject and leaderboard views.
Flutter analysis passed. The final full run passed 568 tests with 12 isolated-
backend skips. The earlier full run exposed a stale future-streak expectation
and a large-text overflow; both were fixed and passed in focused reruns.
A further affected-screen regression run passed all 23 tests. Live-device
review on the connected Oppo opened Progress, Task review, Project review, Focus,
Leaderboard, Subject Mastery and the current Tasks Hub. Task and project review
both showed one recent completion. This was a live debug preview, not a fresh
install or exhaustive data reconciliation. No APK was built or installed.

Scope limits: existing records without project identifiers cannot be reliably
reattributed; leaderboard scores are client-reported and can lag until sync;
streak reminders now use the same activity sources in source code and have a
seven-day scheduling horizon; physical-device notification delivery remains
unverified. Isolated multi-device/backend and
real-world OEM behavior are not established by these local tests.

---

# Feature logic and device verification

## Analytics dashboard visuals — CKPT-226–228

- Replaced flat task and project review summaries with a task progress ring,
  portfolio overview, project identity and status treatments, and selectable
  seven-day completion bars. Empty schedules and projects needing setup remain
  explicit; project activity labels archived history and focus is recorded time.
- Focused visual, navigation and large-text checks passed before final color and
  wording refinements; final focused checks and analysis passed. Both screens
  were viewed on the Oppo, chart selection was verified, and refinements hot
  reloaded in the live debug session. Both empty dashboards also passed a 2×
  text-size check across all five themes. No APK
  was built or installed; the installed build remains `86453e9`.

## Tasks and project review — CKPT-221–225

- Flutter analysis passed; the full suite passed 548 tests with 12 isolated-backend
  tests skipped. Focused tests cover task counts, study-day boundaries, archived
  history, actual routing, cleanup, backup and sync.
- The retired history cleanup is deployed for all accounts. The hosted table
  has zero retired dates and a digest of other legacy row fields matched before
  and after. Both legacy history preference keys on the connected Oppo are now
  empty. Offline devices clear local history after updating; existing external
  backup files are not modified, but restore filters their retired history.
- Source commit `0054d9e` is running on the Oppo via `flutter attach` and hot
  restart, with both cloud flags. Progress opened Task review; its link opened
  Project review and the return link opened Task review again. The page is left
  open for user review. This is a live preview, not an installed APK.
- The user requested no APK build or install until they say so. The previous
  installed debug APK remains from `86453e9`. See [route audit](tasks-analytics-route-audit.md).

## December 5 quiet audio audit — CKPT-220

- User reported the audio sounds fine and asked for no quiet sections in any
  recording. FFmpeg silence scan at -55 dB for 0.1 seconds found short quiet
  pauses in keyboard and none in the other nine loop files. A soft continuous
  broadband bed fills keyboard pauses; re-scan found zero qualifying intervals
  across all ten files. This numerical check does not establish subjective sound
  quality; the revised keyboard sound still needs a device listening check.
- Removed the visible quick-mixes section; individual tracks and volume remain.
  Analysis and 14 focused UI/theme tests passed. Debug APK from `86453e9`
  installed on the Oppo, and the ambient page showed categories and volume with
  no quick-mixes section. User volume remained 42%. Keyboard listening remains
  pending. APK SHA-256 `5d14375afbcfc26592f8bc5b006f3a8b3f85e048335f7e90ee8f3118b3d365fc`.

## December 5 redesigned focus debug build

- Debug APK built from `96bde29` with both cloud flags. ZIP and signature checks
  passed; SHA-256 `106e56bcca4be3ddd3f9957a79f20bdcfd16ee88f3e24bded42fb8fa8cd4bb57`.
  Installed on the Oppo via `adb install -r` after reconnecting. The installed
  setup showed the requested icons and the ambient page switched categories.
- A temporary timer showed center focus time 24:57 while the Total Break subtitle
  advanced to 00:00:13. Reset succeeded and no temporary QA focus log was present.
- The phone previously showed the redesigned setup, chosen icons and simplified
  ambient page via hot reload. A rain track registered an Android stream, but
  listening feedback on its loop point remains pending. Individual loop listening
  have not been confirmed. Battery guidance was visible when restricted, hidden
  after a temporary exemption, and visible again after the original restriction
  was restored and the app resumed.

## December 4 simplified ambient page and icons — CKPT-219

- Replaced the ambient page with categorized sound cards, a persistent overall
  volume and collapsed quick-mix and per-track controls. Hot reload displayed the
  layout and Nature category on the Oppo; existing selected sounds were preserved.
- The user-selected Flaticon Pomodoro, timer and coffee-break assets are included
  with individual author/source links in About. Ambient/theme widget tests passed
  14 and analysis passed. Hot reload showed the selected icons on the Oppo.
  Final APK/device verification remains pending.

## December 4 session setup redesign — CKPT-218

- Responding to the requested major redesign, replaced the target, mode and
  duration controls with new card and rhythm layouts. Analysis and the focused
  42-test run passed. On the attached Oppo, hot reload displayed the redesign;
  both modes switched, the target placeholder remained accurate after mode change,
  and focus increments were restored 25 → 26 → 25 minutes. No session was saved.
- This is live debug source; the installed APK predates CKPT-218. Final build and
  installed-device verification remain pending.

## December 4 focus timer changes — CKPT-216 (in progress)

- Ten source tracks were processed into nonempty Vorbis loops with end trimming
  and crossfades. The generated assets decode and have measurable sound at their
  boundaries. This is not a substitute for listening on Android.
- Full suite passed 539 with 12 skipped. A final four-file focused rerun passed
  42 checks, including the new break display regression; final Flutter analysis
  passed. Debug APK from source `382b62b` installed successfully; SHA-256
  `bd2b32888567ccdf4972c1be7b7f26bff19bf99738a1c14549d3ab8e71cb824a`.
- The installed app retained Home data. Setup and ambient sheets opened; setup
  copy was corrected, rebuilt and visually rechecked. The background picker
  showed the six remaining backgrounds without Studio Light. Rain was selected,
  Android reported an active stream, and the temporary mix was cleared. The
  listener's assessment of the loop is pending. Real-device break display and
  battery-setting change/recheck remain unverified.

## December 4 leaderboard boundary copy — CKPT-215

- Analysis passed and hot reload applied the corrected per-member India-time
  study-day wording. Weekly copy visibly wrapped on the connected Oppo. The
  installed APK predates this small copy fix; the live debug session has it.
- Post-optimization hosted read-only role check: anonymous profiles visible 0;
  anonymous and authenticated roles have no private-schema usage or profiles
  TRIGGER privilege. The public leaderboard bundle remained callable by anon.

## December 4 final device and concurrency checks — CKPT-214

- Installed debug APK opened to Home with the softened Catalyst background,
  readable greeting and retained project data; Settings showed the account
  connected. The installed leaderboard displayed the full weekly reset text.
- Live scoring round trip used uniquely identified temporary records. With the
  app's connectivity probe forced offline, a 41-second local record did not reach
  the server or change its 4,078-second baseline. On restoring connectivity,
  sync uploaded it once and the leaderboard reached 4,119. A 31-second online
  record produced 4,150; two repeat syncs left one remote row and no extra credit.
  Exact guarded cleanup removed both temporary local/remote rows and the one RPC
  credit; a final forced sync confirmed original local/remote counts 2/2,
  leaderboard total 4,078, daily 0 and pending outbox 0. Probe restored to null.
- A temporary 25-minute focus timer was started from an idle timer and the app
  force-stopped. After 12 seconds stopped and relaunch, the mini timer recovered
  at 24:22 and later showed the temporary target and elapsed focus. The timer
  was reset without finishing; zero QA logs and two original local logs remained,
  pending outbox 0. This tests force-stop recovery, not OS background eviction or
  alarm delivery while force-stopped.
- An isolated PostgreSQL 16 instance tested overlapping focus RPC calls. Two
  calls sharing an ID recorded once and returned duplicate for the other; two
  different IDs both recorded, with four fixture records totaling 240 seconds.
  Concurrent online/offline inserts resulted in 172 leaderboard seconds despite
  the editable profile counter being set to 99,999.
- Native PostgreSQL with 1,001 profiles and 100,003 logs measured 1,863 ms for
  the leaderboard bundle. Materializing period boundaries per profile reduced
  the same local query to 607 ms. On 1,001 synthetic profiles with varied start
  hours and 100,000 varied timestamps, reference and optimized totals differed
  in zero rows. Hosted migration `20261204074643` deployed; read-only reference
  comparison also found zero differing rows and security advisor findings were
  unchanged. These are local synthetic timings, not production load guarantees.
- Audible playback awaits user listening confirmation. Two-device takeover,
  isolated-account switching, long-term battery/Doze and production load tests
  remain open; do not claim they have passed.

## December 4 session-derived leaderboard — CKPT-213

- User selected counting online and offline sessions. The prepared migration
  derives public standings from synced logs and a private one-time historical
  offset rather than editable profile counters. The migration locks both source
  tables and refuses cutover if visible accounts' daily, weekly, monthly or
  lifetime profile totals disagree with their synced logs. It preserves hidden
  legacy differences and clears their offset when study history is cleared.
- Isolated PGlite checks passed baseline retention, profile-counter tampering,
  online/offline inserts, duplicate upsert, owner/anonymous/hidden privacy,
  future/negative values, daily offset expiration and clearing. A separate
  mismatch fixture verified cutover rejection. A 102-profile / 10,000-log PGlite
  bundle measured 329 ms; this is not a production load benchmark. A hosted
  read-only preflight found five visible profiles and no score/log mismatches.
- Hosted migration `20261204070721` applied. All four five-entry leaderboard
  content digests matched before/after. Anonymous role saw zero profiles, five
  leaderboard entries and no hidden standing; anon and authenticated roles lack
  private schema access; a hidden account could read its own unchanged historic
  total. Connected phone displayed the five entries after cutover. Its active
  call indicator appeared, so further device interaction stopped.
- Focus durations remain client-reported; this design prevents editing profile
  counters from changing standings, not fabrication of time logs or proof of
  actual study. A real-device offline/online scoring round trip, real concurrency
  checks and production load measurements remain pending.
- Final debug APK built from source commit `05c99df` with both cloud flags. ZIP,
  package/version and v2 signature checks passed; SHA-256
  `31f9e1187fd104ff71dc6e78512b2d95207f13b5c00948207dbde75b48e74b18`.
  Final analysis passed. After user asked to continue, `adb install -r` succeeded
  on the Oppo and Android reported `MainActivity` resumed with version
  `1.39.0+144`. An incoming-call overlay obscured the screen, so post-install
  visual verification remains pending; call controls were untouched.

## December 4 post-migration phone check

- The connected Oppo launched the installed debug app, retained its signed-in
  session and loaded five visible server leaderboard rows through the deployed
  privacy projection. Settings also displayed Account & Sync as Connected. This
  is a status observation, not proof of a full sync cycle. This was a read-only
  navigation check; no focus sessions
  or profile values were created or changed. The installed APK still precedes
  CKPT-208–210; their Dart UI changes require the final debug build.

## December 4 trigger privilege hardening — CKPT-212

- Hosted migration `20261204064437` revoked TRIGGER on the six legacy public
  tables from public, anon and authenticated. Isolated grant fixture passed.
  Hosted privilege checks found zero client TRIGGER grants, all six service-role
  TRIGGER grants and all six authenticated SELECT grants retained. Existing
  security advisor warnings remained. RLS and ordinary app DML were unchanged.

## December 4 focus credit hardening — CKPT-211

- Hosted migration `20261204064123` validates session ID and duration, locks the
  profile before the duplicate check and handles an insert conflict without
  crediting twice. An isolated PGlite fixture checks invalid input, ownership,
  sequential duplicate IDs and accumulation. PostgreSQL row locking is used for
  concurrent calls, but a separate concurrent integration test remains pending.
- Hosted rollback-only checks rejected negative, missing-ID and foreign-owner
  calls. Anonymous execution remains denied. Sessions longer than 86400 seconds
  or older clients omitting session IDs now receive an error from the RPC; normal
  local log persistence/sync still runs separately. This changes legacy RPC
  behavior and should be verified with representative older clients.
- Direct authenticated profile aggregate writes remain permitted, and a device
  can submit self-reported sessions. Score integrity remains a release blocker.
- Focused client leaderboard, model, podium and community checks passed 12/12
  after the hosted changes. The `focus_credit.mjs` fixture can be run with
  `PGLITE_MODULE` pointing to an installed PGlite module and the migration path.

## November 30 privacy and theme follow-up — CKPT-210

- Hosted migration `20261130095454` replaces public profile-row SELECT with
  owner-only access and exposes the existing narrow leaderboard projection via
  a security-definer function. The caller may request only their own private
  standing. Isolated PGlite fixture passed anonymous, owner, foreign-user and
  hidden-profile checks. Hosted role checks: anonymous sees zero profile rows,
  five leaderboard rows and no hidden standing; authenticated fixture owner sees
  one own profile and zero foreign profiles. Existing direct leaderboard fallback
  can no longer read other profiles if the RPC fails.
- Security advisor flags the intentionally public security-definer leaderboard
  projection and authenticated focus RPC, plus disabled leaked-password
  protection. The focus RPC and owner-writable aggregates still allow scores to
  be manipulated; score integrity is not resolved by the privacy migration.
- A counts-only hosted reconciliation found all five visible profiles' lifetime
  totals match their synced logs. Across all 16 profiles, 11 totals differ and
  positive aggregate excess is 26,336,948 seconds; this includes hidden test
  profiles and does not identify the cause. Do not blanket-recalculate or delete
  historical values. Offline focus durations originate on the device: restricting
  score writes and deduplicating credits cannot establish proof of real study.
- All five Home palettes were inspected after the softer mesh hot reload; the
  original Academic theme was restored. White greeting had low contrast on light
  canvases; CKPT-210 changes it to theme foreground. Analysis passed and hot
  reload succeeded. Final APK build deferred until backend work is complete.

## November 30 continued device verification — CKPT-209

- Flutter attached after a fresh launch and hot reload updated both pending
  libraries. Academic Home displayed the softened background and the weekly
  leaderboard schedule wrapped to show its full India-time text. This is a live
  Dart update; the installed APK still predates CKPT-208/209.
- A temporary native alarm was scheduled with exact permission, and notification
  2001 arrived while Android reported `mWakefulness=Dozing` and
  `mDreamingLockscreen=true`. This verifies notification delivery under the
  observed screen-off state, not audible sound, full Doze idle or process death.
  Debug connection dropped during sleep. After unlock, the app's cancellation
  methods cleared the temporary alarm and notification; notification 2001 was
  absent from Android's active NotificationRecord list (historical entry remains).
- Reloaded CKPT-208/209 after reconnection. The softened Midnight Home was
  inspected and Academic was restored and confirmed in Theme Studio. Other
  palettes have not all been assessed with the revised effect.

## November 30 resumed phone check — CKPT-208

- Installed leaderboard opened and showed five ranked server rows plus the
  separate visibly labeled sample-name strip. Weekly reset text was truncated on
  the phone. Screenshot: `/home/safi/Documents/modulix-ckpt207-progress-final.png`.
  CKPT-209 permits two lines; analysis passed, but it has not been loaded on the
  phone and requires a device recheck.
- Home screenshots of the installed Daylight, Midnight and Catalyst palettes
  showed that the mesh remained prominent, particularly in Midnight and
  Catalyst. CKPT-208 further reduces Home-only motion and strengthens its canvas
  blend. Analysis passed. The changed source has not been loaded on the phone:
  Flutter attach failed, and the phone subsequently displayed a call screen.
- The prior Academic palette was restored and its active selection confirmed.
  Naturalist remains unchecked. A clean app relaunch and second Flutter attach
  attempt reached file sync but lost the device connection before hot reload;
  CKPT-208 remains unverified on the phone.
- Score integrity, broad profile visibility, locked-screen alarm delivery,
  two-device sync and other ledger items remain open; do not claim release-ready.

## November 30 final leaderboard and checkpoint validation — CKPT-207

- Final serialized Flutter suite passed **539 checks** with **12 production-backed
  leaderboard/Realtime checks skipped**. Log:
  `/home/safi/Documents/modulix-final-full-suite.log`. The full run included the
  community strip before its heading was changed to explicitly say “Sample Study
  Community”; the revised heading then passed the focused community, leaderboard
  and podium run (11/11). Final `flutter analyze --no-pub` is clean.
- The strip presents 30 shuffled, name-only sample entries in a separate
  unranked area. Its visible heading identifies the names as samples. It has no
  server data, scores, IDs or impact on leaderboard totals/ranks.
- Debug universal APK built from source commit `3ad80ae` with both cloud rollout
  flags enabled. ZIP integrity, `com.modulix.app` / `1.39.0+144`, debuggable
  manifest and v2 signature passed. SHA-256:
  `5c6f1124467b9bf5a15c1f188c7620fa348f2e6a5e6de1dc37e29162f113cebb`;
  signer certificate SHA-256:
  `0e03f07b2c43284d53413be31eb313b110f3971a1d5b30df60200a440b0bb0e9`.
  `adb install -r` succeeded after matching the installed and new signing
  certificates. The app launched to `MainActivity`, and Home showed existing
  data. Screenshot: `/home/safi/Documents/modulix-ckpt207-device.png`. During
  leaderboard navigation, an active Android call screen appeared, so the device
  check stopped before confirming the strip on phone. Hosted test
  accounts remain hidden by reversible visibility changes, with their records
  retained. The hosted leaderboard is still not release-ready: aggregate score
  writes and broad profile visibility require a compatible backend/client design.

Audit started 2026-11-29. This ledger distinguishes implementation review,
automated tests, device observations and hosted checks. Feature ownership and
contracts are in [features/README.md](features/README.md). No claim here establishes
that every possible feature/platform/account scenario has passed.

## November 30 continued checks — CKPT-203

- Leaderboard data audit: ten fixed-ID seed profiles identified by the legacy
  server test were hidden using exact ID/name and no-log guards. All ten became
  invisible; six other profiles remained visible, and the hosted bundle returned
  six rows. No profiles or logs were deleted. The owner then confirmed that
  TEST 01 was a test account; it was hidden and five profiles remain visible.
  Server and Realtime tests that
  used production are skipped until isolated fixtures exist.
- The device loaded the six hosted profiles after hot restart; confirmed seed
  names disappeared, All time and 05:00 India-time labels appeared, and no new
  podium overflow was logged. A temporary native alarm delivered notification
  2001 and was cleared, but lock state was not established at delivery.
- The hosted `profiles` policy permits owners to update aggregate counters, and
  `record_focus_session` accepts client-provided positive and negative durations.
  Its idempotency check/insert also needs a concurrent-call audit. This is not a
  tamper-resistant leaderboard; coordinated backend/client design and isolated
  verification remain release blockers. No schema change was deployed.
- The current visible-profile SELECT policy applies to whole profile rows, which
  include device and preference columns beyond leaderboard needs. Both client
  roles have table SELECT; replace broad access with a minimal public projection in
  a backwards-compatible rollout; do not claim leaderboard privacy is complete.
- Hosted migration `20261130074209` revoked TRUNCATE from `public`, `anon` and
  `authenticated` on the six legacy public tables. Queries confirmed zero
  effective TRUNCATE grants for client roles, unchanged SELECT access, and
  retained service-role TRUNCATE. Ordinary DML and RLS were not changed.
- Post-migration security advisor still flags the authenticated executable
  security-definer focus RPC and disabled leaked-password protection. RPC
  ownership checks exist, but its counters and concurrency need further work.
- Broad Flutter run passed 538 checks with 12 production-backed tests skipped
  (`modulix-leaderboard-full-suite.log`). It began before the name strip was
  added. The subsequent focused run passed 25 checks including strip layout,
  leaderboard empty/outage handling, podium animation and Progress rules
  (`modulix-community-rerun.log`). Its first attempt failed to compile a Dart
  callback; that was corrected before the successful rerun.

- After a cold launch of installed CKPT-200, Home showed existing records and
  Settings showed the persisted account as connected. This does not establish
  that startup sync ran or that account switching is safe. Supabase initialized;
  Firebase reported missing platform options and used local diagnostic mode.
- Theme Studio selected Midnight and returned to the original Daylight theme.
  Notification settings opened. These observations are functional checks, not
  visual or large-text audits.
- Home's theme-reactive background now moves at 40% speed and is blended into
  the canvas. Analysis passed and hot reload succeeded; cross-theme visual
  assessment is still pending. The installed APK has not been rebuilt.
- Isolated restore-journal, backup, privacy and ambient-audio tests passed 16/16
  (`/home/safi/Documents/modulix-continued-isolated-tests.log`). They do not
  establish audible playback or real account-switch behavior.
- Metrics, Progress calculation and leaderboard model tests passed 48/48,
  including study-day/week/month boundaries
  (`/home/safi/Documents/modulix-continued-progress-tests.log`). Remote rank
  refresh and actual day rollover on the phone remain separate checks.
- On the phone, selecting a temporary Rain on Window track registered one
  active track, requested audio focus and created an Android audio track. The
  media stream was muted, so audible playback was not established. The temporary
  track was removed. The debug session was reattached and hot restarted with
  the current source; device interaction paused while the phone was in use.
- A device debug log reported a 3.3-pixel leaderboard podium overflow during
  animation. CKPT-204 scales the contents to fit; a focused animation widget
  test and analysis pass. Device recheck remains pending after disconnection.

## November 30 resumed QA — CKPT-202

- Continued the pre-analytics feature audit. Fixed profile equal-timestamp echoes,
  unconditional aggregate writes, JSON-order daily-task echoes and provider-self
  reads in sync. A mocked authenticated provider-entry regression succeeds and
  verifies a clean second sync performs no HTTP writes while a changed study day
  still updates aggregates. Four payload and four edition tests, 15 security
  checks, 11 resilience checks and the provider-entry test passed. The final
  compaction/provider run passed both tests; compaction spans 1,001 duplicate
  rows and preserves distinct edits, owner/edition scopes, ordering, malformed
  entries, deletion, in-flight, retried and failed rows. Final analysis clean
  (50.8 seconds). The initial resilience-file compile failure was a dynamic-list
  type inference issue, fixed before the successful 11-test follow-up.
- Logs: `/home/safi/Documents/modulix-resumed-sync-tests.log`,
  `modulix-resumed-sync-followup.log`, `modulix-sync-entry-test.log`,
  `modulix-outbox-entry-tests.log` and `modulix-resumed-final-analysis.log`.
- A narrow on-device query exposed an old pending queue with over 66,000 profile
  and edition snapshots from before this session. Bounded exact-content
  compaction removed 66,115 identical untried pending snapshots; eight pending
  entries remained and normal sync drained the queue, including in-flight rows.
  A subsequent untouched 20-second sample measured zero sync attempts and zero
  task requests, status synced. This supersedes the earlier unresolved idle
  observation below; it is not a long battery/network benchmark.
- App-only connectivity simulation: created `qa_recovery_project_20261130` and
  `qa_recovery_task_20261130` offline, verified two local dirty rows and no hosted
  records; restored connectivity and verified hosted live records. Deleted the
  temporary project/task offline, verified the cloud was unchanged while offline,
  then restored connectivity and confirmed both empty-payload tombstones. Probe
  restored to null. No user's original project/task was deleted.
- SQLite v7 integrity_check returned ok, task dirty count zero and pending outbox
  zero after recovery. A fresh private app backup contains the original four
  projects, two tasks and two focus records. No private backup is in the repo.
  A broad host database-copy attempt was rejected by automatic review; no copy
  was made. Counts-only diagnostics on the phone supplied the required evidence.
- Library → Anatomy → Embryology: video completion changed 0/4 → 1/4 → 0/4;
  hosted `anatomy__v1` completion true then false; other edition remained
  unmarked. QBank changed 0/10 → 1/10 and was restored; Notes state changed
  0 → 1 and was restored. Final hosted video/QBank/Notes values confirm cleanup.
- Notification and exact-alarm permissions granted. A real native alarm scheduled
  15 seconds ahead delivered notification 2001 while Modulix was backgrounded.
  Returned to Modulix and invoked its existing cancellation methods; notification
  2001 was confirmed absent. This was not a locked-screen/Doze/process-kill test,
  and notification metadata does not prove audible playback.
- Legacy retries restored the old QA-inflated lifetime total after the prior QA
  cleanup. After the queue drained, confirmed both QA focus log and credit absent,
  real logs sum to 4,078 seconds and monthly total is 4,078. A guarded idempotent
  correction removed only the known 82-second excess from lifetime total.
- All CKPT-202 changes are source/live Dart updates, not included in the installed
  CKPT-200 APK. No new APK, account deletion or backend migration was performed.
- Final original-record comparison: five fingerprints unchanged; original project
  `proj_1795657584849255_7114` is now archived, with a hosted update at 08:04 IST,
  before this resumed QA flow. Preserve that intervening change; do not restore
  old backup visibility over it. No original task/project was deleted by QA.

## November 30 verification and review refinement

- CKPT-200 debug APK `1.39.0+144` was built November 29 and installed with
  `adb install -r` on the Oppo CPH2691 November 30, preserving application data.
  ZIP integrity, debuggable manifest and signing certificate were verified;
  runtime evaluation confirmed both Projects/Tasks cloud flags enabled. APK
  SHA256: `4e7d034fbbc6e479c4a23e10cebc976bb52bd67f9979fe40b46a7288519cb531`.
- Fresh five-file regression run passed 28/28 tests: automatic pause break,
  account data cleanup, storage save queue, edition sync comparison and tour.
  Log: `/home/safi/Documents/modulix-ckpt200-regressions-20261130.log`.
- Device automatic-break check: focus stayed at 21 seconds during pause; the
  automatic break advanced to 33 seconds; Resume returned to 24:39 remaining
  focus and retained the separate break total. Mini timer reflected break state.
  The temporary resumed timer was reset without saving another study session.
- CKPT-201 improves the Progress Projects card, Project review overview and
  per-project insights sheet using existing fonts, theme surfaces and subject
  artwork. The final combined run passed all 11 model/widget tests in 36 seconds, including 360px-wide
  layout at 2x text scale, next-task selection, study-day pacing and archive.
  Final analysis is clean (46.7 seconds). Logs are
  `/home/safi/Documents/modulix-project-review-analysis.log` and
  `/home/safi/Documents/modulix-project-review-final-tests.log`.
- Updated the running debug app with hot restart/reload; no additional APK build.
  A fresh attachment initially missed the new model getter during incremental
  reload; hot restart loaded the complete model and restored normal navigation.
  Visually inspected Progress, review overview, empty-project and completed-project
  insights, scrolling and the archive action. Archiving the temporary project
  removed it from active review while preserving its completion history.
- Removed the temporary project/task through the provider and confirmed hosted
  empty-payload deletion tombstones. Removed the exact temporary focus log from
  local and hosted stores and its 82-second idempotency credit; profile total
  returned to the original 4,078 seconds. A scoped, idempotent correction adjusted
  only that QA credit's matching study periods. All six original project/task
  cloud fingerprints still match their pretest values, with no original deletion.
- Normal authenticated sync succeeded. The initial diagnostic incorrectly used
  a provider's own Ref and caused a debug self-dependency assertion; switching the
  diagnostic to a mounted screen WidgetRef resolved it without app code changes.
  Idle counters still increased after successful sync, so the edition comparison
  fix alone is **not** verified to eliminate all sync echoes. Profile timestamp
  comparisons and legacy daily-task serialization remain investigation targets.
  Do not claim the entire optimization effort has no remaining integration gaps.

## November 29 baseline (historical pending notes)

- Installed baseline: CKPT-199, debug `1.39.0+144`, both project/task cloud flags
  enabled. A private pretest backup was exported through the running app's backup
  service: four projects, two tasks and two focus logs. Original cloud record
  fingerprints were captured for later comparison. Private contents stay outside
  this repository.
- Device: Oppo CPH2691. Home, Projects, custom project creation and subject search
  were inspected. The subject picker handled the open keyboard without the old
  render overflow in the observed layout. No temporary records had been saved
  when the phone locked and Flutter attachment disconnected.
- After unlocking, a temporary Pharmacology project and task were created through
  the UI. Task title edit and Tomorrow scheduling reached cloud records; completion
  and reopening changed project progress 0% → 100% → 0%. Project deadline editing
  saved 2026-12-07. A task-bound focus session survived a 32-second background
  interval, stayed at 82 focus seconds while paused, then saved exactly 82 seconds
  with the correct project_id in the hosted time_logs table. These observations
  precede the requested automatic-break behavior change. Temporary data cleanup
  and verification of the new timer behavior remain required.
- Local suite command: `flutter test --no-pub --concurrency=1 --reporter expanded`.
  Initial sandbox run of the new test was unable to bind a local socket; the full
  suite uses the normal escalated execution environment instead.
- Full-suite results, follow-up regressions, analysis and final debug-build
  identity will be recorded below once complete. A running suite is not a pass.

## Logic findings and changes

| Area | Evidence | Change / status |
| --- | --- | --- |
| Idle curriculum sync | Device counters rose from 171 to 176 sync attempts while idle; merge allocated EditionState objects then compared identity for upload dirtiness | Compare outgoing/server contents; regression covers clean adoption, same-size replacements/removals, history, plan and queue changes. Device idle confirmation pending unlock |
| Account cloud data cleanup | New `task_records` was absent from the cloud deletion sequence | Added owner-scoped task record cleanup; isolated HTTP/SQLite regression, never invoked on real user data |
| Legacy app-state cleanup | Removing modern key allowed `load()` to fall back to old `flowmd_flutter_app_state` | Clear both keys; regression checks legacy data cannot reappear |
| Portal data boundaries | Export/deletion omitted Projects/Tasks cloud records | Added task_records to both operations; portal lint/build required; not deployed by this audit |
| Tour test drift | Existing assertions expected `/module-tasks` and Automated Module Tracker | Align with existing `/projects` / Study projects flow; no product route changed |
| Pause behavior (new user request) | Pausing previously froze both focus and break counters | Added persisted automatic count-up break; Resume preserves focus remainder; fullscreen/mini/live notification reflect break. Five final focused tests pass including cleanup regression; device confirmation pending new build |

## Automated results so far

- Broad baseline: 530 passed, 3 failed in 23m46s. Two failures were obsolete tour
  route/copy assertions; the new legacy-clear regression exposed the pre-fix
  storage snapshot used by that run. Updated tour and storage tests passed in the
  subsequent focused run. Do not describe the baseline as an all-green full run.
- Ten-file follow-up: 70 passed, 4 failed. The new HTTP cleanup fixture needed its
  response request metadata; new timer tests exposed an uncancelled break ticker
  on resume. Both were corrected. A final two-file rerun passed all five tests
  (cleanup plus all auto-break scenarios) in 26 seconds.
- Portal: dependencies installed from lockfile; ESLint and TypeScript/Vite build
  passed. No portal deployment performed. Documentation relative links checked.
- Flutter analysis: no issues (44.1 seconds). Small copy adjustment afterward
  only distinguishes pausing a manual break from starting an automatic break.

## Coverage plan by feature

| Feature | Automated evidence source | Remaining device/integration check |
| --- | --- | --- |
| Startup/onboarding/Home | startup/lifecycle, Home, widget and quick-start tests | Cold launch/session persistence; onboarding on an isolated installation |
| Tasks and Projects | TasksHub, circadian, project workflow, picker, task cloud/dirty tests | Temporary CRUD/schedule/complete/archive/delete; inspect cloud recovery and cleanup |
| Library | curriculum integrity, edition hardening, chapter/bulk tests | Mark/unmark a known unit, edition isolation and cleanup |
| Focus/audio/alarms | timer rules/idempotency/deep-work, SQLite, audio/alarm tests | Actual pause/resume/background/finish and locked-screen alarm delivery |
| Daily desk tasks | task setup, daily state, integration tests | Recurring day rollover and actual focus linkage |
| Progress/streaks/leaderboard | project analytics, metrics, progress, leaderboard and chart tests | Before/after values from temporary focus/task records; actual remote rank refresh |
| Auth/sync | auth fallback, cloud resilience/security, task sync tests | Native Google certificate issue persists; browser fallback previously succeeded. Two-device takeover/convergence still needs two devices |
| Backup/privacy | backup, restore journal, storage queue, schema/security tests | Export observed. Destructive restore/account cleanup only on isolated fixtures; do not erase the connected account |
| Settings/notifications/themes | settings/theme/update/notification/tour tests | Light/dark/large-text sheets, permissions and OEM delivery |
| Web portal | lint and TypeScript/Vite build | Production export/delete behavior not exercised; source changes are not deployment |

## Known boundaries to revisit

- `purgeRemoteDataAndAccount` removes application rows/local state and signs out;
  it does not delete the Supabase Auth identity. The portal also uses client-side
  data deletion. Success copy and full identity-erasure contract need a deliberate
  server-side implementation and isolated account test before claiming erasure.
- Legacy daily desk tasks retain only 100 deletion IDs. Their deletion retention
  differs from task_records; do not promise indefinite stale-device protection.
- Review account-switch sequencing and all preference/provider caches with two
  isolated accounts: current asynchronous auth listener and preference-backed
  daily tasks need evidence beyond the SQLite purge fixture.
- Portal exports currently use normal table selects, so pagination/error handling
  needs explicit verification for accounts above the server row limit.
- A single connected phone cannot prove real two-device conflicts, long-running
  battery behavior, timezone travel or OEM process-kill recovery.

## CKPT-250 Focus target picker

Scoped analysis passed. The picker groups targets by project and distinguishes
standalone, project and module tasks; device review and selection tests remain
pending. Session review and automatic break/focus transitions remain unfinished.

## CKPT-251 Focus sessions — verification

The timer review, task selector and automatic transitions have focused tests for
both switch combinations, recovery and final breaks, review outcomes, failed
writes and retries, module/project attribution, duplicate prevention, large text,
and study-day segmentation. A 59-test focused run, a later 26-test timer/recovery/UI run, and a 13-test
New York timezone run passed; the review tests also cover saving in flight and
restoring dated segments. Flutter analysis passed. The full suite had 612 passing, 12 skipped and one background-picker test failure caused by scrolling its close button out of the lazy list. After correcting the test scroll, that test passed on rerun. The phone preview opened Focus setup after hot reload and both automatic-transition switches were toggled successfully. On the Oppo, two one-minute focus periods and a one-minute break transitioned automatically into the final long break. Review displayed two minutes of focus; the test session was discarded and no anchor remained. All 22 existing local focus logs matched server IDs, durations and timestamps, with no pending focus uploads. This comparison does not verify a newly saved offline upload or peer-device pull; those remain pending. No APK has been built.

The next native alarm is scheduled for the current timed phase. Later automatic
phases are reconciled from wall time when Dart runs again; subsequent alarms
are not scheduled while Dart is suspended or killed. Older anchors
without dated segments retain total focus but cannot reconstruct its past daily
allocation reliably.

### CKPT-254 — Study desk onboarding

- Fresh-install widget check passed: open atlas, select Marrow Edition 6.5,
  enter a name, continue, and finish into a focused task editor. The selected
  edition persisted and the draft cleared.
- On the Oppo in dark mode, opened replay with the existing completed profile.
  Verified the closed atlas and open picker on screen, tapped Edition 6.5,
  opened the activity choices, and used Android Back through both scenes.
  Left replay without finishing to preserve the device profile. The local
  capture shows the atlas opening. No release build or frame-rate benchmark.
