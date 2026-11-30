import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/intl.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/providers/daily_tasks_provider.dart';
import 'package:modulix/providers/tasks_hub_provider.dart';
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

  test(
      'provider-triggered sync succeeds and a clean second sync makes no writes',
      () async {
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await StorageService.init();
    final db = await DatabaseService.instance.database;
    await db.delete('time_logs');
    final service = SyncService.instance;
    final deviceId = await service.getDeviceId();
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
      'last_study_day': '2000-01-01', // Must be corrected on first sync.
      'last_study_month': '2000-01',
    };
    final writes = <http.Request>[];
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
          },
        };
      } else if (request.url.path.endsWith('/profiles')) {
        if (request.method == 'PATCH') {
          writes.add(request);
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
              DateFormat('yyyy-MM-dd').format(MetricsService.studyDayDate(5)),
        };
      }
      if (request.method != 'GET' &&
          !request.url.path.endsWith('/token') &&
          !request.url.path.endsWith('/profiles')) {
        writes.add(request);
      }
      return http.Response(jsonEncode(result), 200,
          request: request, headers: {'content-type': 'application/json'});
    }));
    AuthService.instance.setTestClient(client);
    NetworkResilienceService.instance.customProbe = () async => true;
    final container = ProviderContainer();
    addTearDown(() async {
      service.stopRealtimeSync();
      NetworkResilienceService.instance.customProbe = null;
      AuthService.instance.setTestClient(null);
      container.dispose();
      await client.dispose();
    });
    await client.auth.signInWithPassword(
        email: 'fixture@example.invalid', password: 'fixture-password');
    await container.read(tasksHubProvider.future);
    await container.read(dailyTasksProvider.notifier).reload();
    final providerRef = container.read(tasksHubProvider.notifier).ref;
    expect(await service.syncFull(providerRef, forceFull: true), isTrue);
    expect(writes.where((request) => request.url.path.endsWith('/profiles')),
        hasLength(1));
    service.stopRealtimeSync();
    writes.clear();
    expect(await service.syncFull(providerRef, forceFull: true), isTrue);
    expect(writes, isEmpty);
  });
}
