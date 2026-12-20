import 'package:flutter/foundation.dart';

/// Primary adaptive experience emphasis. Changes Home composition, visual hero,
/// and defaults — never locks or removes any Modulix feature.
enum StudyStyle {
  balanced(
    'balanced',
    'Balanced',
    'Clock, quick solo launch, today’s agenda, and active projects together.',
  ),
  focusGoal(
    'focus_goal',
    'Focus & Goal First',
    'Immersive focus stage, 1-tap Just Study, and your active Study Goal front and center.',
  ),
  planner(
    'planner',
    'Planner First',
    'Command desk layout leading with Today’s tasks, overdue triage, and project pacing.',
  ),
  syllabus(
    'syllabus',
    'Syllabus First',
    'Medical Atlas layout highlighting your MBBS year, pinned subjects, and module queue.',
  );

  final String id;
  final String label;
  final String description;
  const StudyStyle(this.id, this.label, this.description);

  static StudyStyle fromId(Object? raw) {
    final s = raw?.toString().trim();
    for (final v in values) {
      if (v.id == s) return v;
    }
    return StudyStyle.balanced;
  }

  List<HomeModuleId> get defaultOrder => switch (this) {
        StudyStyle.focusGoal => const [
            HomeModuleId.focusStage,
            HomeModuleId.studyGoal,
            HomeModuleId.todayAgenda,
            HomeModuleId.projects,
            HomeModuleId.syllabusPulse,
            HomeModuleId.deskClock,
          ],
        StudyStyle.planner => const [
            HomeModuleId.deskClock,
            HomeModuleId.todayAgenda,
            HomeModuleId.projects,
            HomeModuleId.studyGoal,
            HomeModuleId.syllabusPulse,
            HomeModuleId.focusStage,
          ],
        StudyStyle.syllabus => const [
            HomeModuleId.syllabusPulse,
            HomeModuleId.studyGoal,
            HomeModuleId.focusStage,
            HomeModuleId.deskClock,
            HomeModuleId.todayAgenda,
            HomeModuleId.projects,
          ],
        StudyStyle.balanced => const [
            HomeModuleId.deskClock,
            HomeModuleId.studyGoal,
            HomeModuleId.todayAgenda,
            HomeModuleId.projects,
            HomeModuleId.syllabusPulse,
            HomeModuleId.focusStage,
          ],
      };
}

enum Chronotype {
  earlyBird('early_bird', 'Early Bird', 4, '06:00', '20:00', 50),
  standard('standard', 'Daytime', 5, '08:30', '20:30', 25),
  nightOwl('night_owl', 'Night Owl', 6, '11:00', '22:30', 50);

  final String id;
  final String label;
  final int suggestedDayStartHour;
  final String suggestedStudyReminder;
  final String suggestedStreakReminder;
  final int suggestedFocusMins;
  const Chronotype(
    this.id,
    this.label,
    this.suggestedDayStartHour,
    this.suggestedStudyReminder,
    this.suggestedStreakReminder,
    this.suggestedFocusMins,
  );

  static Chronotype fromId(Object? raw) {
    final s = raw?.toString().trim();
    for (final v in values) {
      if (v.id == s) return v;
    }
    return Chronotype.standard;
  }
}

enum ReminderTone {
  gentle('gentle', 'Gentle'),
  balanced('balanced', 'Balanced'),
  quiet('quiet', 'Quiet');

  final String id;
  final String label;
  const ReminderTone(this.id, this.label);

  static ReminderTone fromId(Object? raw) {
    final s = raw?.toString().trim();
    for (final v in values) {
      if (v.id == s) return v;
    }
    return ReminderTone.balanced;
  }
}

enum HomeModuleId {
  deskClock('desk_clock', 'Study Clock'),
  focusStage('focus_stage', 'Focus Stage'),
  studyGoal('study_goal', 'Study Goal'),
  todayAgenda('today_agenda', 'Today'),
  projects('projects', 'Projects'),
  syllabusPulse('syllabus_pulse', 'MBBS & Subjects');

  final String id;
  final String label;
  const HomeModuleId(this.id, this.label);

  static HomeModuleId? tryParse(Object? raw) {
    final s = raw?.toString().trim();
    for (final v in values) {
      if (v.id == s) return v;
    }
    return null;
  }
}

@immutable
class TimerDefaults {
  final String mode; // 'countUp' | 'pomodoro'
  final int focusMins;
  final int breakMins;
  final bool autoBreak;
  final bool autoFocus;

  const TimerDefaults({
    this.mode = 'countUp',
    this.focusMins = 25,
    this.breakMins = 5,
    this.autoBreak = false,
    this.autoFocus = false,
  });

  TimerDefaults copyWith({
    String? mode,
    int? focusMins,
    int? breakMins,
    bool? autoBreak,
    bool? autoFocus,
  }) {
    return TimerDefaults(
      mode: mode ?? this.mode,
      focusMins: focusMins ?? this.focusMins,
      breakMins: breakMins ?? this.breakMins,
      autoBreak: autoBreak ?? this.autoBreak,
      autoFocus: autoFocus ?? this.autoFocus,
    );
  }

  Map<String, dynamic> toJson() => {
        'mode': mode,
        'focus_mins': focusMins,
        'break_mins': breakMins,
        'auto_break': autoBreak,
        'auto_focus': autoFocus,
      };

  factory TimerDefaults.fromJson(Object? raw) {
    if (raw is! Map) return const TimerDefaults();
    final mode = raw['mode']?.toString() == 'pomodoro' ? 'pomodoro' : 'countUp';
    return TimerDefaults(
      mode: mode,
      focusMins: (_parseInt(raw['focus_mins']) ?? 25).clamp(5, 180),
      breakMins: (_parseInt(raw['break_mins']) ?? 5).clamp(1, 60),
      autoBreak: _parseBool(raw['auto_break']),
      autoFocus: _parseBool(raw['auto_focus']),
    );
  }
}

@immutable
class PersonalizationSnapshot {
  final int windowDays;
  final int totalSessions;
  final int totalFocusSecs;
  final double soloGoalShare;
  final double taskProjectShare;
  final double syllabusShare;
  final int? peakFocusHour;
  final int avgSessionMins;
  final int activeDaysLast7;
  final StudyStyle suggestedStyle;
  final double confidence;
  final List<String> reasons;
  final DateTime computedAt;

  const PersonalizationSnapshot({
    this.windowDays = 28,
    this.totalSessions = 0,
    this.totalFocusSecs = 0,
    this.soloGoalShare = 0,
    this.taskProjectShare = 0,
    this.syllabusShare = 0,
    this.peakFocusHour,
    this.avgSessionMins = 0,
    this.activeDaysLast7 = 0,
    this.suggestedStyle = StudyStyle.balanced,
    this.confidence = 0,
    this.reasons = const [],
    required this.computedAt,
  });

  String? get formattedPeakWindow {
    final h = peakFocusHour;
    if (h == null) return null;
    String fmt(int hour) {
      final norm = hour % 24;
      final suffix = norm >= 12 ? 'PM' : 'AM';
      final display = norm % 12 == 0 ? 12 : norm % 12;
      return '$display $suffix';
    }

    return '${fmt(h)} – ${fmt(h + 2)}';
  }

  Map<String, dynamic> toJson() => {
        'window_days': windowDays,
        'total_sessions': totalSessions,
        'total_focus_secs': totalFocusSecs,
        'solo_goal_share': soloGoalShare,
        'task_project_share': taskProjectShare,
        'syllabus_share': syllabusShare,
        'peak_focus_hour': peakFocusHour,
        'avg_session_mins': avgSessionMins,
        'active_days_last_7': activeDaysLast7,
        'suggested_style': suggestedStyle.id,
        'confidence': confidence,
        'reasons': reasons,
        'computed_at': computedAt.toUtc().toIso8601String(),
      };

  factory PersonalizationSnapshot.fromJson(Map<String, dynamic> json) {
    final rawReasons = json['reasons'];
    return PersonalizationSnapshot(
      windowDays: (_parseInt(json['window_days']) ?? 28).clamp(7, 90),
      totalSessions: _parseInt(json['total_sessions']) ?? 0,
      totalFocusSecs: _parseInt(json['total_focus_secs']) ?? 0,
      soloGoalShare: (_parseDouble(json['solo_goal_share']) ?? 0).clamp(0, 1),
      taskProjectShare:
          (_parseDouble(json['task_project_share']) ?? 0).clamp(0, 1),
      syllabusShare: (_parseDouble(json['syllabus_share']) ?? 0).clamp(0, 1),
      peakFocusHour: _parseInt(json['peak_focus_hour']),
      avgSessionMins: _parseInt(json['avg_session_mins']) ?? 0,
      activeDaysLast7: (_parseInt(json['active_days_last_7']) ?? 0).clamp(0, 7),
      suggestedStyle: StudyStyle.fromId(json['suggested_style']),
      confidence: (_parseDouble(json['confidence']) ?? 0).clamp(0, 1),
      reasons: rawReasons is List
          ? rawReasons.map((e) => e.toString()).toList()
          : const [],
      computedAt: DateTime.tryParse(json['computed_at']?.toString() ?? '') ??
          DateTime.now().toUtc(),
    );
  }
}

@immutable
class PersonalizationProfile {
  final StudyStyle studyStyle;
  final String styleSource; // 'manual' | 'adaptive_suggestion' | 'onboarding'
  final List<String> pinnedSubjectIds; // max 6
  final List<HomeModuleId> homeSectionOrder; // empty => style defaultOrder
  final Map<String, Map<String, dynamic>> homeModuleOverrides;
  final TimerDefaults timerDefaults;
  final int? dailyFocusTargetMins; // 15..960, no end date!
  final List<int> preferredStudyDays; // ISO 1=Mon..7=Sun
  final Chronotype chronotype;
  final ReminderTone reminderTone;
  final DateTime? suggestionCooldownUntil;
  final int schemaVersion;
  final DateTime updatedAt;

  const PersonalizationProfile({
    this.studyStyle = StudyStyle.balanced,
    this.styleSource = 'manual',
    this.pinnedSubjectIds = const [],
    this.homeSectionOrder = const [],
    this.homeModuleOverrides = const {},
    this.timerDefaults = const TimerDefaults(),
    this.dailyFocusTargetMins,
    this.preferredStudyDays = const [1, 2, 3, 4, 5, 6, 7],
    this.chronotype = Chronotype.standard,
    this.reminderTone = ReminderTone.balanced,
    this.suggestionCooldownUntil,
    this.schemaVersion = 1,
    required this.updatedAt,
  });

  static PersonalizationProfile defaults() => PersonalizationProfile(
        updatedAt: DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      );

  /// Complete resolved Home order preserving every module exactly once.
  List<HomeModuleId> get resolvedOrder {
    final base = homeSectionOrder.isEmpty
        ? studyStyle.defaultOrder
        : homeSectionOrder;
    final seen = <HomeModuleId>{};
    final out = <HomeModuleId>[];
    for (final id in base) {
      if (seen.add(id)) out.add(id);
    }
    for (final id in studyStyle.defaultOrder) {
      if (seen.add(id)) out.add(id);
    }
    return out;
  }

  PersonalizationProfile copyWith({
    StudyStyle? studyStyle,
    String? styleSource,
    List<String>? pinnedSubjectIds,
    List<HomeModuleId>? homeSectionOrder,
    Map<String, Map<String, dynamic>>? homeModuleOverrides,
    TimerDefaults? timerDefaults,
    Object? dailyFocusTargetMins = _persUnset,
    List<int>? preferredStudyDays,
    Chronotype? chronotype,
    ReminderTone? reminderTone,
    Object? suggestionCooldownUntil = _persUnset,
    int? schemaVersion,
    DateTime? updatedAt,
  }) {
    return PersonalizationProfile(
      studyStyle: studyStyle ?? this.studyStyle,
      styleSource: styleSource ?? this.styleSource,
      pinnedSubjectIds: pinnedSubjectIds ?? this.pinnedSubjectIds,
      homeSectionOrder: homeSectionOrder ?? this.homeSectionOrder,
      homeModuleOverrides: homeModuleOverrides ?? this.homeModuleOverrides,
      timerDefaults: timerDefaults ?? this.timerDefaults,
      dailyFocusTargetMins: identical(dailyFocusTargetMins, _persUnset)
          ? this.dailyFocusTargetMins
          : dailyFocusTargetMins as int?,
      preferredStudyDays: preferredStudyDays ?? this.preferredStudyDays,
      chronotype: chronotype ?? this.chronotype,
      reminderTone: reminderTone ?? this.reminderTone,
      suggestionCooldownUntil: identical(suggestionCooldownUntil, _persUnset)
          ? this.suggestionCooldownUntil
          : suggestionCooldownUntil as DateTime?,
      schemaVersion: schemaVersion ?? this.schemaVersion,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toDbPayload() => {
        'study_style': studyStyle.id,
        'style_source': styleSource,
        'pinned_subject_ids': pinnedSubjectIds.take(6).toList(),
        'home_section_order': homeSectionOrder.map((m) => m.id).toList(),
        'home_module_overrides': homeModuleOverrides,
        'timer_defaults': timerDefaults.toJson(),
        'daily_focus_target_mins': dailyFocusTargetMins,
        'preferred_study_days': preferredStudyDays,
        'chronotype': chronotype.id,
        'reminder_tone': reminderTone.id,
        'suggestion_cooldown_until':
            suggestionCooldownUntil?.toUtc().toIso8601String(),
        'schema_version': schemaVersion,
        'updated_at': updatedAt.toUtc().toIso8601String(),
      };

  factory PersonalizationProfile.fromJson(Map<String, dynamic> json) {
    final rawPins = json['pinned_subject_ids'];
    final rawOrder = json['home_section_order'];
    final rawOverrides = json['home_module_overrides'];
    final rawDays = json['preferred_study_days'];
    final target = _parseInt(json['daily_focus_target_mins']);

    final overrides = <String, Map<String, dynamic>>{};
    if (rawOverrides is Map) {
      for (final e in rawOverrides.entries) {
        if (e.value is Map) {
          overrides[e.key.toString()] = Map<String, dynamic>.from(e.value as Map);
        }
      }
    }

    final days = rawDays is List
        ? rawDays
            .map((e) => _parseInt(e))
            .whereType<int>()
            .where((d) => d >= 1 && d <= 7)
            .toSet()
            .toList()
        : <int>[1, 2, 3, 4, 5, 6, 7];

    return PersonalizationProfile(
      studyStyle: StudyStyle.fromId(json['study_style']),
      styleSource: json['style_source']?.toString() ?? 'manual',
      pinnedSubjectIds: rawPins is List
          ? rawPins
              .map((e) => e.toString().trim())
              .where((s) => s.isNotEmpty)
              .toSet()
              .take(6)
              .toList()
          : const [],
      homeSectionOrder: rawOrder is List
          ? rawOrder
              .map(HomeModuleId.tryParse)
              .whereType<HomeModuleId>()
              .toList()
          : const [],
      homeModuleOverrides: overrides,
      timerDefaults: TimerDefaults.fromJson(json['timer_defaults']),
      dailyFocusTargetMins:
          (target != null && target >= 15 && target <= 960) ? target : null,
      preferredStudyDays: days.isEmpty ? const [1, 2, 3, 4, 5, 6, 7] : (days..sort()),
      chronotype: Chronotype.fromId(json['chronotype']),
      reminderTone: ReminderTone.fromId(json['reminder_tone']),
      suggestionCooldownUntil: DateTime.tryParse(
          json['suggestion_cooldown_until']?.toString() ?? ''),
      schemaVersion: _parseInt(json['schema_version']) ?? 1,
      updatedAt: DateTime.tryParse(json['updated_at']?.toString() ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
    );
  }
}

@immutable
class ExperienceLayoutConfig {
  final StudyStyle style;
  final List<HomeModuleId> moduleOrder;
  final List<String> pinnedSubjectIds;
  final int? dailyFocusTargetMins;
  final List<int> preferredStudyDays;
  final Chronotype chronotype;
  final PersonalizationSnapshot? snapshot;
  final bool showAdaptiveSuggestion;

  const ExperienceLayoutConfig({
    required this.style,
    required this.moduleOrder,
    required this.pinnedSubjectIds,
    this.dailyFocusTargetMins,
    required this.preferredStudyDays,
    required this.chronotype,
    this.snapshot,
    this.showAdaptiveSuggestion = false,
  });

  bool isCompact(HomeModuleId id) => switch (style) {
        StudyStyle.focusGoal =>
          id == HomeModuleId.todayAgenda || id == HomeModuleId.projects,
        StudyStyle.planner => id == HomeModuleId.focusStage,
        StudyStyle.syllabus => id == HomeModuleId.projects,
        StudyStyle.balanced => false,
      };
}

const Object _persUnset = Object();

int? _parseInt(Object? raw) {
  if (raw == null) return null;
  if (raw is num) return raw.toInt();
  if (raw is String) {
    return int.tryParse(raw.trim()) ?? double.tryParse(raw.trim())?.toInt();
  }
  return null;
}

double? _parseDouble(Object? raw) {
  if (raw == null) return null;
  if (raw is num) return raw.toDouble();
  if (raw is String) return double.tryParse(raw.trim());
  return null;
}

bool _parseBool(Object? raw, [bool fallback = false]) {
  if (raw == null) return fallback;
  if (raw is bool) return raw;
  if (raw is num) return raw != 0;
  final s = raw.toString().trim().toLowerCase();
  if (s == 'true' || s == '1') return true;
  if (s == 'false' || s == '0') return false;
  return fallback;
}
