import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:modulix/providers/leaderboard_provider.dart';
import 'package:modulix/providers/time_log_provider.dart';
import 'package:modulix/models/time_log.dart';
import 'package:modulix/services/auth_service.dart';
import 'package:modulix/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Logs extends TimeLogsNotifier {
  _Logs(List<TimeLog> values) : super() {
    state = values;
  }
  void replace(List<TimeLog> values) => state = values;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test(
      'empty server, real entries, and outage never invent peers or write profiles',
      () async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    var mode = 0;
    final requests = <http.Request>[];
    final client = SupabaseClient('https://example.invalid', 'fixture-key',
        httpClient: MockClient((request) async {
      requests.add(request);
      if (mode == 2) {
        return http.Response('{"message":"offline"}', 503,
            request: request, headers: {'content-type': 'application/json'});
      }
      final rows = mode == 0
          ? []
          : [
              ['real-id', 'Real doctor', 120, 'indigo', 'letter', 300]
            ];
      return http.Response(
          jsonEncode({
            'daily': rows,
            'weekly': rows,
            'monthly': rows,
            'yearly': rows,
            'total_users': rows.length,
            'user_standing': null,
          }),
          200,
          request: request,
          headers: {'content-type': 'application/json'});
    }));
    AuthService.instance.setTestClient(client);
    final container = ProviderContainer();
    addTearDown(() async {
      container.dispose();
      AuthService.instance.setTestClient(null);
      await client.dispose();
    });
    final notifier = container.read(leaderboardProvider.notifier);
    await notifier.refreshStandings();
    var state = container.read(leaderboardProvider);
    expect(state.hasRemoteData, isTrue);
    expect(state.dailyEntries, isEmpty);
    expect(state.userDailyStanding.rank, 0);

    mode = 1;
    await notifier.refreshStandings();
    state = container.read(leaderboardProvider);
    expect(state.dailyEntries.map((e) => e.id), ['real-id']);
    expect(state.userDailyStanding.rank, 0);

    mode = 2;
    await notifier.refreshStandings();
    state = container.read(leaderboardProvider);
    expect(state.hasRemoteData, isFalse);
    expect(state.dailyEntries, isEmpty);
    expect(state.userDailyStanding.rank, 0);
    expect(requests.where((r) => r.method == 'PATCH'), isEmpty);
    expect(requests.where((r) => r.url.path.contains('/profiles')), isEmpty,
        reason: 'Do not fall back to stale profile aggregates');
  });
  test(
      'local totals refresh after a same-count session edit and ignore future records',
      () async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    AuthService.instance.setTestClient(null);
    final now = DateTime.now();
    TimeLog entry(int seconds, DateTime time) => TimeLog(
        id: 'one',
        subjectId: 'general',
        topicType: 'task',
        topicTitle: '',
        chapterName: '',
        durationSecs: seconds,
        timestamp: time);
    final logs = _Logs([entry(60, now.subtract(const Duration(seconds: 1)))]);
    final container = ProviderContainer(
        overrides: [timeLogsProvider.overrideWith((ref) => logs)]);
    addTearDown(container.dispose);
    final board = container.read(leaderboardProvider.notifier);
    await board.refreshStandings();
    expect(container.read(leaderboardProvider).userYearlyStanding.totalSeconds,
        60);
    logs.replace([entry(90, now.subtract(const Duration(seconds: 1)))]);
    await board.refreshStandings();
    expect(container.read(leaderboardProvider).userYearlyStanding.totalSeconds,
        90);
    logs.replace([entry(500, now.add(const Duration(days: 1)))]);
    await board.refreshStandings();
    expect(
        container.read(leaderboardProvider).userYearlyStanding.totalSeconds, 0);
  });
}
