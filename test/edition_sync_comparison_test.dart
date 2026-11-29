import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/services/edition_sync_comparison.dart';

void main() {
  Map<String, dynamic> remote(EditionState state) => {
        'completed_videos': state.completedVideos,
        'completed_qbanks': state.completedQBanks,
        'completed_notes': state.completedNotes,
        'daily_history': state.dailyHistory,
        'bulk_completed_chapters': state.bulkCompletedChapters,
        'queue_batch_video_ids': state.queueBatchVideoIds,
        'plan_json': state.plan.toJson(),
      };

  test('clean remote adoption does not echo a fresh edition back to server',
      () {
    const original = EditionState(completedVideos: {'v1': true});
    expect(editionNeedsUpload(original.copyWith(), remote(original)), isFalse);
    expect(editionNeedsUpload(const EditionState(), {}), isFalse);
    expect(
        editionNeedsUpload(const EditionState(), {'plan_json': {}}), isFalse);
  });

  test('same-sized changes and removals still upload', () {
    const original = EditionState(completedVideos: {'v1': true});
    expect(
        editionNeedsUpload(const EditionState(completedVideos: {'v2': true}),
            remote(original)),
        isTrue);
    expect(editionNeedsUpload(const EditionState(), remote(original)), isTrue);
  });

  test('history and configured plan edits are compared by content', () {
    const original = EditionState();
    expect(
        editionNeedsUpload(const EditionState(dailyHistory: {'2026-11-29': 1}),
            remote(original)),
        isTrue);
    final plan = StudyPlan.empty.copyWith(dailyHours: 2);
    expect(editionNeedsUpload(original.copyWith(plan: plan), remote(original)),
        isTrue);
  });

  test('bulk order is irrelevant while study queue order is retained', () {
    const original = EditionState(
        bulkCompletedChapters: ['a', 'b'], queueBatchVideoIds: ['v1', 'v2']);
    expect(
        editionNeedsUpload(original.copyWith(bulkCompletedChapters: ['b', 'a']),
            remote(original)),
        isFalse);
    expect(
        editionNeedsUpload(original.copyWith(queueBatchVideoIds: ['v2', 'v1']),
            remote(original)),
        isTrue);
  });
}
