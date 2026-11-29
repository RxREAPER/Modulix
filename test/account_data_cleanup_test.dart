import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:modulix/services/auth_service.dart';
import 'package:modulix/services/database_service.dart';
import 'package:modulix/services/storage_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('data cleanup deletes owner-scoped cloud tasks and local task queues',
      () async {
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    await StorageService.init();
    final db = await DatabaseService.instance.database;
    await db.insert('task_projects', {
      'id': 'cleanup-project',
      'name': 'Fixture',
      'created_at': DateTime.now().toIso8601String(),
    });
    const uid = '00000000-0000-0000-0000-000000000001';
    final requests = <http.Request>[];
    final client = SupabaseClient('https://example.invalid', 'fixture-key',
        authOptions: const AuthClientOptions(autoRefreshToken: false),
        httpClient: MockClient((request) async {
      requests.add(request);
      if (request.url.path.endsWith('/token')) {
        final token = 'e30.${base64Url.encode(utf8.encode(jsonEncode({
                  'sub': uid,
                  'exp': DateTime.now().millisecondsSinceEpoch ~/ 1000 + 3600,
                }))).replaceAll('=', '')}.fixture';
        return http.Response(
            jsonEncode({
              'access_token': token,
              'token_type': 'bearer',
              'refresh_token': 'fixture-refresh',
              'expires_in': 3600,
              'user': {
                'id': uid,
                'aud': 'authenticated',
                'created_at': '2026-11-29T00:00:00Z',
              },
            }),
            200,
            request: request,
            headers: {'content-type': 'application/json'});
      }
      return http.Response(request.url.path.contains('/storage/') ? '[]' : '',
          request.method == 'DELETE' ? 204 : 200,
          request: request,
          headers: {'content-type': 'application/json'});
    }));
    AuthService.instance.setTestClient(client);
    addTearDown(() async {
      AuthService.instance.setTestClient(null);
      await client.dispose();
    });
    await client.auth.signInWithPassword(
        email: 'fixture@example.invalid', password: 'fixture-password');

    expect(await AuthService.instance.purgeRemoteDataAndAccount(), isTrue);
    final taskDeletes = requests.where(
        (r) => r.method == 'DELETE' && r.url.path == '/rest/v1/task_records');
    expect(taskDeletes, hasLength(1));
    expect(taskDeletes.single.url.queryParameters['user_id'], 'eq.$uid');
    expect(await db.query('task_projects'), isEmpty);
    expect(await db.query('task_sync_dirty'), isEmpty);
    expect(AuthService.instance.isAuthenticated, isFalse);
  });
}
