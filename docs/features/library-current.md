# Library and curriculum completion

## Ownership and data

Static edition content lives in `data/syllabus_*.dart`, models in
`models/syllabus.dart`, subject identity/artwork in `data/subjects_metadata.dart`.
`syllabus_provider.dart` selects the edition. `app_state_provider.dart` owns
completion maps partitioned by edition; `curriculum_sort_provider.dart` owns
ordering. Browsing UI is `screens/curriculum/`.

Video, QBank, notes and bulk chapter completion live in `EditionState`, persisted
by `StorageService`. Cloud changes use edition outbox mutations and
`study_editions`; IDs must remain stable across edition upgrades and unit links.
Projects are the current planning surface. `StudyPlan`, batch fields and old
module screen source remain for compatibility, not a second active plan feature.

## Rules and audit focus

- Never mix completion IDs across editions. Reset and bulk-mark operations must
  target the intended edition/content type and persist undo operations.
- Completion is distinct from focus time; opening a unit or timer does not imply
  a completed lecture.
- Validate raw syllabus structure and duplicates with curriculum integrity tests.
  Empty chapters and zero-duration units need safe UI/metrics behavior.
- Initial cloud hydration can union guest progress. Steady-state clean adoption
  uses remote truth so an unmark on another device is not resurrected.
- Sync dirtiness must compare outgoing content with remote content. EditionState
  has identity equality; constructing a merged object is not a reason to upload.
  `edition_sync_comparison.dart` prevents echo uploads while detecting same-sized
  replacements, removals, history, queue and plan changes.

## Verification anchors

`curriculum_integrity_test.dart`, `curriculum_edition_hardening_test.dart`,
`curriculum_sort_test.dart`, `chapter_screen_test.dart`,
`domain3_curriculum_virtualization_test.dart`, `edition_sync_comparison_test.dart`.
Device checks should mark/unmark a temporary known unit, switch editions and
confirm partitioning, then restore original values. Do not bulk-reset user data.
