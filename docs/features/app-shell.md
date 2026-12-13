# App shell, onboarding and Home

## Ownership and flow

`main.dart` initializes preferences and SQLite concurrently, recovers any restore
journal before exposing providers, then launches the app. Notifications, auth and
Firebase initialization run in the background. `app.dart` owns GoRouter,
notification navigation, lifecycle callbacks, main shell and persistent timer.

Shell branches are Home `/`, Library `/curriculum`, Progress `/analytics` and
Settings `/settings`. Onboarding uses `/onboarding`. Projects, Tasks, Planner,
daily tasks and timer are outside those branches. `/plan` and `/module-tasks`
redirect to `/projects`; do not restore those legacy entry points.

`screens/onboarding/` presents the study desk and hinged Medical Atlas. Edition choices
sit on the leaf underneath the cover. Opening the atlas works with reduced
motion and either app theme. First-run choices are drafted locally until the
profile is saved. Settings replay starts from the current profile and ignores
the draft. Finishing can open Curriculum, a task editor, Focus setup, or Home.
Notification permission is requested by the reminder settings flow.
`screens/home/home_screen.dart` composes clock, focus, task and project summaries.
`quick_start_provider.dart` keeps dismissal/collapse/visited flags in preferences
and derives task/focus achievements from the owning providers. Tour targets and
placement belong to `services/tour/` and `widgets/tour/`.

## Rules and logic checks

- Await critical local storage and recovery before provider reads. Keep network
  and Firebase failures from blocking local startup.
- Use `AppStateNotifier` for settings/profile mutations; its save queue and
  targeted cloud mutations avoid overlapping writes and redundant uploads.
- Home summaries must derive from TasksHubState, not maintain a second task list.
- The Home clock (`widgets/study_desk_clock.dart`) pauses offstage and in the
  background. On return it snaps to the current wall time. The marker animates
  one second at a time, including the minute boundary, and respects reduced
  motion and the device's 24-hour setting. Task rollover follows the configured
  study-day boundary.
- Router extras are contracts: timer binding must distinguish curriculum units,
  daily tasks and SQLite task IDs. Preserve unknown/deleted-project fallbacks.
- Preserve existing typography, subject sketches and theme tokens. Tour cards
  must not cover targets; no emoji/confetti.
- Home uses a softened, slower variant of the theme-reactive animated background;
  other screens retain the shared background's default intensity.

## Verification anchors

`domain1_startup_lifecycle_test.dart`, `domain2_home_tasks_test.dart`,
`home_study_desk_hardening_test.dart`, `quick_start_quests_test.dart`,
`app_tour_test.dart`, and navigation/widget tests. Device follow-up: cold start
with a persisted session, resume across a study-day boundary, notification tap
and onboarding on an isolated installation. Do not wipe the user's installation
to retest onboarding.
