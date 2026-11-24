import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'tasks_hub_provider.dart';
import 'time_log_provider.dart';

const String _kQuickStartDismissed = 'quick_start_dismissed';
const String _kQuickStartCollapsed = 'quick_start_collapsed';
const String _kQuickStartCurriculumVisited = 'quick_start_curriculum_visited';
const String _kQuickStartClockPersonalized = 'quick_start_clock_personalized';

class QuickStartState {
  final bool isDismissed;
  final bool isCollapsed;
  final bool hasSetTarget;
  final bool hasFocused;
  final bool hasExploredCurriculum;
  final bool hasPersonalizedClock;

  const QuickStartState({
    this.isDismissed = false,
    this.isCollapsed = false,
    this.hasSetTarget = false,
    this.hasFocused = false,
    this.hasExploredCurriculum = false,
    this.hasPersonalizedClock = false,
  });

  int get completedCount {
    int c = 0;
    if (hasSetTarget) c++;
    if (hasFocused) c++;
    if (hasExploredCurriculum) c++;
    if (hasPersonalizedClock) c++;
    return c;
  }

  int get totalCount => 4;
  double get progress => completedCount / totalCount;
  bool get isAllCompleted => completedCount >= totalCount;

  QuickStartState copyWith({
    bool? isDismissed,
    bool? isCollapsed,
    bool? hasSetTarget,
    bool? hasFocused,
    bool? hasExploredCurriculum,
    bool? hasPersonalizedClock,
  }) {
    return QuickStartState(
      isDismissed: isDismissed ?? this.isDismissed,
      isCollapsed: isCollapsed ?? this.isCollapsed,
      hasSetTarget: hasSetTarget ?? this.hasSetTarget,
      hasFocused: hasFocused ?? this.hasFocused,
      hasExploredCurriculum:
          hasExploredCurriculum ?? this.hasExploredCurriculum,
      hasPersonalizedClock:
          hasPersonalizedClock ?? this.hasPersonalizedClock,
    );
  }
}

final quickStartProvider =
    StateNotifierProvider<QuickStartNotifier, QuickStartState>((ref) {
  return QuickStartNotifier(ref);
});

class QuickStartNotifier extends StateNotifier<QuickStartState> {
  final Ref _ref;

  QuickStartNotifier(this._ref, [QuickStartState? initialState])
      : super(initialState ?? const QuickStartState()) {
    if (initialState == null) {
      _init();
    }
  }

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    final isDismissed = prefs.getBool(_kQuickStartDismissed) ?? false;
    final isCollapsed = prefs.getBool(_kQuickStartCollapsed) ?? false;
    final curriculumVisited =
        prefs.getBool(_kQuickStartCurriculumVisited) ?? false;
    final clockPersonalized =
        prefs.getBool(_kQuickStartClockPersonalized) ?? false;

    // Check live state
    final tasks = _ref.read(tasksHubProvider).valueOrNull;
    final hasTasks = (tasks?.todayTasks.isNotEmpty ?? false) ||
        (tasks?.todayCompletedTasks.isNotEmpty ?? false);

    final timeLogs = _ref.read(timeLogsProvider);
    final hasLogs = timeLogs.isNotEmpty;

    state = QuickStartState(
      isDismissed: isDismissed,
      isCollapsed: isCollapsed,
      hasSetTarget: hasTasks,
      hasFocused: hasLogs,
      hasExploredCurriculum: curriculumVisited,
      hasPersonalizedClock: clockPersonalized,
    );

    // Listen to changes in tasks
    _ref.listen<AsyncValue<dynamic>>(tasksHubProvider, (_, next) {
      final t = next.valueOrNull;
      if (t != null) {
        final hasAny = (t.todayTasks.isNotEmpty as bool) ||
            (t.todayCompletedTasks.isNotEmpty as bool);
        if (hasAny != state.hasSetTarget) {
          state = state.copyWith(hasSetTarget: hasAny);
        }
      }
    });

    // Listen to changes in time logs
    _ref.listen(timeLogsProvider, (_, next) {
      final hasAny = next.isNotEmpty;
      if (hasAny != state.hasFocused) {
        state = state.copyWith(hasFocused: hasAny);
      }
    });
  }

  Future<void> toggleCollapse() async {
    final nextState = !state.isCollapsed;
    state = state.copyWith(isCollapsed: nextState);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kQuickStartCollapsed, nextState);
  }

  Future<void> markCurriculumVisited() async {
    if (state.hasExploredCurriculum) return;
    state = state.copyWith(hasExploredCurriculum: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kQuickStartCurriculumVisited, true);
  }

  Future<void> markClockPersonalized() async {
    if (state.hasPersonalizedClock) return;
    state = state.copyWith(hasPersonalizedClock: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kQuickStartClockPersonalized, true);
  }

  Future<void> completeNextPending() async {
    if (!state.hasSetTarget) {
      state = state.copyWith(hasSetTarget: true);
    } else if (!state.hasFocused) {
      state = state.copyWith(hasFocused: true);
    } else if (!state.hasExploredCurriculum) {
      await markCurriculumVisited();
    } else if (!state.hasPersonalizedClock) {
      await markClockPersonalized();
    }
  }

  Future<void> dismiss() async {
    state = state.copyWith(isDismissed: true);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_kQuickStartDismissed, true);
  }
}
