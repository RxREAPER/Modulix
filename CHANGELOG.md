# Changelog

All notable changes to the Modulix Flutter medical companion project are documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [1.41.0] - 2026-12-21

### Personalization, Study Style & Daily Study Goal (`CKPT-255`–`CKPT-261`, `CKPT-265`)
- **MBBS Academic Context:** Added 6 MBBS stages (`1st`–`Post-Intern`, no 3rd-year split), 4 target exams (`University Profs`, `NEET PG`, `INI-CET`, `FMGE` — no NExT), optional exam date, and `Self-Study` edition notice.
- **Daily Study Goal & Opaque Circular Dial:** Title-free recurring daily target backed by `personalizationProvider.dailyFocusTargetMins` counting all `time_logs` across the app, paired with an opaque `StudyGoalSheet` and full-circle draggable `GoalTargetDial`.
- **Adaptive Study Style Studio & SQLite v10:** Dynamic Home orientation showcase, `study_goals` and `personalization_state` tables, and Supabase cloud sync migrations (`time_logs.{task_id,goal_id}`).

### Living Design Language & Analytics Overhaul (`CKPT-262`–`CKPT-273`)
- **Theme-Harmonious Tinted Glass:** Unified `FilmicMetalMeshBackground`, living Home cards (`StudyDeskClock`, `HomeSyllabusPulseModule`, `HomeFocusStageModule`, `ProjectOverviewCard`), bouncy drafting-line `InlineTaskEntry`, and zero-nested-box `_LivingHubStage` Progress cards.
- **Distinct Animated Heroes & Pure Bars:** Added `PortfolioHorizonBar`, `TaskChecklistPulse`, and `ProjectProgressRibbon` (reserving `AnalyticsRadialRing` for Focus), removed top switchers and trend toggles (pure animated bars), stripped chronotype tags from `HourlyRhythmCurve`, streamlined `ProjectInsightsPage` and `FocusSessionHistoryPage`, and codified `docs/DESIGN_SYSTEM.md`.

### Finalized Focus Leaderboard (`CKPT-274`–`CKPT-275`)
- **Living Arena Podium & Cleanup:** Removed all level badge remnants (replaced with `YearTag`) and removed the `CommunityNamesStrip`; rebuilt the podium with three floor-grounded monolith bars (`2 | 1 | 3`), added live IST reset countdown, `_MyClimbStrip`, floating `PersonalStandingDock` with `gapToTop20Seconds`, and opaque Entry Inspector sheet.

### Release Infrastructure (`1.41.0+146`, `CKPT-276`)
- Updated `tool/release.sh` to enable `PROJECT_FOCUS_CLOUD_ENABLED=true` and `TASKS_CLOUD_SYNC_ENABLED=true` on signed releases; synced `AppMetadata`, `pubspec.yaml`, `README.md`, `modulix_landing_page`, GitHub Release `v1.41.0`, and Cloudflare Pages (`https://modulix.pages.dev`).

---

## [1.40.0] - 2026-12-13

### Progress Analytics & Interlinking (`CKPT-253`)
- **Calm Overview Previews:** Replaced number-heavy `Projects`, `Tasks`, and `Focus` Progress cards with actionable previews and a wrapping `_ProgressCardHeader` safe for `2×` text scaling on narrow viewports.
- **Dedicated Insight & Detail Screens:** Promoted `ProjectInsightsPage` (`/analytics/project/:projectId`) and added `TaskAnalyticsDetailPage` (`/analytics/task/:taskId`) and project/task-filtered `FocusSessionHistoryPage` (`/analytics/focus-history`), with unified single-count session attribution across UI analytics and SQLite aggregates.
- **SQLite v8 Task Attribution:** Added nullable `time_logs.task_id` with index and backup serialization while keeping historical logs unguessed.
- **Leaderboard Redesign:** Updated leaderboard cards and animated top-3 medal podium (`CKPT-234`–`CKPT-235`) with reduced-motion support.

### Home, Projects & Tasks Hub (`CKPT-233`–`CKPT-249`)
- **Study Desk Clock & Project Panels:** Added an analog/digital study desk clock and grouped Home project panels with inline task creation (`CKPT-233`, `CKPT-241`–`CKPT-246`).
- **Module Project Scheduling:** Added dedicated curriculum video rows, edition-aware duration/number resolution, study-day rollover scheduling, and failure feedback across Tasks Hub (`CKPT-247`–`CKPT-249`).

### Focus Timer Workflow (`CKPT-250`–`CKPT-252`)
- **Unified Target Selection & Session Review:** Streamlined unfinished target selection grouped by project/standalone work, added explicit post-session outcome review with automatic break/focus transitions, and added a local timer background gallery preview picker.

### Onboarding & Release Infrastructure (`1.40.0+145`)
- **Study Desk Onboarding (`CKPT-254`):** Replaced the 5-slide walkthrough with an opening `StudyAtlas` edition setup and direct launch paths into `/tasks/new`, `/timer?setup=true`, `/curriculum`, and Home.
- **Release Pipeline:** Published signed universal release `v1.40.0` (`modulix-v1.40.0.apk`), deployed Cloudflare Pages (`https://modulix.pages.dev`), and hardened `tool/release.sh` to preserve incremental build numbers.

---

## [1.39.0] - 2026-11-15

### ⚡ Performance, Animations & Battery Optimization
- **Snappy 180ms Page Transitions:** Replaced sluggish 360-380ms `OpenContainer` transforms in `CurriculumScreen`, `SubjectScreen`, and `AutomatedModuleTracker` with hardware-accelerated horizontal slide transitions (180ms forward, 150ms reverse) powered by `Curves.easeOutCubic` and isolated via `RepaintBoundary`. Delivers silky navigation on 60Hz and 120Hz displays.
- **Ultra-Low Power 1Hz Focus Timer:** Reduced periodic background timer ticker from 200ms (5 ticks/s) to 1.0s (1 tick/s) with immediate first-frame trigger. Slashed background CPU wakeups by over 80%, protecting student battery life during multi-hour continuous study sessions.
- **Navigation Dock Raster Isolation:** Wrapped the navigation bar hero halo pulsing ring in an isolated `RepaintBoundary` to prevent raster cascades and avoid repainting the dock during active timer sessions.
- **BackdropFilter Elimination:** Replaced expensive Gaussian blur passes (`sigmaX: 16, sigmaY: 16`) from daily task rows and analytics focus lists with lightweight opaque and translucent surface decorations.

### 🗄️ Database & Storage Compaction
- **SQLite Cache Slashing:** Reduced SQLite pre-allocated RAM cache from 64MB (`-64000 KiB`) down to 2MB (`-2000 KiB`), freeing 62MB of system RAM.
- **Automated WAL Compaction:** Configured `PRAGMA wal_autocheckpoint = 100` and `PRAGMA auto_vacuum = INCREMENTAL`.
- **Database Vacuum & Legacy Purge:** Added automated `PRAGMA wal_checkpoint(TRUNCATE)` and `VACUUM` on startup, shrinking database files to < 1MB and purging orphaned legacy migration files.

### 🛡️ Cold-Start Zero Data Enforcement
- **Purged Test & Mock Data:** Strictly eliminated synthetic 14-week test history, mock 12-day streaks, fake 83% velocity, and sample tasks across `AnalyticsScreen`, `StudyPlanAnalyticsPage`, and `LeaderboardScreen`.
- **Honest Onboarding States:** Fresh app installs now present clean, authentic zero states ready for true user input.

### 🐛 Bug Fixes & Navigation Hardening
- **Focus Timer Finish Button Reactivity:** Hardened finish button tap callback with active feedback, prevented 0-second empty sessions, and added toast notifications when no timer is active.
- **Root Route Decoupling:** Promoted `/plan` and `/module-tasks` to top-level root routes, eliminating GoRouter context deactivation freezes when opening study plans from bottom sheets or focus timer setup.
- **Universal Multi-ABI Release Binary:** Compiled and signed `modulix-v1.39.0.apk` supporting `arm64-v8a`, `armeabi-v7a`, and `x86_64` (API 24 to 36).

---

## [1.38.0] - 2026-11-14

### 🔄 Cloud Sync & Data Sovereignty Hardening
- **Single-Active-Device Sync Lock:** Implemented single-device lease enforcement on user profiles. Devices in standby pause cloud push to prevent concurrent multi-device race conditions and state corruption.
- **Durable Dirty Tracking & Dead Letter Queue:** Enqueued profile, task, and syllabus mutations in SQLite outbox; poisoned mutations transition to Dead Letter Queue (`failed`) after 5 retries.
- **Zero Resurrection Traps:** Persisted deletion tombstones and cleared timestamps to permanently prevent deleted tasks or time logs from resurrecting on sync pulls.
- **GDPR Two-Step Account Erasure:** Built complete account wipe and local SQLite reset (`resetAllDatabases()`) compliant with Play Store and App Store privacy standards.

### 🚀 In-App Version Engine & Distribution
- **Remote Version Discovery:** Engineered background version checking against the GitHub Releases API with 24-hour throttling and manual check in Settings -> About.
- **Strict Zero In-App Downloads Policy:** Directed all update prompts externally to the official Cloudflare web portal (`https://modulix.pages.dev`) in the system browser.
- **Unified Release Pipeline:** Built `./tool/release.sh` to orchestrate tests, version synchronization, production APK compilation, signing, GitHub publishing, and Cloudflare Pages deployment in one command.

---

## [1.36.0] - 2026-11-05

### 🔔 Notifications & Settings Sub-Pages
- **Notification System Overhaul:** Smart evening streak reminder suppression (suppressed if user already studied today), soft-ask permission flow, and dedicated Notifications sub-page.
- **Native Settings Sub-Pages:** Replaced modal sheets with clean native routes for Profile, Account, Data & Privacy, and About.

---

## [1.35.0] - 2026-10-28

### 🎨 Visual Theme Studio & Curriculum
- **Visual Theme Studio:** Modernized palette swatches and theme selection.
- **Curriculum Edition Separation:** Distinct isolation and switching between Edition 8 and Edition 6.5.
- **Leaderboard Identity:** Clean display names and career cohort rankings.

---

## [1.2.0] - 2026-10-17

### ⚡ Performance & Animation Optimizations
- **Module Timeline 120 FPS Virtualization:** Replaced `ClipRect(child: AnimatedSize(...))` layout measuring during scroll with steady-state `SizeTransition` powered by an isolated `AnimationController`.
- **GPU Raster Isolation:** Wrapped every timeline item row and custom connector line in an isolated `RepaintBoundary` to eliminate GPU repaint cascades during high-velocity scrolling.
- **Immediate Tactile Click Response:** Upgraded all timeline cards (`_TimelineCard`), number bubbles (`TimelineCheckBubble`), and modal index rows with `ApplePressable` physical scale compression and subtle opacity dimming on touch-down.
- **Sub-Page Unit Index Popup:** Precomputed unit counts in O(N) prior to rendering and replaced offscreen `ClipRRect(child: LinearProgressIndicator)` with lightweight canvas-decorated progress bars.
- **Scroll Physics & Sequence:** Replaced double-hop scrolling stutter with a single smooth `Curves.fastOutSlowIn` curve and sequenced popup dismissal cleanly before scrolling.
- **Route Navigation:** Replaced heavy `CupertinoPage` transitions with high-performance 240ms cubic slide-fade transitions across curriculum sub-routes.
- **Deferred I/O:** Deferred `recordVisit` Riverpod invalidation by 350ms so page entrance animations maintain a flawless 120 FPS.

### 🐛 Fixes & Refinements
- Expanded interactive hit target to the entire body of module timeline cards while preserving isolated Focus Timer buttons.
- Migrated native Android package identifier to `com.modulix.app`.
- Eliminated router refresh storms and root rebuild cascades.

---

## [1.1.0] - 2026-10-15

### 🚀 Features & Architecture
- **Interactive App Tour:** Added a zero-confetti, concise 4-step guided in-situ feature tour for new doctors (`TourSpotlightOverlay`).
- **Nori Companion State Machine:** Implemented the fluid organic blob companion (`NoriBlobPainter`) with emotion engine and physics idle wobbling.
- **Pomodoro & Focus Timer:** Integrated module-linked stopwatch and count-up timers with ambient background noise synthesis.
- **Cloud & Local Offline Sync:** Built Supabase offline-first sync engine with local JSON SQLite storage.

---

## [1.0.0] - 2026-10-01

### 🌟 Initial Release
- **Curriculum Tracker:** Full 19 MBBS subjects syllabus (Editions 6.5 and 8) with multi-modal categorization (Videos, Q-Bank, Notes).
- **Daily Desk:** 5:00 AM day-rollover task manager with "2 Stale + 2 Fresh" study plan quota algorithm.
- **Analytics Hub:** Study streak tracking, time distribution graphs, and subject mastery velocity analytics.
