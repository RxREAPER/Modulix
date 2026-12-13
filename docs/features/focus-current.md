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

Pausing focus sets `isAutoBreak`: focus stops while a manual break counts up.
Pomodoro setup also has session-scoped Auto break and Auto focus switches. Timed
breaks count down; with a switch off the next phase waits for the user. The last
focus period leads to a final break and then review, rather than starting another
set indefinitely. The regular timer keeps focus in its center and shows timed
breaks in the subtitle; fullscreen and the mini timer show the break countdown.
The anchor persists both switches, phase, durations and wall-clock position.
Resume and process restoration reconcile the same state machine, excluding
breaks and waiting time from focus. An active or waiting session cannot be
replaced by a different task before it has been reviewed.

Review freezes the timer and asks whether the selected work is still in progress,
finished, or was different work. Only an explicit finished choice completes the
linked task or curriculum item; different work is recorded as general focus.
A confirmed discard clears the active anchor without writing a focus log. Saving
writes focus segments through `timeLogsProvider` to SQLite, splitting at
the configured study-day boundary. Stable IDs and the persisted anchor make a
retry safe if a log succeeds but a task or curriculum update fails. Once saving
starts, the chosen outcome is retained for retry and discard is unavailable until
the save completes, preventing partial writes from being mistaken for a discard.
If the selected task has since been deleted, the time is saved and the user is
informed that the task could not be completed. Focus remains in the active anchor until review is saved; it is not yet in analytics. Legacy
anchors without dated segments retain their saved duration, but cannot reliably
reconstruct how it was distributed across previous study days. A bound SQLite
task resolves its `projectId` at log creation. Task estimates never substitute for
recorded time.

The selector groups all unfinished standalone work and project tasks without
search or date filters, and uses edition-specific module number/duration metadata when
available. A module selection retains both its task ID and video ID. Direct
launches also carry the loaded project's subject and unit into the focus log.
Linked completion retries curriculum propagation even when the task was already marked
complete; legacy desk completion is only updated for an existing matching task.
Native notifications are scheduled for the current timed phase. If the OS
suspends or kills the process, later transitions are reconciled from wall time
when Dart runs again. Until then, subsequent phase alarms are not scheduled; a
physical-device check of long background or process-death behavior is pending.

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

## Live backgrounds

The Focus Timer gallery opens on the active scene. Selecting a thumbnail previews
its bundled muted video and palette. Apply background saves the selection through
the existing timer callback. Dismissing the gallery discards the preview. Reduced
motion and unavailable video playback use the scene's still image.
