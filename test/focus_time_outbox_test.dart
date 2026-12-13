import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/models/time_log.dart';
import 'package:modulix/providers/daily_tasks_provider.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
import 'package:modulix/providers/time_log_provider.dart';
import 'package:modulix/services/auth_service.dart';
import 'package:modulix/services/database_service.dart';
import 'package:modulix/services/metrics_service.dart';
import 'package:modulix/services/network_resilience_service.dart';
import 'package:modulix/services/storage_service.dart';
import 'package:modulix/services/sync_payload_comparison.dart';
import 'package:modulix/services/sync_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  });
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    DatabaseService.instance.setTestDatabase(null);
  });

  TimeLog oldLog(String id) => TimeLog(
        id: id,
        subjectId: 'renal',
        projectId: 'project-fixture',
        topicType: 'task',
        topicTitle: 'Review',
        durationSecs: 70,
        timestamp: DateTime.now().subtract(const Duration(days: 2)),
      );

  test(
      'local log and durable upload commit together and retry only queues once',
      () async {
    final service = DatabaseService.instance;
    final db = await service.database;
    await service.clearAllTimeLogs();
    final log = oldLog('delayed-local');
    await service.insertLocalTimeLog(log);
    await service.insertLocalTimeLog(log);
    final records =
        await db.query('time_logs', where: 'id = ?', whereArgs: [log.id]);
    final pending = await db.query('sync_outbox',
        where: 'client_mutation_id = ?', whereArgs: ['focus_log_${log.id}']);
    expect(records, hasLength(1));
    expect(pending, hasLength(1));
    final payload =
        jsonDecode(pending.single['payload'] as String) as Map<String, dynamic>;
    expect(payload['timestamp'], log.timestamp.millisecondsSinceEpoch);
    expect(payload['duration_secs'], 70);
    if (const bool.fromEnvironment('PROJECT_FOCUS_CLOUD_ENABLED')) {
      expect(payload['project_id'], 'project-fixture');
    } else {
      expect(payload.containsKey('project_id'), isFalse);
    }
    expect(payload['id'], log.id);
    expect(payload.containsKey('user_id'), isFalse);
    await service.deleteTimeLog(log.id);
    expect(
        await db.query('sync_outbox',
            where: 'client_mutation_id = ?',
            whereArgs: ['focus_log_${log.id}']),
        isEmpty);
  });

  test('an outbox failure rolls back the local log write', () async {
    final db = await databaseFactory.openDatabase(inMemoryDatabasePath,
        options: OpenDatabaseOptions(singleInstance: false));
    await db.execute(
        'CREATE TABLE time_logs (id TEXT PRIMARY KEY, subject_id TEXT NOT NULL, topic_id TEXT, project_id TEXT, topic_type TEXT NOT NULL, topic_title TEXT NOT NULL, chapter_name TEXT NOT NULL, duration_secs INTEGER NOT NULL, timestamp INTEGER NOT NULL)');
    DatabaseService.instance.setTestDatabase(db);
    addTearDown(() async {
      DatabaseService.instance.setTestDatabase(null);
      await db.close();
    });
    await expectLater(
        DatabaseService.instance.insertLocalTimeLog(oldLog('rolled-back')),
        throwsA(isA<DatabaseException>()));
    expect(await db.query('time_logs'), isEmpty);
  });

  test('clearing focus removes queued uploads without removing other mutations',
      () async {
    final service = DatabaseService.instance;
    final db = await service.database;
    await db.delete('sync_outbox');
    await service.insertLocalTimeLog(oldLog('cleared-log'));
    await service.enqueueOutboxMutation(
        tableName: 'profiles',
        operation: 'UPSERT',
        payload: {'doctor_name': 'Fixture'});
    await service.enqueueOutboxMutation(
        tableName: 'time_logs',
        operation: 'DELETE',
        payload: {'filter_column': 'user_id', 'filter_value': 'fixture'});
    await service.clearAllTimeLogs();
    expect(await db.query('time_logs'), isEmpty);
    final rows = await db.query('sync_outbox');
    expect(
        rows.where((row) =>
            row['table_name'] == 'time_logs' && row['operation'] == 'UPSERT'),
        isEmpty);
    expect(
        rows.where((row) =>
            row['table_name'] == 'time_logs' && row['operation'] == 'DELETE'),
        hasLength(1));
    expect(rows.where((row) => row['table_name'] == 'profiles'), hasLength(1));
    await db.delete('sync_outbox');
  });

  test(
      'an old offline focus log uploads and is discoverable by a later incremental pull',
      () async {
    final db = await DatabaseService.instance.database;
    await db.delete('time_logs');
    await db.delete('sync_outbox');
    final sync = SyncService.instance;
    final deviceId = await sync.getDeviceId();
    final now = DateTime.now().toUtc();
    const uid = '00000000-0000-0000-0000-000000000001';
    final profile = <String, dynamic>{
      ...profileSyncFields(AppState.empty),
      'id': uid,
      'active_device_id': deviceId,
      'updated_at': now.toIso8601String(),
      'total_study_secs': 0,
      'daily_study_secs': 0,
      'weekly_study_secs': 0,
      'monthly_study_secs': 0,
      'last_study_day': '2000-01-01',
      'last_study_month': '2000-01',
    };
    final remote = <String, Map<String, dynamic>>{};
    final timeQueries = <Uri>[];
    final client = SupabaseClient('https://example.invalid', 'fixture-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
      Object result = [];
      if (request.url.path.endsWith('/token')) {
        final claims = base64Url
            .encode(utf8.encode(jsonEncode({
              'sub': uid,
              'exp': now.millisecondsSinceEpoch ~/ 1000 + 3600,
            })))
            .replaceAll('=', '');
        result = {
          'access_token': 'e30.$claims.fixture',
          'token_type': 'bearer',
          'refresh_token': 'fixture-refresh',
          'expires_in': 3600,
          'user': {
            'id': uid,
            'aud': 'authenticated',
            'created_at': now.toIso8601String()
          }
        };
      } else if (request.url.path.endsWith('/profiles')) {
        if (request.method == 'PATCH') {
          profile.addAll(jsonDecode(request.body) as Map<String, dynamic>);
        }
        result = profile;
      } else if (request.url.path.endsWith('/daily_tasks')) {
        result = {
          'tasks_json': [],
          'completed_ids': [],
          'deleted_ids': [],
          'date_history': {},
          'updated_at': now.toIso8601String(),
          'last_active_date':
              DateFormat('yyyy-MM-dd').format(MetricsService.studyDayDate(5))
        };
      } else if (request.url.path.endsWith('/time_logs')) {
        if (request.method == 'GET') {
          timeQueries.add(request.url);
          result = remote.values.toList();
        } else if (request.method == 'POST') {
          final data = jsonDecode(request.body);
          final rows = data is List ? data : [data];
          for (final item in rows) {
            final row = Map<String, dynamic>.from(item as Map);
            remote[row['id'].toString()] = row;
          }
        }
      }
      return http.Response(jsonEncode(result), 200,
          request: request, headers: {'content-type': 'application/json'});
    }));
    AuthService.instance.setTestClient(client);
    NetworkResilienceService.instance.customProbe = () async => true;
    final container = ProviderContainer();
    addTearDown(() async {
      sync.stopRealtimeSync();
      NetworkResilienceService.instance.customProbe = null;
      AuthService.instance.setTestClient(null);
      container.dispose();
      await client.dispose();
    });
    await client.auth.signInWithPassword(
        email: 'fixture@example.invalid', password: 'fixture-password');
    await container.read(tasksHubProvider.future);
    await container.read(dailyTasksProvider.notifier).reload();
    final ref = container.read(tasksHubProvider.notifier).ref;
    expect(await sync.syncFull(ref, forceFull: true), isTrue);
    sync.stopRealtimeSync();
    final prefs = await SharedPreferences.getInstance();
    final cursor = DateTime.now().subtract(const Duration(minutes: 2));
    await prefs.setInt(
        'modulix_last_synced_at_v1', cursor.millisecondsSinceEpoch);
    final log = oldLog('delayed-offline-focus');
    NetworkResilienceService.instance.customProbe = () async => false;
    await container.read(timeLogsProvider.notifier).logTime(log);
    await container.read(timeLogsProvider.notifier).logTime(log);
    expect(await sync.syncFull(ref), isFalse);
    expect(
        (await db.query('sync_outbox',
            where: 'client_mutation_id = ?',
            whereArgs: ['focus_log_${log.id}'])),
        hasLength(1));
    NetworkResilienceService.instance.customProbe = () async => true;
    expect(await sync.syncFull(ref), isTrue);
    final uploaded = remote[log.id]!;
    expect(uploaded['timestamp'], log.timestamp.millisecondsSinceEpoch);
    expect(
        DateTime.parse(uploaded['created_at'] as String)
            .isAfter(cursor.toUtc()),
        isTrue);
    expect(uploaded['user_id'], uid);
    if (const bool.fromEnvironment('PROJECT_FOCUS_CLOUD_ENABLED')) {
      expect(uploaded['project_id'], 'project-fixture');
    }
    expect(remote.keys.where((id) => id == log.id), hasLength(1));
    await db.delete('time_logs', where: 'id = ?', whereArgs: [log.id]);
    await prefs.setInt(
        'modulix_last_synced_at_v1', cursor.millisecondsSinceEpoch);
    timeQueries.clear();
    sync.stopRealtimeSync();
    expect(await sync.syncFull(ref), isTrue);
    expect(timeQueries.any((uri) => uri.query.contains('created_at')), isTrue);
    final restored =
        await db.query('time_logs', where: 'id = ?', whereArgs: [log.id]);
    expect(restored, hasLength(1));
    expect(restored.single['duration_secs'], 70);
    await db.delete('time_logs', where: 'id = ?', whereArgs: [log.id]);
    await db.delete('sync_outbox');
  });
}
