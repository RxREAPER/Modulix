# Modulix Design System & Visual Language

Canonical reference for UI, motion, typography, data visualization, and product copy across the Flutter app (`CKPT-255`–`CKPT-272`). Every agent building or polishing a screen should follow this document alongside `AGENTS.md`.

---

## 1. Atmosphere, Surfaces & Theme Harmony

- **Unified Background Mesh:** Use `FilmicMetalMeshBackground` (`lib/widgets/animations/filmic_metal_mesh_background.dart`) directly on screens and via `AnalyticsScaffold`. Do **not** pass `subtle: true` on `HomeScreen` or reintroduce flat `TasksTheme.background` / `AppTheme.paperBackground` walls on revamped surfaces.
- **Theme-Harmonious Tinted Glass (No Harsh Slabs):** Never hardcode dark `#0F172A` / `#090D16` obsidian slabs or flat stark-white `#FFFFFF` boxes across themes. Derive surfaces from the active Theme Studio palette:
  - `top = Color.lerp(AppTheme.cardBackground, accent, isDark ? 0.22 : 0.10)!`
  - `bottom = isDark ? Color.lerp(base, Colors.black, 0.16..0.22)! : Color.lerp(base, secondaryOrAccent, 0.03..0.045)!`
  - Hairline border: `accent.withValues(alpha: isDark ? 0.28..0.30 : 0.18..0.22)` for featured cards, `AppTheme.inkForeground.withValues(alpha: isDark ? 0.10 : 0.07)` for standard surfaces.
- **Opaque Modal Sheets:** In `BoxDecoration`, `gradient:` overrides `color:`. Always wrap modal popups/sheets (e.g. `StudyGoalSheet`) in an opaque `Material` base and pre-blend washes with `Color.lerp(opaqueBase, accent, ...)` so nothing bleeds through transparently.
- **Tabular Numerals:** Apply `fontFeatures: const [FontFeature.tabularFigures()]` to durations, percentages, counts, clocks, and KPI readouts.

---

## 2. Living Stage Card System (Flagship Pattern)

Established by `HomeFocusStageModule`, `StudyDeskClock`, `HomeSyllabusPulseModule`, `ProjectOverviewCard`, and `_LivingHubStage` on `AnalyticsScreen`:

- **Atmospheric layers:** Breathing dual radial nebula glows, dual flowing harmonic waves along the bottom edge, subtle floating ambient motes, and an optional moving diagonal glass sheen.
- **Signature left kinetic core (`58×58`):** Each domain owns its own rotating core geometry (never reuse the exact same icon circle everywhere):
  - **Focus:** `SweepGradient` radar sweep + counter-rotating inner arc (`#F97316 → #F43F5E`).
  - **Projects:** Counter-rotating dual arcs + orbiting project jewel beads (`leadProjectAccent → indigo/violet`).
  - **Tasks:** 8-notch pulsing rhythm ring + sweeping check radar (`#0D9488 → #06B6D4`).
- **Editorial hierarchy:** Glowing status-dot eyebrow → bold `30px` tabular primary readout → single crisp context line → sleek right-side circular arrow orb (replace wordy `'View ...'` text links).
- **Zero nested box-in-box clutter:** Never stack tall bordered sub-cards inside an animated wave card. On hub cards, use compact strips and bare tappable chips/hairline links:
  - **Projects hub card:** `done/total` + urgent project eyebrow + single proportional segmented completion ribbon + bare color-dot chips.
  - **Tasks hub card:** `scheduledDone/scheduledTotal` + 7d delta / 30d on-time % + 7-day completion bar strip + bare hairline whisper links (`Finished:` / `Up next:`).
  - **Focus hub card:** `today` duration (or `7d total` when `0m`) + `dailyFocusTargetMins` line + `TARGET HIT` / `ACTIVE` status + 7-day equalizer bars with dashed daily-target line.

---

## 3. Distinct Hero Centerpieces (No Repeated Circles)

Every analytics screen opens with a **purpose-built metaphor** matching its data:

| Screen | Hero Centerpiece | Rule |
| --- | --- | --- |
| Focus (`FocusTimerAnalyticsPage`) | `AnalyticsRadialRing` | Reserved exclusively for time/daily target dials (taps into circular `GoalTargetDial`). |
| Projects (`ProjectsAnalyticsPage`) | `PortfolioHorizonBar` | Left-to-right animated segmented multi-project track; no circle. |
| Tasks (`DailyTasksAnalyticsPage`) | `TaskChecklistPulse` | Staggered spring-pop capsules per scheduled task (+ emerald bonus capsules; compacts to a meter above `14` tasks); no circle. |
| Project insights (`ProjectInsightsPage`) | `ProjectProgressRibbon` | Full-width liquid gradient ribbon with `25%/50%/75%` ticks and glowing leading beacon; no circle. |

---

## 4. Charts, Graphs & Heatmaps

- **Pure Bars Only (No Trend Toggle):** `KineticActivityChart` renders interactive bars only — do **not** add `Bars | Trend` cumulative toggles on Focus, Projects, or Tasks.
- **High-Craft Smooth Motion:** Charts use finite entrance animations (`820ms` staggered `Curves.easeOutBack` rise clamped safely for layout, grid rails, vertical spotlight beam, specular top caps, ambient floor bloom, left-to-right animated dashed goal/average threshold line, and `HapticFeedback.selectionClick()` drag-scrubbing). Re-trigger cleanly via `animationSeed` on range (`7D | 14D | 30D`) or metric (`Tasks | Focus`) switches.
- **Study Rhythm (`HourlyRhythmCurve`):** Cubic-bezier ambient area-wave backdrop layered behind 24 sculpted gradient bars anchored to `dayStartHour`, with glowing vertical beam, jewel tip bead, and drag-scrubbing. **Zero chronotype persona tags** (`Early Bird` / `Daytime` / `Night Owl`).
- **Consistency Heatmap (`NeetConsistencyMatrix`):** Always pass `preferredStudyDays` (rest days render as muted grace outlines and never break streaks), `dailyTargetMins` (`Target met` badge), and `isSelfStudyEdition` (hides Marrow-specific `Videos` / `Q-Banks` / `Notes` chips when `true`).
- **Mini Supporting Visuals:** `MiniSparkline` (`680ms` `PathMetrics` reveal with area fill & glowing tip) and `FocusSplitBar` (`700ms` animated horizontal stacked fill).

---

## 5. Minimalism, Navigation & Product Copy Rules

- **No redundant top switchers:** Do **not** add a `Focus | Projects | Tasks` top segmented switcher bar inside the Progress sub-screens.
- **Fewer hyperlinks & prose:** Keep screens uncluttered — eliminate duplicate `Open project` / `Focus history` / `Task details` / `Project insights` button rows on list cards (make cards tappable directly). Replace verbose disclaimers with compact icons/tooltips or omit them when self-evident.
- **Zero activity-type microanalytics:** Do **not** surface `Video` / `QBank` / `Notes` / `Lecture` / `Reading` activity breakdowns in Focus analytics or `FocusSessionHistoryPage` — track studying time, sessions, projects, and tasks only.
- **Focus card copy:** Zero `"solo study"`, zero `"Open"` button, and zero `"Peak"` mentions.
- **Daily Study Goal invariant:** Title-free recurring daily study target (`personalizationProvider.dailyFocusTargetMins`) counting **all** recorded `time_logs` across the app. Popup (`StudyGoalSheet` + `GoalTargetDial`) stays pure, tagless, and opaque with only `"Set in your daily study target!"`, integrated draggable full-circle dial, and one `Save` button.
- **Inline task entry (`InlineTaskEntry`):** Bouncy spring pill trigger morphing into a minimal borderless drafting-line composer (open task-ring anchor, transparent `TextField`, center-out hairline laser underline, constant-hitbox spring send `IconButton`).
- **MBBS Academic Context & Leaderboard:** Strict MBBS-only (`1st`, `2nd`, `3rd` — no Pt 1/2 split, `Final`, `Intern`, `Post-Intern`; exams: `University Profs`, `NEET PG`, `INI-CET`, `FMGE` — no NExT). Leaderboard renders `YearTag` beside users when set, **zero** level/rank badge remnants, and **no** filter chips. Preserve the exact `Self-Study` edition tracking notice.

---

## 6. Motion, Accessibility & Test-Safety Invariants

- **Test-safe living animations:** Continuous `AnimationController.repeat()` widgets must guard with `WidgetsBinding.instance.runtimeType.toString().contains('Test')` and freeze on a static frame in headless tests so `pumpAndSettle()` resolves cleanly (mirror `FilmicMetalMeshBackground` and `_LivingHubStage`). Prefer finite animations (`TweenAnimationBuilder`, one-shot `.forward()`) for charts, rings, ribbons, and sparklines.
- **Curve & key safety:**
  - Never pass an overshoot `Cubic` directly as `AnimatedSwitcher.switchInCurve` wrapping a `FadeTransition` (`t > 1.0` assertion). Keep opacity curves strictly in `[0, 1]` and isolate overshoot to `ScaleTransition` / `SlideTransition`.
  - Never put `AnimatedSwitcher` with repeating `ValueKey`s on fast-scrubbable controls (causes `Duplicate keys found`). Use `AnimatedContainer`, `AnimatedCrossFade`, or direct `Text`.
  - Avoid `RollingDigitText` where plain `%` strings sit in list cards queried by digit in widget tests (hidden drum digits collide with `find.text(...)`).
- **Narrow screen & `2×` text scale (`360px`):** Every card header, badge group, KPI grid, and session/task row must use `Expanded`, `Flexible`, `Wrap`, or `FittedBox`, stacking side-by-side rows vertically above `1.3–1.35×` text scale. Always avoid wrapping a `Row(children: [Flexible(...)])` inside an unbounded `Wrap` slot.

---

## 7. Canonical Components Map

| Component | File | Purpose |
| --- | --- | --- |
| `FilmicMetalMeshBackground` | `lib/widgets/animations/filmic_metal_mesh_background.dart` | Unified animated shader/grain background |
| `AnalyticsScaffold`, `AnalyticsSurface`, `AnalyticsRangeRail`, `AnalyticsKpiTile`, `AnalyticsRadialRing`, `KineticActivityChart`, `HourlyRhythmCurve`, `PortfolioHorizonBar`, `TaskChecklistPulse`, `ProjectProgressRibbon`, `FocusSplitBar`, `MiniSparkline` | `lib/widgets/analytics/analytics_kit.dart` | Shared analytics shell, tinted-glass surface, distinct heroes, and max-animated pure bar charts |
| `NeetConsistencyMatrix` | `lib/widgets/analytics/neet_consistency_matrix.dart` | Study consistency heatmap with rest-day grace states, target-met badge, and `Self-Study` filter |
| `HomeFocusStageModule` | `lib/widgets/home/home_focus_stage_module.dart` | Reactive living Focus card reference |
| `StudyDeskClock` | `lib/widgets/study_desk_clock.dart` | Chronograph Home clock |
| `HomeSyllabusPulseModule` | `lib/widgets/home/home_syllabus_pulse_module.dart` | Subjects Atlas link card |
| `HomeStudyGoalModule`, `StudyGoalSheet`, `GoalTargetDial` | `lib/widgets/home/home_study_goal_module.dart`, `lib/widgets/timer/study_goal_sheet.dart`, `lib/widgets/timer/goal_target_dial.dart` | Persistent daily study goal ring & pure opaque radial dial popup |
| `ProjectOverviewCard` | `lib/widgets/tasks/project_overview_card.dart` | Shared tinted-glass animated project card + `accentsFor()` palette |
| `InlineTaskEntry` | `lib/widgets/tasks/inline_task_entry.dart` | Bouncy pill-to-drafting-line task composer |
| `_LivingHubStage` | `lib/screens/analytics/analytics_screen.dart` | Living zero-nested-box Progress hub cards |
