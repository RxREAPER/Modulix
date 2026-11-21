# Feature Run 3 — Daily Tasks & Projects Hub Audit & Forensic Hardening

## Overview & Execution Context
- **Run ID:** `RUN-03-TASKS-HUB`
- **Associated Checkpoint:** `[CKPT-152]`
- **Scope:** Complete forensic audit and hardening of the Daily Tasks & Projects Hub, addressing nocturnal study hour task retention, circadian boundaries, gesture interactions, defensive title length constraints, and undo restoration.
- **Verification Environment:** Linux / Flutter 3.41+ / Physical OnePlus CPH2691 (`ba009d81`, Android 16 / API 36, 1264x2780 @ 560dpi).

---

## Forensic Audit Ledger: Daily Tasks & Projects Hub

| Screen / Feature | Component / File | Holy Grail Standard | Previous Status | Hardened Implementation | Verification Status |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **Circadian Cutoff Boundary** | `lib/models/task_item.dart`<br>`lib/services/metrics_service.dart` | Midnight study must NOT hide or lose current-day tasks. If student studies at 2:00 AM on Nov 21, active study day is Nov 20 until `dayStartHour` (5:00 AM). | ❌ Failed. Raw calendar comparison `dueDate.day == now.day` caused tasks to vanish into overdue at 00:00. | ✅ Hardened. `MetricsService.studyDayDate(dayStartHour)` and `TaskItem.isDueToday/Tomorrow/Week` evaluate against student's circadian day start hour. | Verified (`tasks_hub_circadian_hardening_test.dart`) |
| **Tasks Hub State Reactive Bucketing** | `lib/providers/tasks_hub_provider.dart` | `todayTasks`, `tomorrowTasks`, `thisWeekTasks`, and `overdueTasks` must be synchronously synchronized with user's configured `dayStartHour`. | ⚠️ Partial. Hardcoded fallback without reading `appStateProvider.dayStartHour`. | ✅ Hardened. Injected `dayStartHour` into `TasksHubState`, wired reactive watch on `appStateProvider.dayStartHour`, and added `overdueTasks` getter. | Verified (`dart analyze lib/`, 17 tests green) |
| **Gesture Swipe-to-Delete** | `lib/screens/tasks/today_page.dart`<br>`tomorrow_page.dart`<br>`this_week_page.dart`<br>`project_page.dart` | Tasks should support intuitive swipe-to-delete with red trash indicator, haptic confirmation, and 1-tap Undo restoration. | ❌ Missing. Only checkbox completion was available on task cards. | ✅ Added responsive `Dismissible` with red background, trash icon, light haptic feedback, and `ModulixToast.showUndo` for immediate zero-risk rollback. | Verified (`dart analyze lib/`) |
| **Task Title Clamping** | `lib/providers/tasks_hub_provider.dart`<br>`lib/widgets/tasks/tasks_quick_add_sheet.dart` | Title must be clamped to prevent UI overflow or SQLite bloat from pasted walls of text. | ⚠️ Unclamped. No character limits on task input. | ✅ Added `maxLength: 120` to TextField with subtle indicator, and clamped `cleanTitle.substring(0, 120)` in `TasksHubNotifier.buildNewTask`. | Verified (unit tests + analyzer) |
| **Project Setup Schedule Pacing** | `lib/widgets/tasks/project_setup_catalogue_sheet.dart` | Module curriculum distribution must use circadian study day rather than calendar midnight. | ⚠️ Unsynchronized. Used raw `DateTime.now()`. | ✅ Hardened. Uses `MetricsService.studyDayDate(dayStartHour)` for base date, deadline calculations, and daily module pacing estimates. | Verified (`dart analyze lib/`) |
| **Project Cascade Deletion Integrity** | `lib/screens/tasks/project_page.dart`<br>`lib/providers/tasks_hub_provider.dart` | Deleting a project must delete all child tasks to prevent orphaned rows in SQLite. | ✅ Compliant. Verified cascade deletion logic in test suite. | ✅ Maintained & verified. | Verified (`tasks_hub_circadian_hardening_test.dart`) |

---

## Test Verification Summary
- **Static Analysis:** `dart analyze lib/` -> 0 errors, 0 warnings.
- **Unit & Logic Tests:** `flutter test test/tasks_hub_test.dart test/tasks_hub_circadian_hardening_test.dart` -> **17/17 passed (100% green)**.
- **Included Checkpoint:** `[CKPT-152]` registered in `lib/config/app_metadata.dart` and `docs/BUILD_CHECKPOINTS.md`.
