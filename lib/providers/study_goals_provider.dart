import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/study_goal.dart';
import '../services/database_service.dart';
import 'time_log_provider.dart';

/// Lightweight recent solo study preset (no activity-type breakdowns).
@immutable
class RecentSoloPreset {
  final String? subjectId;
  final String? subjectName;
  final String mode; // 'countUp' | 'pomodoro'
  final int presetMins;

  const RecentSoloPreset({
    this.subjectId,
    this.subjectName,
    this.mode = 'countUp',
    this.presetMins = 25,
  });

  String get displayLabel {
    final subj = (subjectName != null && subjectName!.trim().isNotEmpty)
        ? subjectName!.trim()
        : 'Solo study';
    final timing = mode == 'countUp' ? 'Open' : '${presetMins}m';
    return '$subj · $timing';
  }

  Map<String, dynamic> toJson() => {
        if (subjectId != null && subjectId!.isNotEmpty) 'subjectId': subjectId,
        if (subjectName != null && subjectName!.isNotEmpty)
          'subjectName': subjectName,
        'mode': mode,
        'presetMins': presetMins,
      };

  factory RecentSoloPreset.fromJson(Map<String, dynamic> json) {
    final rawMode = json['mode']?.toString() ?? 'countUp';
    final mode = rawMode == 'pomodoro' ? 'pomodoro' : 'countUp';
    final rawMins = json['presetMins'];
    final mins = rawMins is num
        ? rawMins.toInt()
        : (int.tryParse(rawMins?.toString() ?? '') ?? 25);
    return RecentSoloPreset(
      subjectId: json['subjectId']?.toString(),
      subjectName: json['subjectName']?.toString(),
      mode: mode,
      presetMins: mins.clamp(5, 180),
    );
  }
}

class StudyGoalsNotifier extends AsyncNotifier<List<StudyGoal>> {
  @override
  Future<List<StudyGoal>> build() => DatabaseService.instance.getStudyGoals();

  Future<void> reload() async {
    state = AsyncData(await DatabaseService.instance.getStudyGoals());
  }

  Future<StudyGoal> createGoal({
    required String title,
    String? subjectId,
    int? targetMinutes,
  }) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) {
      throw ArgumentError('Goal title cannot be empty');
    }
    final now = DateTime.now().toUtc();
    final goal = StudyGoal(
      id: 'goal_${now.microsecondsSinceEpoch}',
      title: cleanTitle,
      subjectId: (subjectId != null && subjectId.trim().isNotEmpty)
          ? subjectId.trim()
          : null,
      targetMinutes:
          (targetMinutes != null && targetMinutes > 0) ? targetMinutes : null,
      isActive: true,
      createdAt: now,
      updatedAt: now,
    );
    await DatabaseService.instance.upsertStudyGoal(goal);
    await reload();
    return goal;
  }

  Future<void> updateGoal(StudyGoal goal) async {
    final updated = goal.copyWith(updatedAt: DateTime.now().toUtc());
    await DatabaseService.instance.upsertStudyGoal(updated);
    await reload();
  }

  Future<void> clearGoal(String goalId) async {
    final list = state.valueOrNull ?? await DatabaseService.instance.getStudyGoals();
    final match = list.where((g) => g.id == goalId).firstOrNull;
    if (match == null) return;
    await DatabaseService.instance.upsertStudyGoal(
      match.copyWith(isActive: false, updatedAt: DateTime.now().toUtc()),
    );
    await reload();
  }

  Future<void> reactivateGoal(String goalId) async {
    final list = state.valueOrNull ?? await DatabaseService.instance.getStudyGoals();
    final match = list.where((g) => g.id == goalId).firstOrNull;
    if (match == null) return;
    await DatabaseService.instance.upsertStudyGoal(
      match.copyWith(isActive: true, updatedAt: DateTime.now().toUtc()),
    );
    await reload();
  }

  Future<void> deleteGoal(String goalId) async {
    await DatabaseService.instance.deleteStudyGoal(goalId);
    await reload();
  }
}

final studyGoalsProvider =
    AsyncNotifierProvider<StudyGoalsNotifier, List<StudyGoal>>(
  StudyGoalsNotifier.new,
);

/// Active temporary study goals ordered by most recently updated.
final activeStudyGoalsProvider = Provider<List<StudyGoal>>((ref) {
  final list = ref.watch(studyGoalsProvider).valueOrNull ?? const [];
  return list.where((g) => g.isActive).toList();
});

/// Primary active temporary study goal (first active goal if any).
final primaryStudyGoalProvider = Provider<StudyGoal?>((ref) {
  final active = ref.watch(activeStudyGoalsProvider);
  return active.isEmpty ? null : active.first;
});

/// Real recorded focus seconds per goal, derived strictly from saved TimeLogs.
final goalFocusSecondsProvider = Provider<Map<String, int>>((ref) {
  final logs = ref.watch(timeLogsProvider);
  final map = <String, int>{};
  for (final log in logs) {
    final gid = log.goalId;
    if (gid == null || gid.isEmpty || log.durationSecs <= 0) continue;
    map[gid] = (map[gid] ?? 0) + log.durationSecs;
  }
  return map;
});

class RecentSoloPresetsNotifier extends StateNotifier<List<RecentSoloPreset>> {
  static const _prefKey = 'modulix_recent_solo_presets_v1';
  static const _maxPresets = 3;

  RecentSoloPresetsNotifier() : super(const []) {
    _load();
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! List) return;
      state = decoded
          .whereType<Map>()
          .map((m) => RecentSoloPreset.fromJson(Map<String, dynamic>.from(m)))
          .take(_maxPresets)
          .toList();
    } catch (_) {}
  }

  Future<void> record(RecentSoloPreset preset) async {
    final filtered = state.where((p) =>
        !(p.subjectId == preset.subjectId &&
            p.mode == preset.mode &&
            p.presetMins == preset.presetMins));
    final next = [preset, ...filtered].take(_maxPresets).toList();
    state = next;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefKey,
        jsonEncode(next.map((p) => p.toJson()).toList()),
      );
    } catch (_) {}
  }
}

final recentSoloPresetsProvider =
    StateNotifierProvider<RecentSoloPresetsNotifier, List<RecentSoloPreset>>(
  (ref) => RecentSoloPresetsNotifier(),
);
