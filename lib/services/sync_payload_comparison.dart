import 'package:collection/collection.dart';

import '../models/app_state.dart';
import '../models/daily_desk_task.dart';

/// Compare only fields owned by this write, excluding server timestamps and
/// unrelated account/lease fields. Map key order is not a mutation.
bool syncFieldsDiffer(
    Map<String, dynamic> outgoing, Map<String, dynamic> remote,
    {Set<String> unorderedFields = const {}}) {
  const deep = DeepCollectionEquality();
  const unordered = DeepCollectionEquality.unordered();
  return outgoing.keys.any((key) => !(unorderedFields.contains(key)
      ? unordered.equals(outgoing[key], remote[key])
      : deep.equals(outgoing[key], remote[key])));
}

Map<String, dynamic> profileSyncFields(AppState state) => {
      'doctor_name': state.doctorName,
      'display_name': state.publicDisplayName,
      'leaderboard_visible': state.leaderboardVisible,
      'avatar_icon_id': state.avatarIconId,
      'avatar_color_id': state.avatarColorId,
      'palette_preset_id': state.palettePresetId,
      'accent_color_id': state.accentColorId,
      'theme_pref': state.themePref.name,
      'active_edition': state.activeEdition,
      'day_start_hour': state.dayStartHour,
      'mbbs_year': state.mbbsYear?.id,
      'target_exam': state.targetExam?.id,
      'target_exam_date': state.targetExamDate,
    };

bool dailyTasksNeedUpload({
  required List<DailyDeskTask> tasks,
  required Set<String> completedIds,
  required Set<String> deletedIds,
  required Map<String, int> history,
  required Map<String, dynamic> remote,
}) {
  // Normalize legacy omitted defaults as the client does when loading them.
  final rawTasks = remote['tasks_json'];
  final normalizedTasks = rawTasks is List
      ? [
          for (final raw in rawTasks)
            if (raw is Map)
              DailyDeskTask.fromMap(Map<String, dynamic>.from(raw)).toMap()
        ]
      : const [];
  return syncFieldsDiffer({
    'tasks_json': tasks.map((task) => task.toMap()).toList(),
    'completed_ids': completedIds.toList(),
    'deleted_ids': deletedIds.toList(),
    'date_history': history,
  }, {
    'tasks_json': normalizedTasks,
    'completed_ids': remote['completed_ids'] ?? const [],
    'deleted_ids': remote['deleted_ids'] ?? const [],
    'date_history': remote['date_history'] ?? const {},
  }, unorderedFields: const {
    'completed_ids',
    'deleted_ids'
  });
}
