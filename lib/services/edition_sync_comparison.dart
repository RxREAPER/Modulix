import 'package:collection/collection.dart';

import '../models/app_state.dart';

/// Compare the outgoing values with the server, rather than object identity.
/// A newly allocated merged edition is not itself a local mutation.
bool editionNeedsUpload(EditionState merged, Map<String, dynamic> remote) {
  const deep = DeepCollectionEquality();
  const unordered = DeepCollectionEquality.unordered();
  return !deep.equals(
          merged.completedVideos, remote['completed_videos'] ?? {}) ||
      !deep.equals(merged.completedQBanks, remote['completed_qbanks'] ?? {}) ||
      !deep.equals(merged.completedNotes, remote['completed_notes'] ?? {}) ||
      !deep.equals(merged.dailyHistory, remote['daily_history'] ?? {}) ||
      !unordered.equals(merged.bulkCompletedChapters,
          remote['bulk_completed_chapters'] ?? []) ||
      !deep.equals(
          merged.queueBatchVideoIds, remote['queue_batch_video_ids'] ?? []) ||
      !deep.equals(
          merged.plan.toJson(),
          remote['plan_json'] is Map
              ? StudyPlan.fromJson(
                      Map<String, dynamic>.from(remote['plan_json'] as Map))
                  .toJson()
              : StudyPlan.empty.toJson());
}
