# Development & Testing Rules

## Cross-agent handoff
- Before work, read `docs/AGENT_HANDOFF.md` along with the working context and check `git status` and active worktrees.
- After each meaningful change or work session, update the handoff with the current task, changed files, verification, open issues, and safe next steps. Record uncertainty and active shared resources. Never overwrite another agent's changes or claim a check passed without evidence.
- For concurrent agents, use separate worktrees and coordinate ownership of files, the phone, debug sessions, and backend. A worktree starts from a commit and does not automatically include uncommitted work.

## 1. Vibe Coder Balanced Workflow (Scope-Based Testing & Verification)

Decide how much testing to do based on the size of the request:

### A. Small Tweaks (Colors, Text, Spacing, Simple UI/Logic Adjustments)
- Run `flutter analyze` and use hot reload (`r`) for device verification when a Flutter debug session is available. Keep that session open for follow-up tweaks.
- If there is no active session, try `flutter attach -d <device-id>` when the installed debug app is running. If attachment is unavailable, report that device verification is pending.
- Never trigger an APK build or reinstall for a small tweak unless the user explicitly requests a build. Keep the phone or emulator running. Capture screenshots only when requested.

### B. Big Changes (New Screens, New Features, New Libraries, or "Fix this crash")
- Run the test suite (`flutter test`) and static analysis (`flutter analyze`) first.
- Complete the full debug build (`flutter build apk --debug`), install on the device/emulator, and verify it works with a screenshot so the app remains reliable.

### C. Live Debug App Updates (Hot Reload / Hot Restart)
- Changes can be pushed live directly to a running debug session via Flutter hot reload (`r`) or hot restart (`R`) without rebuilding or reinstalling an APK.
- Use hot reload first. Use hot restart (`R`) when Dart startup code or in-memory state must be recreated. A hot restart restarts the Flutter app session on the same device.

### D. Manual Overrides
- If the user says **"test it"** or **"show me"**: Follow the scope-based rules above. For small changes, use the live debug session if available. An explicit APK build request authorizes a build.
- If the user says **"quick edit"**: Skip all terminal commands and just edit the code directly.

## 2. Interactive Feature Tour Requirements
- **Concise Explanations:** Keep dialogue box explanations strictly to 3 to 4 lines of text overall. Avoid multi-paragraph walls of text and bullet points.
- **Strict Non-Overlapping Rule:** The highlighted target feature/cutout must NEVER be covered or obscured by the tour explanation dialogue box. The card must be placed dynamically in viewport space that guarantees clear visibility of the target.
- **No Line Overlays:** Highlight outlines must hug widgets tightly (3.0px inflate padding) and must not bleed over or overlay adjacent interactive controls. Never highlight a nested child inside an already highlighted parent.
- **Aesthetics:** No emoji characters and no confetti animations.

## 3. Checkpoint Registration & Build Manifest System
- **Incremental Checkpoints:** For every change or feature (small tweaks or big changes), register an entry in `docs/BUILD_CHECKPOINTS.md` specifying ID, category, modified files, summary, and verification status (`flutter analyze` / hot reload / test).
- **Git Commit Checkpoint:** Create a matching git commit (`checkpoint(<category>): <summary>`) so no edits can be lost or hallucinated.
- **Derive Context on APK Build:** When the scope-based workflow or an explicit request calls for an APK build, collate all `Pending APK Build` checkpoints since the previous build into a structured **Build Manifest** (release notes), verify the build, and update the checkpoints to `✅ Included in Build`.

## 4. Flutter 3.41+ Modernization & Defensive Hardening Standards

### A. Scroll Cache Extent Migration
- Never pass a raw `double` to `scrollCacheExtent`.
- Always use `const ScrollCacheExtent.pixels(...)` or `ScrollCacheExtent.viewport(...)`.
- Always import `package:flutter/rendering.dart` when using `ScrollCacheExtent`.

### B. ReorderableListView Callback Migration
- When modernizing from `onReorder` to `onReorderItem`, **DO NOT** perform index adjustment (`if (newIndex > oldIndex) newIndex -= 1`).
- The framework's `onReorderItem` already adjusts `newIndex` after item removal at `oldIndex`.

### C. SizeTransition Alignment
- Replace deprecated `axisAlignment: -1.0` with `alignment: Alignment.topCenter` (or `Alignment.topLeft`).

### D. Defensive Model & State Deserialization
- Never perform unsafe casts like `json['field'] as int` or `json['field'] as String`.
## 5. Ecosystem & Lifecycle Invariants

### A. Master Reference
- Read `docs/ECOSYSTEM.md` whenever working across multi-repo, backend, sync, or release boundaries.
- Before feature work, read `docs/WORKING_CONTEXT.md`, `docs/features/README.md`, and the relevant feature reference linked there. Check `docs/FEATURE_VERIFICATION.md` for evidence and open checks; do not treat historical notes or a passing unit test as completed device verification. Update affected context and verification notes when behavior changes.

### B. Version Single Source of Truth
- Never hardcode version strings in UI widgets or screens. Always consume `AppMetadata` (`lib/config/app_metadata.dart`) or `constants.ts`.

### C. Strict No In-App Downloads Policy
- All app update notifications MUST redirect to `AppMetadata.websiteUrl` (`https://modulix.pages.dev`) via external browser launch.
- Never implement in-app APK downloads or internal package installers.

### D. Unified Release Tool
- Use `./tool/release.sh <version> "<summary>"` for compiling, signing, publishing GitHub releases, and deploying to Cloudflare Pages in one automated step.

### E. SQLite Database & Sync Integrity
- Never drop production SQLite columns or alter schema without an incremental version migration in `DatabaseService.dart`.
- Always preserve the single-active-device lock and outbox DLQ mechanisms in `SyncService.dart`.

## 6. Design Language & UI Standards
- **Master Reference:** Read `docs/DESIGN_SYSTEM.md` before creating or redesigning any screen, card, modal sheet, chart, or visual component.
- **Tinted Glass & Unified Atmosphere:** Use `FilmicMetalMeshBackground` (no `subtle: true` split on Home) and theme-harmonious `Color.lerp(AppTheme.cardBackground, accent, ...)` tinted-glass surfaces across all light & dark Theme Studio palettes — no hardcoded obsidian slabs or stark flat white boxes. Wrap gradient modal sheets in opaque `Material` bases.
- **Living Stage Cards & Zero Nested Boxes:** Match `HomeFocusStageModule` / `_LivingHubStage` (breathing nebula glows, flowing waves, rotating domain-specific kinetic core, circular arrow orb). Never stack tall bordered sub-cards inside animated wave cards.
- **Distinct Hero Metaphors & Pure Bars:** Reserve `AnalyticsRadialRing` for time/target dials only; use `PortfolioHorizonBar`, `TaskChecklistPulse`, and `ProjectProgressRibbon` for Projects, Tasks, and Project Insights. Use finite-animated pure bar charts (`KineticActivityChart`, zero `Bars | Trend` toggle) and tagless `HourlyRhythmCurve` (no `Early Bird` / `Daytime` / `Night Owl` pills).
- **Minimalism & Product Copy Invariants:** Zero activity-type microanalytics (`Video`/`QBank`/`Notes`/`Lecture` splits — track studying, sessions, tasks, and projects only). Zero top switcher bars on Progress sub-screens, minimal hyperlinks (whole cards tap through), zero `"solo study"` / `"Open"` / `"Peak"` copy on Focus cards, title-free persistent Daily Study Goal popup (`"Set in your daily study target!"`), strict MBBS-only profile options (no 3rd-year split, no NExT), and zero leaderboard level remnants (`YearTag` only, no filter chips).
- **Test-Safe Motion & `360px / 2×` Accessibility:** Guard continuous `.repeat()` controllers against headless `Test` bindings so `pumpAndSettle()` resolves; keep fade/opacity curves bounded `[0, 1]`; never key fast-scrubbable widgets inside `AnimatedSwitcher`; avoid `RollingDigitText` where digit finders match list cards; stack wide rows above `1.3–1.35×` text scale.

