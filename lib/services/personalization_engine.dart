import '../models/personalization_profile.dart';
import '../models/time_log.dart';
import 'metrics_service.dart';

/// Deterministic offline evaluator mirroring Supabase's
/// `public.recompute_personalization_snapshot` RPC so guests and offline users
/// get identical adaptive style insights without login.
class PersonalizationEngine {
  const PersonalizationEngine._();

  static PersonalizationSnapshot computeSnapshot({
    required List<TimeLog> logs,
    required int dayStartHour,
    DateTime? now,
    int windowDays = 28,
  }) {
    final refNow = (now ?? DateTime.now()).toUtc();
    final safeWindow = windowDays.clamp(7, 90);
    final safeStartHour = dayStartHour.clamp(0, 23);
    final since = refNow.subtract(Duration(days: safeWindow));
    final last7Start = MetricsService.studyDayStart(safeStartHour, refNow.toLocal())
        .subtract(const Duration(days: 6));

    int totalSessions = 0;
    int totalSecs = 0;
    int soloSecs = 0;
    int taskSecs = 0;
    int syllabusSecs = 0;
    final hourBuckets = <int, int>{};
    final activeDayKeys7 = <String>{};

    for (final log in logs) {
      if (log.durationSecs <= 0) continue;
      final tsUtc = log.timestamp.toUtc();
      if (tsUtc.isAfter(refNow) || tsUtc.isBefore(since)) continue;

      totalSessions++;
      totalSecs += log.durationSecs;

      final hasGoal = log.goalId != null && log.goalId!.trim().isNotEmpty;
      final hasTask = log.taskId != null && log.taskId!.trim().isNotEmpty;
      final hasProject =
          log.projectId != null && log.projectId!.trim().isNotEmpty;
      final hasTopic = log.topicId != null && log.topicId!.trim().isNotEmpty;

      if (hasGoal || (!hasTask && !hasProject && !hasTopic)) {
        soloSecs += log.durationSecs;
      } else if (hasTask || hasProject) {
        taskSecs += log.durationSecs;
      } else {
        syllabusSecs += log.durationSecs;
      }

      final localTs = log.timestamp.toLocal();
      hourBuckets[localTs.hour] =
          (hourBuckets[localTs.hour] ?? 0) + log.durationSecs;

      if (!localTs.isBefore(last7Start)) {
        activeDayKeys7.add(MetricsService.todayKey(safeStartHour, localTs));
      }
    }

    final soloShare =
        totalSecs > 0 ? (soloSecs / totalSecs).clamp(0.0, 1.0) : 0.0;
    final taskShare =
        totalSecs > 0 ? (taskSecs / totalSecs).clamp(0.0, 1.0) : 0.0;
    final syllabusShare =
        totalSecs > 0 ? (syllabusSecs / totalSecs).clamp(0.0, 1.0) : 0.0;
    final avgMins =
        totalSessions > 0 ? ((totalSecs / totalSessions) / 60.0).round() : 0;

    int? peakHour;
    int bestSecs = -1;
    final sortedHours = hourBuckets.keys.toList()..sort();
    for (final h in sortedHours) {
      final secs = hourBuckets[h]!;
      if (secs > bestSecs) {
        bestSecs = secs;
        peakHour = h;
      }
    }

    StudyStyle suggested = StudyStyle.balanced;
    double confidence = 0.0;
    List<String> reasons = const [
      'Log a few more study sessions to unlock adaptive suggestions',
    ];

    if (totalSessions >= 5 && totalSecs > 0) {
      if (soloShare >= 0.60 &&
          soloShare >= taskShare &&
          soloShare >= syllabusShare) {
        suggested = StudyStyle.focusGoal;
        confidence = (0.55 + (soloShare - 0.50) * 0.85).clamp(0.0, 0.95);
        reasons = [
          '${(soloShare * 100).round()}% of your recent focus was solo or goal-based',
        ];
      } else if (taskShare >= 0.55 && taskShare >= syllabusShare) {
        suggested = StudyStyle.planner;
        confidence = (0.55 + (taskShare - 0.45) * 0.80).clamp(0.0, 0.95);
        reasons = [
          '${(taskShare * 100).round()}% of your recent focus was linked to tasks or projects',
        ];
      } else if (syllabusShare >= 0.50) {
        suggested = StudyStyle.syllabus;
        confidence = (0.55 + (syllabusShare - 0.40) * 0.80).clamp(0.0, 0.95);
        reasons = [
          '${(syllabusShare * 100).round()}% of your recent focus followed syllabus modules',
        ];
      } else {
        suggested = StudyStyle.balanced;
        confidence = 0.50;
        reasons = const [
          'Your study mix uses solo focus, tasks, and syllabus evenly',
        ];
      }
    }

    return PersonalizationSnapshot(
      windowDays: safeWindow,
      totalSessions: totalSessions,
      totalFocusSecs: totalSecs,
      soloGoalShare: soloShare,
      taskProjectShare: taskShare,
      syllabusShare: syllabusShare,
      peakFocusHour: peakHour,
      avgSessionMins: avgMins,
      activeDaysLast7: activeDayKeys7.length.clamp(0, 7),
      suggestedStyle: suggested,
      confidence: confidence,
      reasons: reasons,
      computedAt: refNow,
    );
  }

  static bool shouldShowSuggestion({
    required PersonalizationProfile profile,
    required PersonalizationSnapshot? snapshot,
    DateTime? now,
  }) {
    if (snapshot == null) return false;
    if (snapshot.totalSessions < 5) return false;
    if (snapshot.confidence < 0.65) return false;
    if (snapshot.suggestedStyle == profile.studyStyle) return false;
    final cooldown = profile.suggestionCooldownUntil;
    if (cooldown != null && !(now ?? DateTime.now().toUtc()).isAfter(cooldown)) {
      return false;
    }
    return true;
  }
}
