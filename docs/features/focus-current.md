# Focus timer, audio and native alarms

## Ownership and flow

`focus_timer_provider.dart` owns mode, phase, elapsed focus/break seconds,
task binding, persisted session anchor and lifecycle reconciliation.
`screens/timer/` and `widgets/timer/` render it; `ambient_audio_service.dart`
owns audio. `alarm_clock_service.dart`, `notification_service.dart`,
`MainActivity.kt` and `TimerAlarmReceiver.kt` own platform scheduling/delivery.

Modes are Pomodoro, count-up and module-linked. Guard changes while running.
Backgrounding cancels the UI ticker; resume reconciles wall time and restarts
only as appropriate. Native alarms remain scheduled independently. A persisted
anchor supports process restart; do not replace elapsed-time truth with tick count.

Pausing focus now sets `isAutoBreak`: focus remains stopped (`isRunning=false`)
while break time counts up. The regular timer keeps its focus value in the center and shows break time in its subtitle; the fullscreen view, mini timer and live notification retain their existing break displays. Resume or End Break
reconciles the last break interval, cancels its ticker and resumes the preserved
focus countdown/count-up. The persisted anchor records the automatic-break flag
and wall-clock position; recovery credits downtime only to break time. Reset,
finish or starting a different task stops that automatic break. Repeated pauses
accumulate break time; task launch must not overwrite an active automatic break
without the normal switch-target confirmation.

Finishing writes a `TimeLog` through `timeLogsProvider` to SQLite before
publishing it. A bound SQLite task resolves its `projectId` at log creation.
Legacy/general logs stay unattributed. Linked completion and curriculum effects
follow the provider's finish path; preserve finish idempotency and exclude breaks
from study totals. Task estimated duration is never a substitute for logged time.

## Failure boundaries and checks

- Pause, break, reset, finish and automatic expiry must cancel/update the correct
  native alarm, live notification, audio and persisted anchor.
- Finishing an empty session must not create a zero-duration study record.
- Resume must not count paused time or double-count time already persisted.
- Time-log IDs and cloud RPC/outbox handling must prevent duplicate study credit.
- Wakelock is a user preference; background timer correctness cannot depend on it.

Tests: `focus_timer_*_test.dart`, `domain5_focus_timer_sqlite_test.dart`,
`interlinking_synapse_integration_test.dart`, `alarm_clock_service_test.dart`,
`ambient_audio_service_test.dart`, notification tests and device optimization tests.
`focus_timer_auto_break_test.dart` checks all three modes, background reconciliation,
repeated pause/resume, restart recovery and exclusion of break time from saved focus.
Device-only evidence is still required for locked-screen delivery, OEM battery
restrictions, process death and long-running drift; mocked platform tests do not
prove these. Run a short temporary session and remove its own records afterward.

## Ambient audio and timer presentation — CKPT-216

The ambient sheet groups sounds and provides quick mixes plus master and track
volumes. Loop assets are generated from the retained MP3s with trimmed ends and
a two-second crossfade (`tool/audio/prepare_ambient_loops.sh`); just_audio loops
the Vorbis assets. Playback continues into focus pauses and breaks. The Android
battery guidance is shown only while its exemption is disabled and is checked
again on resume. Studio Light is removed from the timer background catalog.
Audible seam quality, all device layouts and setting transitions await phone
verification.
