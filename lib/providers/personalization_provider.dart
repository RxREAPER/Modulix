import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../models/personalization_profile.dart';
import '../services/auth_service.dart';
import '../services/database_service.dart';
import '../services/personalization_engine.dart';
import '../services/personalization_sync_service.dart';
import '../services/sync_service.dart';
import 'app_state_provider.dart';
import 'time_log_provider.dart';

class PersonalizationNotifier extends AsyncNotifier<PersonalizationProfile> {
  @override
  Future<PersonalizationProfile> build() async {
    final stored = await DatabaseService.instance.loadPersonalizationState();
    if (stored == null) return PersonalizationProfile.defaults();
    return PersonalizationProfile.fromJson(stored.payload);
  }

  Future<void> _commit(
    PersonalizationProfile Function(PersonalizationProfile) updater, {
    String? eventType,
    Map<String, dynamic> eventPayload = const {},
  }) async {
    final current = state.valueOrNull ?? PersonalizationProfile.defaults();
    final updated = updater(current).copyWith(
      updatedAt: DateTime.now().toUtc(),
    );
    state = AsyncData(updated);
    await DatabaseService.instance.savePersonalizationState(
      payload: updated.toDbPayload(),
      updatedAt: updated.updatedAt,
      dirty: true,
    );
    if (eventType != null) {
      unawaited(PersonalizationSyncService.logEvent(
        AuthService.instance.client,
        AuthService.instance.currentUserId,
        eventType: eventType,
        payload: eventPayload,
      ));
    }
    SyncService.instance.schedulePush(ref);
  }

  void applySyncedProfile(PersonalizationProfile remote) {
    state = AsyncData(remote);
  }

  Future<void> setStudyStyle(
    StudyStyle style, {
    String source = 'manual',
    bool resetOrder = true,
  }) =>
      _commit(
        (p) => p.copyWith(
          studyStyle: style,
          styleSource: source,
          homeSectionOrder: resetOrder ? const [] : p.homeSectionOrder,
        ),
        eventType:
            source == 'adaptive_suggestion' ? 'suggestion_accepted' : 'style_changed',
        eventPayload: {'study_style': style.id, 'source': source},
      );

  Future<void> dismissSuggestion() => _commit(
        (p) => p.copyWith(
          suggestionCooldownUntil:
              DateTime.now().toUtc().add(const Duration(days: 14)),
        ),
        eventType: 'suggestion_dismissed',
      );

  Future<void> setHomeSectionOrder(List<HomeModuleId> order) => _commit(
        (p) => p.copyWith(homeSectionOrder: order),
        eventType: 'layout_customized',
        eventPayload: {'order': order.map((m) => m.id).toList()},
      );

  Future<void> togglePinnedSubject(String subjectId) {
    final clean = subjectId.trim();
    if (clean.isEmpty) return Future.value();
    return _commit(
      (p) {
        final next = List<String>.from(p.pinnedSubjectIds);
        if (next.contains(clean)) {
          next.remove(clean);
        } else if (next.length < 6) {
          next.add(clean);
        }
        return p.copyWith(pinnedSubjectIds: next);
      },
      eventType: 'pins_updated',
    );
  }

  Future<void> setDailyFocusTargetMins(int? minutes) {
    final valid =
        (minutes != null && minutes >= 15 && minutes <= 960) ? minutes : null;
    return _commit(
      (p) => p.copyWith(dailyFocusTargetMins: valid),
      eventType: 'goal_target_updated',
      eventPayload: {'daily_focus_target_mins': valid},
    );
  }

  Future<void> toggleStudyDay(int isoWeekday) {
    if (isoWeekday < 1 || isoWeekday > 7) return Future.value();
    return _commit((p) {
      final next = List<int>.from(p.preferredStudyDays);
      if (next.contains(isoWeekday)) {
        if (next.length > 1) next.remove(isoWeekday);
      } else {
        next.add(isoWeekday);
        next.sort();
      }
      return p.copyWith(preferredStudyDays: next);
    });
  }

  Future<void> setChronotype(
    Chronotype chronotype, {
    bool applySuggestedSchedule = false,
  }) async {
    await _commit((p) => p.copyWith(chronotype: chronotype));
    if (applySuggestedSchedule) {
      final appNotifier = ref.read(appStateProvider.notifier);
      await appNotifier.setDayStartHour(chronotype.suggestedDayStartHour);
      await appNotifier.setStudyReminderTime(chronotype.suggestedStudyReminder);
      await appNotifier
          .setStreakReminder(true, chronotype.suggestedStreakReminder);
    }
  }

  Future<void> setReminderTone(ReminderTone tone) =>
      _commit((p) => p.copyWith(reminderTone: tone));

  Future<void> setTimerDefaults(TimerDefaults defaults) =>
      _commit((p) => p.copyWith(timerDefaults: defaults));

  Future<void> reload() async {
    final stored = await DatabaseService.instance.loadPersonalizationState();
    state = AsyncData(
      stored == null
          ? PersonalizationProfile.defaults()
          : PersonalizationProfile.fromJson(stored.payload),
    );
  }
}

final personalizationProvider =
    AsyncNotifierProvider<PersonalizationNotifier, PersonalizationProfile>(
  PersonalizationNotifier.new,
);

/// Offline-safe snapshot computed deterministically from real local TimeLogs.
final personalizationSnapshotProvider = Provider<PersonalizationSnapshot>((ref) {
  final logs = ref.watch(timeLogsProvider);
  final dayStartHour =
      ref.watch(appStateProvider.select((v) => v.valueOrNull?.dayStartHour)) ?? 5;
  return PersonalizationEngine.computeSnapshot(
    logs: logs,
    dayStartHour: dayStartHour,
  );
});

/// Single resolved layout contract consumed by Home, Focus Picker, and Library.
final experienceLayoutProvider = Provider<ExperienceLayoutConfig>((ref) {
  final profile = ref.watch(personalizationProvider).valueOrNull ??
      PersonalizationProfile.defaults();
  final snapshot = ref.watch(personalizationSnapshotProvider);
  return ExperienceLayoutConfig(
    style: profile.studyStyle,
    moduleOrder: profile.resolvedOrder,
    pinnedSubjectIds: profile.pinnedSubjectIds,
    dailyFocusTargetMins: profile.dailyFocusTargetMins,
    preferredStudyDays: profile.preferredStudyDays,
    chronotype: profile.chronotype,
    snapshot: snapshot,
    showAdaptiveSuggestion: PersonalizationEngine.shouldShowSuggestion(
      profile: profile,
      snapshot: snapshot,
    ),
  );
});
