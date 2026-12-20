bool _parseBool(dynamic val, [bool fallback = false]) {
  if (val == null) return fallback;
  if (val is bool) return val;
  if (val is num) return val != 0;
  if (val is String) {
    final s = val.trim().toLowerCase();
    if (s == 'true' || s == '1') return true;
    if (s == 'false' || s == '0') return false;
  }
  return fallback;
}

int? _parseIntOrNull(dynamic val) {
  if (val == null) return null;
  if (val is num) return val.toInt();
  if (val is String) {
    return int.tryParse(val) ?? double.tryParse(val)?.toInt();
  }
  return null;
}

int _parseInt(dynamic val, [int fallback = 0]) {
  return _parseIntOrNull(val) ?? fallback;
}

double _parseDouble(dynamic val, [double fallback = 0.0]) {
  if (val == null) return fallback;
  if (val is num) return val.toDouble();
  if (val is String) {
    return double.tryParse(val) ?? fallback;
  }
  return fallback;
}

/// The user's single subject study plan
class StudyPlan {
  final String targetSubject;      // subject id
  final String targetDate;         // ISO date string
  final int? videosPerDay;
  final List<String> targetUnits;  // chapter names (empty = whole subject)
  final String? focusChapterName;
  final double dailyHours;
  final int revisionCycles;

  const StudyPlan({
    this.targetSubject = '',
    this.targetDate = '',
    this.videosPerDay,
    this.targetUnits = const [],
    this.focusChapterName,
    this.dailyHours = 4.0,
    this.revisionCycles = 1,
  });

  bool get isConfigured =>
      targetSubject.isNotEmpty && targetDate.isNotEmpty && videosPerDay != null;

  StudyPlan copyWith({
    String? targetSubject,
    String? targetDate,
    int? videosPerDay,
    List<String>? targetUnits,
    String? focusChapterName,
    double? dailyHours,
    int? revisionCycles,
  }) {
    return StudyPlan(
      targetSubject: targetSubject ?? this.targetSubject,
      targetDate: targetDate ?? this.targetDate,
      videosPerDay: videosPerDay ?? this.videosPerDay,
      targetUnits: targetUnits ?? this.targetUnits,
      focusChapterName: focusChapterName ?? this.focusChapterName,
      dailyHours: dailyHours ?? this.dailyHours,
      revisionCycles: revisionCycles ?? this.revisionCycles,
    );
  }

  Map<String, dynamic> toJson() => {
        'targetSubject': targetSubject,
        'targetDate': targetDate,
        'videosPerDay': videosPerDay,
        'targetUnits': targetUnits,
        'focusChapterName': focusChapterName,
        'dailyHours': dailyHours,
        'revisionCycles': revisionCycles,
      };

  factory StudyPlan.fromJson(Map<String, dynamic> json) => StudyPlan(
        targetSubject: json['targetSubject']?.toString() ?? '',
        targetDate: json['targetDate']?.toString() ?? '',
        videosPerDay: _parseIntOrNull(json['videosPerDay']),
        targetUnits: (json['targetUnits'] as List<dynamic>?)
                ?.map((e) => e.toString())
                .toList() ??
            [],
        focusChapterName: json['focusChapterName']?.toString(),
        dailyHours: _parseDouble(json['dailyHours'], 4.0),
        revisionCycles: _parseInt(json['revisionCycles'], 1),
      );

  static const empty = StudyPlan();
}

/// Per-edition state partition (mirrors JS edition partitions in schema v4)
class EditionState {
  final StudyPlan plan;
  final Map<String, dynamic> completedVideos; // videoId → ISO timestamp or true
  final Map<String, dynamic> completedQBanks; // qbankId → ISO timestamp or true
  final Map<String, dynamic> completedNotes;  // noteId → ISO timestamp or true
  final Map<String, int> dailyHistory;        // dateKey → count
  final List<String> bulkCompletedChapters;
  final List<String> queueBatchVideoIds;
  final List<String> staleBatchVideoIds;
  final int queueCompletedInBatch;

  const EditionState({
    this.plan = StudyPlan.empty,
    this.completedVideos = const {},
    this.completedQBanks = const {},
    this.completedNotes = const {},
    this.dailyHistory = const {},
    this.bulkCompletedChapters = const [],
    this.queueBatchVideoIds = const [],
    this.staleBatchVideoIds = const [],
    this.queueCompletedInBatch = 0,
  });

  EditionState copyWith({
    StudyPlan? plan,
    Map<String, dynamic>? completedVideos,
    Map<String, dynamic>? completedQBanks,
    Map<String, dynamic>? completedNotes,
    Map<String, int>? dailyHistory,
    List<String>? bulkCompletedChapters,
    List<String>? queueBatchVideoIds,
    List<String>? staleBatchVideoIds,
    int? queueCompletedInBatch,
  }) {
    return EditionState(
      plan: plan ?? this.plan,
      completedVideos: completedVideos ?? this.completedVideos,
      completedQBanks: completedQBanks ?? this.completedQBanks,
      completedNotes: completedNotes ?? this.completedNotes,
      dailyHistory: dailyHistory ?? this.dailyHistory,
      bulkCompletedChapters: bulkCompletedChapters ?? this.bulkCompletedChapters,
      queueBatchVideoIds: queueBatchVideoIds ?? this.queueBatchVideoIds,
      staleBatchVideoIds: staleBatchVideoIds ?? this.staleBatchVideoIds,
      queueCompletedInBatch: queueCompletedInBatch ?? this.queueCompletedInBatch,
    );
  }

  Map<String, dynamic> toJson() => {
        'plan': plan.toJson(),
        'completedVideos': completedVideos,
        'completedQBanks': completedQBanks,
        'completedNotes': completedNotes,
        'dailyHistory': dailyHistory,
        'bulkCompletedChapters': bulkCompletedChapters,
        'queueBatchVideoIds': queueBatchVideoIds,
        'staleBatchVideoIds': staleBatchVideoIds,
        'queueCompletedInBatch': queueCompletedInBatch,
      };

  factory EditionState.fromJson(Map<String, dynamic> json) => EditionState(
        plan: json['plan'] != null && json['plan'] is Map
            ? StudyPlan.fromJson(Map<String, dynamic>.from(json['plan'] as Map))
            : StudyPlan.empty,
        completedVideos: json['completedVideos'] is Map
            ? Map<String, dynamic>.from(json['completedVideos'] as Map)
            : {},
        completedQBanks: json['completedQBanks'] is Map
            ? Map<String, dynamic>.from(json['completedQBanks'] as Map)
            : {},
        completedNotes: json['completedNotes'] is Map
            ? Map<String, dynamic>.from(json['completedNotes'] as Map)
            : {},
        dailyHistory: (json['dailyHistory'] as Map?)
                ?.map((k, v) => MapEntry(k.toString(), _parseInt(v, 0))) ??
            {},
        bulkCompletedChapters:
            (json['bulkCompletedChapters'] as List<dynamic>?)
                    ?.map((e) => e.toString())
                    .toList() ??
                [],
        queueBatchVideoIds:
            (json['queueBatchVideoIds'] as List<dynamic>?)
                    ?.map((e) => e.toString())
                    .toList() ??
                [],
        staleBatchVideoIds:
            (json['staleBatchVideoIds'] as List<dynamic>?)
                    ?.map((e) => e.toString())
                    .toList() ??
                [],
        queueCompletedInBatch: _parseInt(json['queueCompletedInBatch'], 0),
      );

  static const empty = EditionState();
}

/// MBBS academic stage / year options (strictly medical tracks).
enum MbbsYear {
  firstYear('first_year', '1st Year', '1st Yr'),
  secondYear('second_year', '2nd Year', '2nd Yr'),
  thirdYear('third_year', '3rd Year', '3rd Yr'),
  finalYear('final_year', 'Final Year', 'Final Yr'),
  intern('intern', 'Intern', 'Intern'),
  postIntern('post_intern', 'Post-Intern', 'Post-Int');

  final String id;
  final String label;
  final String tagLabel;
  const MbbsYear(this.id, this.label, this.tagLabel);

  static MbbsYear? tryParse(Object? raw) {
    final s = raw?.toString().trim();
    if (s == null || s.isEmpty) return null;
    for (final y in values) {
      if (y.id == s) return y;
    }
    return null;
  }
}

/// Primary medical exam target options.
enum TargetExam {
  universityProfs('university_profs', 'University Profs'),
  neetPg('neet_pg', 'NEET PG'),
  iniCet('ini_cet', 'INI-CET'),
  fmge('fmge', 'FMGE');

  final String id;
  final String label;
  const TargetExam(this.id, this.label);

  static TargetExam? tryParse(Object? raw) {
    final s = raw?.toString().trim();
    if (s == null || s.isEmpty) return null;
    for (final e in values) {
      if (e.id == s) return e;
    }
    return null;
  }
}

/// Sentinel for clearing nullable fields in copyWith.
const Object _unset = Object();

/// Root app state
class AppState {
  final bool onboardingDone;
  final String doctorName;
  final String activeEdition;   // 'marrow_8' | 'marrow_6_5' | 'self_study'
  final MbbsYear? mbbsYear;
  final TargetExam? targetExam;
  final String? targetExamDate; // optional ISO YYYY-MM-DD (exam countdown only)
  final ThemePref themePref;
  final String palettePresetId; // 'paper' | 'obsidian' | 'slate' | 'sepia'
  final String accentColorId;   // 'cobalt' | 'emerald' | 'amethyst' | 'amber' | 'coral'
  final String avatarColorId;   // profile avatar palette id (see profile_customization.dart)
  final String avatarIconId;    // profile avatar icon id ('letter' = show initial)
  final int dayStartHour;       // e.g. 5 for 5:00 AM
  final bool dailyReminderEnabled;
  final String studyReminderTime;     // e.g. '09:00'
  final bool streakReminderEnabled;
  final String streakReminderTime;    // e.g. '20:00'
  final bool moduleTasksReminderEnabled;
  final String moduleTasksReminderTime; // e.g. '08:00'
  final bool focusTimerAlertsEnabled;
  final bool liveTimerNotificationEnabled;
  final String? leaderboardDisplayName;
  final bool isLeaderboardAnonymous;
  final bool leaderboardVisible;
  final Map<String, EditionState> editions; // keyed by edition id

  const AppState({
    this.onboardingDone = false,
    this.doctorName = 'Dr',
    this.activeEdition = 'marrow_8',
    this.mbbsYear,
    this.targetExam,
    this.targetExamDate,
    this.themePref = ThemePref.system,
    this.palettePresetId = 'paper',
    this.accentColorId = 'cobalt',
    this.avatarColorId = 'indigo',
    this.avatarIconId = 'letter',
    this.dayStartHour = 5,
    this.dailyReminderEnabled = true,
    this.studyReminderTime = '08:30',
    this.streakReminderEnabled = true,
    this.streakReminderTime = '20:30',
    this.moduleTasksReminderEnabled = true,
    this.moduleTasksReminderTime = '08:00',
    this.focusTimerAlertsEnabled = true,
    this.liveTimerNotificationEnabled = true,
    this.leaderboardDisplayName,
    this.isLeaderboardAnonymous = false,
    this.leaderboardVisible = true,
    this.editions = const {},
  });

  /// Exact note displayed when Self-Study edition is chosen.
  static const String selfStudyTrackingNote =
      'Right now, Modulix only supports standard platform-based tracking. '
      'Textbook & university QBank (HAQ) tracking will be available in future updates.';

  bool get isSelfStudyEdition => activeEdition == 'self_study';

  String get publicDisplayName {
    final clean = doctorName.trim();
    if (clean.isEmpty || clean.toLowerCase() == 'doctor') {
      final code = (clean.isEmpty ? 'flowmd' : clean).hashCode.abs() % 9000 + 1000;
      return 'User $code';
    }
    return clean.startsWith('Dr') ? clean : 'Dr. $clean';
  }

  EditionState get currentEdition =>
      editions[activeEdition] ?? const EditionState();

  AppState copyWith({
    bool? onboardingDone,
    String? doctorName,
    String? activeEdition,
    Object? mbbsYear = _unset,
    Object? targetExam = _unset,
    Object? targetExamDate = _unset,
    ThemePref? themePref,
    String? palettePresetId,
    String? accentColorId,
    String? avatarColorId,
    String? avatarIconId,
    int? dayStartHour,
    bool? dailyReminderEnabled,
    String? studyReminderTime,
    bool? streakReminderEnabled,
    String? streakReminderTime,
    bool? moduleTasksReminderEnabled,
    String? moduleTasksReminderTime,
    bool? focusTimerAlertsEnabled,
    bool? liveTimerNotificationEnabled,
    String? leaderboardDisplayName,
    bool? isLeaderboardAnonymous,
    bool? leaderboardVisible,
    Map<String, EditionState>? editions,
  }) {
    return AppState(
      onboardingDone: onboardingDone ?? this.onboardingDone,
      doctorName: doctorName ?? this.doctorName,
      activeEdition: activeEdition ?? this.activeEdition,
      mbbsYear: identical(mbbsYear, _unset)
          ? this.mbbsYear
          : mbbsYear as MbbsYear?,
      targetExam: identical(targetExam, _unset)
          ? this.targetExam
          : targetExam as TargetExam?,
      targetExamDate: identical(targetExamDate, _unset)
          ? this.targetExamDate
          : targetExamDate as String?,
      themePref: themePref ?? this.themePref,
      palettePresetId: palettePresetId ?? this.palettePresetId,
      accentColorId: accentColorId ?? this.accentColorId,
      avatarColorId: avatarColorId ?? this.avatarColorId,
      avatarIconId: avatarIconId ?? this.avatarIconId,
      dayStartHour: dayStartHour ?? this.dayStartHour,
      dailyReminderEnabled: dailyReminderEnabled ?? this.dailyReminderEnabled,
      studyReminderTime: studyReminderTime ?? this.studyReminderTime,
      streakReminderEnabled: streakReminderEnabled ?? this.streakReminderEnabled,
      streakReminderTime: streakReminderTime ?? this.streakReminderTime,
      moduleTasksReminderEnabled:
          moduleTasksReminderEnabled ?? this.moduleTasksReminderEnabled,
      moduleTasksReminderTime:
          moduleTasksReminderTime ?? this.moduleTasksReminderTime,
      focusTimerAlertsEnabled:
          focusTimerAlertsEnabled ?? this.focusTimerAlertsEnabled,
      liveTimerNotificationEnabled:
          liveTimerNotificationEnabled ?? this.liveTimerNotificationEnabled,
      leaderboardDisplayName:
          leaderboardDisplayName ?? this.leaderboardDisplayName,
      isLeaderboardAnonymous:
          isLeaderboardAnonymous ?? this.isLeaderboardAnonymous,
      leaderboardVisible: leaderboardVisible ?? this.leaderboardVisible,
      editions: editions ?? this.editions,
    );
  }

  AppState withEdition(String editionId, EditionState edState) {
    return copyWith(editions: {...editions, editionId: edState});
  }

  AppState updateCurrentEdition(EditionState Function(EditionState) updater) {
    final updated = updater(currentEdition);
    return withEdition(activeEdition, updated);
  }

  AppState updateEdition(String editionId, EditionState Function(EditionState) updater) =>
      withEdition(editionId, updater(editions[editionId] ?? const EditionState()));

  Map<String, dynamic> toJson() => {
        'onboardingDone': onboardingDone,
        'doctorName': doctorName,
        'activeEdition': activeEdition,
        if (mbbsYear != null) 'mbbsYear': mbbsYear!.id,
        if (targetExam != null) 'targetExam': targetExam!.id,
        if (targetExamDate != null && targetExamDate!.isNotEmpty)
          'targetExamDate': targetExamDate,
        'themePref': themePref.name,
        'palettePresetId': palettePresetId,
        'accentColorId': accentColorId,
        'avatarColorId': avatarColorId,
        'avatarIconId': avatarIconId,
        'dayStartHour': dayStartHour,
        'dailyReminderEnabled': dailyReminderEnabled,
        'studyReminderTime': studyReminderTime,
        'streakReminderEnabled': streakReminderEnabled,
        'streakReminderTime': streakReminderTime,
        'moduleTasksReminderEnabled': moduleTasksReminderEnabled,
        'moduleTasksReminderTime': moduleTasksReminderTime,
        'focusTimerAlertsEnabled': focusTimerAlertsEnabled,
        'liveTimerNotificationEnabled': liveTimerNotificationEnabled,
        'leaderboardDisplayName': leaderboardDisplayName,
        'isLeaderboardAnonymous': isLeaderboardAnonymous,
        'leaderboardVisible': leaderboardVisible,
        'editions': editions.map((k, v) => MapEntry(k, v.toJson())),
      };

  factory AppState.fromJson(Map<String, dynamic> json) => AppState(
        onboardingDone: _parseBool(json['onboardingDone'], false),
        doctorName: json['doctorName']?.toString() ?? 'Dr',
        activeEdition: json['activeEdition']?.toString() ?? 'marrow_8',
        mbbsYear: MbbsYear.tryParse(json['mbbsYear']),
        targetExam: TargetExam.tryParse(json['targetExam']),
        targetExamDate: _parseNullableIsoDate(json['targetExamDate']),
        themePref: ThemePref.values.firstWhere(
          (e) => e.name == json['themePref']?.toString(),
          orElse: () => ThemePref.system,
        ),
        palettePresetId: json['palettePresetId']?.toString() ?? 'paper',
        accentColorId: json['accentColorId']?.toString() ?? 'cobalt',
        avatarColorId: json['avatarColorId']?.toString() ?? 'indigo',
        avatarIconId: json['avatarIconId']?.toString() ?? 'letter',
        dayStartHour: _parseInt(json['dayStartHour'], 5),
        dailyReminderEnabled: _parseBool(json['dailyReminderEnabled'], true),
        studyReminderTime: json['studyReminderTime']?.toString() ?? '08:30',
        streakReminderEnabled: _parseBool(json['streakReminderEnabled'], true),
        streakReminderTime: json['streakReminderTime']?.toString() ?? '20:30',
        moduleTasksReminderEnabled:
            _parseBool(json['moduleTasksReminderEnabled'], true),
        moduleTasksReminderTime:
            json['moduleTasksReminderTime']?.toString() ?? '08:00',
        focusTimerAlertsEnabled:
            _parseBool(json['focusTimerAlertsEnabled'], true),
        liveTimerNotificationEnabled:
            _parseBool(json['liveTimerNotificationEnabled'], true),
        leaderboardDisplayName: json['leaderboardDisplayName']?.toString(),
        isLeaderboardAnonymous: _parseBool(json['isLeaderboardAnonymous'], false),
        leaderboardVisible: _parseBool(json['leaderboardVisible'], true),
        editions: (json['editions'] as Map?)?.entries.fold<Map<String, EditionState>>(
              {},
              (acc, entry) {
                if (entry.value is Map) {
                  acc[entry.key.toString()] = EditionState.fromJson(
                      Map<String, dynamic>.from(entry.value as Map));
                }
                return acc;
              },
            ) ??
            {},
      );

  static String? _parseNullableIsoDate(Object? raw) {
    final s = raw?.toString().trim();
    if (s == null || s.isEmpty) return null;
    final parsed = DateTime.tryParse(s);
    if (parsed == null) return null;
    final y = parsed.year.toString().padLeft(4, '0');
    final m = parsed.month.toString().padLeft(2, '0');
    final d = parsed.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static const empty = AppState();
}

enum ThemePref { light, dark, system }
