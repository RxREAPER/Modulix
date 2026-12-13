import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/time_log.dart';
import '../services/auth_service.dart';
import '../services/database_service.dart';
import '../services/notification_service.dart';
import '../services/sync_service.dart';
import 'app_state_provider.dart';

final timeLogsProvider =
    StateNotifierProvider<TimeLogsNotifier, List<TimeLog>>((ref) {
  return TimeLogsNotifier(ref);
});

final focusLogsReadyProvider = FutureProvider<void>((ref) async {
  final notifier = ref.read(timeLogsProvider.notifier);
  await notifier.loadFuture;
  if (notifier.loadError != null) throw notifier.loadError!;
});

final projectFocusTotalsProvider =
    FutureProvider.autoDispose<Map<String, int>>((ref) async {
  ref.watch(timeLogsProvider);
  final db = await DatabaseService.instance.database;
  final rows = await db.rawQuery(
      'SELECT project_id, SUM(duration_secs) AS seconds FROM time_logs WHERE project_id IS NOT NULL AND duration_secs > 0 AND timestamp <= ? GROUP BY project_id',
      [DateTime.now().millisecondsSinceEpoch]);
  return {
    for (final row in rows)
      row['project_id'].toString(): (row['seconds'] as num?)?.toInt() ?? 0
  };
});

class TimeLogsNotifier extends StateNotifier<List<TimeLog>> {
  final Ref? _ref;
  Future<void>? _loadFuture;
  Object? loadError;
  Future<void> get loadFuture => _loadFuture ?? Future.value();

  void _refreshStreakReminder() {
    try {
      final appState = _ref?.read(appStateProvider).valueOrNull;
      if (appState != null) {
        unawaited(NotificationService.instance
            .syncAllReminders(appState)
            .catchError((Object _) {}));
      }
    } catch (_) {
      // Reminder refresh must not interrupt focus persistence.
    }
  }

  TimeLogsNotifier([this._ref]) : super([]) {
    _loadFuture = _load();
  }

  Future<void> _load() async {
    try {
      final logs = await DatabaseService.instance.getAllTimeLogs();
      state = logs;
      loadError = null;
    } catch (error) {
      loadError = error;
    }
  }

  Future<void> logTime(TimeLog entry) async {
    await _loadFuture;
    await DatabaseService.instance.insertLocalTimeLog(entry);
    if (loadError != null) {
      // A successful write can follow a transient read failure. Reload all
      // persisted records before declaring the history available again.
      await reloadFromDatabase();
    } else {
      state = [...state.where((log) => log.id != entry.id), entry];
    }
    _refreshStreakReminder();
    try {
      // If user is authenticated, post focus session to Supabase profiles via record_focus_session RPC
      final auth = AuthService.instance;
      if (auth.isAuthenticated && auth.client != null) {
        final userId = auth.currentUserId;
        if (userId != null && userId.isNotEmpty) {
          unawaited(
            auth.client!.rpc('record_focus_session', params: {
              'p_user_id': userId,
              'p_session_secs': entry.durationSecs,
              'p_session_id': entry.id,
            }).catchError((e) {
              debugPrint(
                  '[TimeLogsNotifier] record_focus_session RPC error: $e');
              return null;
            }),
          );
        }
      }

      if (_ref != null) {
        SyncService.instance.schedulePush(_ref);
      }
    } catch (_) {}
  }

  Future<void> reloadFromDatabase() async {
    _loadFuture = _load();
    await _loadFuture;
    _ref?.invalidate(focusLogsReadyProvider);
    if (loadError == null) _refreshStreakReminder();
  }

  Future<void> clearAll() async {
    state = [];
    await DatabaseService.instance.clearAllTimeLogs();
    _refreshStreakReminder();

    final now = DateTime.now();
    final nowMs = now.millisecondsSinceEpoch;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('modulix_time_logs_cleared_at_v1', nowMs);
    await prefs.setInt('modulix_last_synced_at_v1', nowMs);

    final auth = AuthService.instance;
    if (auth.isAuthenticated && auth.client != null) {
      final client = auth.client!;
      final userId = auth.currentUserId;
      if (userId != null && userId.isNotEmpty) {
        // Enqueue durable outbox delete mutation to guarantee cloud deletion even if offline
        await DatabaseService.instance.enqueueOutboxMutation(
          tableName: 'time_logs',
          operation: 'DELETE',
          payload: {
            'filter_column': 'user_id',
            'filter_value': userId,
          },
        );

        // Immediate direct remote wipe if online
        try {
          await client.from('time_logs').delete().eq('user_id', userId);
          await client.from('profiles').update({
            'total_study_secs': 0,
            'daily_study_secs': 0,
            'weekly_study_secs': 0,
            'monthly_study_secs': 0,
            'updated_at': now.toUtc().toIso8601String(),
          }).eq('id', userId);
        } catch (_) {}
      }
    }

    if (_ref != null) {
      SyncService.instance.schedulePush(_ref);
    }
  }

  List<TimeLog> forSubject(String subjectId) {
    return state.where((l) => l.subjectId == subjectId).toList();
  }

  int totalSecsForSubject(String subjectId) {
    int total = 0;
    for (final l in state) {
      if (l.subjectId == subjectId) total += l.durationSecs;
    }
    return total;
  }

  int totalSecsForType(String subjectId, String type) {
    int total = 0;
    for (final l in state) {
      if (l.subjectId == subjectId && l.topicType == type) {
        total += l.durationSecs;
      }
    }
    return total;
  }
}
