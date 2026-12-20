import 'package:flutter/foundation.dart';

/// Lightweight temporary study goal with no end date and no activity breakdown.
/// Users can edit, focus on, or clear a goal whenever their priority shifts.
@immutable
class StudyGoal {
  final String id;
  final String title;
  final String? subjectId;
  final int? targetMinutes;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  const StudyGoal({
    required this.id,
    required this.title,
    this.subjectId,
    this.targetMinutes,
    this.isActive = true,
    required this.createdAt,
    required this.updatedAt,
  });

  StudyGoal copyWith({
    String? id,
    String? title,
    Object? subjectId = _goalUnset,
    Object? targetMinutes = _goalUnset,
    bool? isActive,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return StudyGoal(
      id: id ?? this.id,
      title: title ?? this.title,
      subjectId: identical(subjectId, _goalUnset)
          ? this.subjectId
          : subjectId as String?,
      targetMinutes: identical(targetMinutes, _goalUnset)
          ? this.targetMinutes
          : targetMinutes as int?,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toDbMap() => {
        'id': id,
        'title': title.trim(),
        'subject_id': _cleanNullable(subjectId),
        'target_minutes':
            (targetMinutes != null && targetMinutes! > 0) ? targetMinutes : null,
        'is_active': isActive ? 1 : 0,
        'created_at': createdAt.toUtc().toIso8601String(),
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory StudyGoal.fromDbMap(Map<String, dynamic> map) {
    final now = DateTime.now().toUtc();
    final created = DateTime.tryParse(map['created_at']?.toString() ?? '') ?? now;
    final updated =
        DateTime.tryParse(map['updated_at']?.toString() ?? '') ?? created;
    final rawTarget = map['target_minutes'];
    final parsedTarget = _parseIntOrNull(rawTarget);
    final rawActive = map['is_active'];
    final active = rawActive == null
        ? true
        : (rawActive == true || rawActive == 1 || rawActive == '1' || rawActive == 'true');

    return StudyGoal(
      id: map['id']?.toString() ?? '',
      title: (map['title']?.toString() ?? '').trim(),
      subjectId: _cleanNullable(map['subject_id']),
      targetMinutes: (parsedTarget != null && parsedTarget > 0)
          ? parsedTarget
          : null,
      isActive: active,
      createdAt: created,
      updatedAt: updated,
    );
  }

  Map<String, dynamic> toJson() => toDbMap();

  factory StudyGoal.fromJson(Map<String, dynamic> json) =>
      StudyGoal.fromDbMap(json);
}

const Object _goalUnset = Object();

String? _cleanNullable(Object? raw) {
  final s = raw?.toString().trim();
  return (s == null || s.isEmpty) ? null : s;
}

int? _parseIntOrNull(Object? raw) {
  if (raw == null) return null;
  if (raw is num) return raw.toInt();
  if (raw is String) {
    return int.tryParse(raw.trim()) ?? double.tryParse(raw.trim())?.toInt();
  }
  return null;
}
