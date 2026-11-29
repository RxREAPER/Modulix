# Settings, reminders, design and ecosystem

## App settings and design

`screens/settings/` owns profile/account, syllabus edition, appearance/theme studio,
preferences, notification preferences, diagnostics, guides, legal/about and data
privacy. Preferences/profile generally live in AppState through its notifier;
feature-local flags belong to their owning providers. Read existing setters
before adding new preference keys or direct writes.

Typography and colors belong to `theme/app_typography.dart`, `app_theme.dart`,
`modulix_theme.dart` and `tasks_theme.dart`. Reuse subject metadata/artwork and
existing icon assets. Verify light/dark, larger text, keyboard insets and compact
screens across sheets, not just the parent page. Guide/tour copy should remain
short and actionable, with no obscured highlight target.

## Notifications and native boundaries

`NotificationService` initializes single-flight, configures timezone/channels,
requests permissions and schedules study/streak/timer notifications. IDs and
payload routes are contracts with `app.dart`. `AlarmClockService` and Android
receiver code handle timer alarms separately. `BatteryOptimizationService`
surfaces OEM restrictions. Plugin mocks cannot establish actual delivery under
Doze, exact-alarm restrictions, denied permission or OEM process killing.

## Portal, updates and release

`modulix_landing_page/src/` is a separate React/Vite app: landing feature previews,
themes, changelog, legal content and account portal. Shared release constants are
in `src/lib/constants.ts`; its Supabase client is `src/lib/supabase.ts`. Mobile
and portal account deletion flows need separate review; do not infer parity.
The November 29 audit includes task_records in portal export and data deletion;
this source change is not a production deployment or a verified Auth-identity
deletion implementation.

`UpdateService` checks GitHub release metadata, compares versions and sends users
to `AppMetadata.websiteUrl` externally. No in-app APK download/install flow.
`tool/release.sh` owns actual publishing/version coordination. A local debug build
does not authorize publishing, release signing changes or production user actions.

Tests: settings/theme/notification/alarm/update tests, tour tests and portal build
checks when portal code changes. Keep small Dart fixes on hot reload. Use debug
APK builds for explicit requests or qualifying large changes; preserve active
sessions on the slow development PC. Check `../BUILD_CHECKPOINTS.md` to distinguish
source/hot-reloaded changes from code included in an installed APK.
