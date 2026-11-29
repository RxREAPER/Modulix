import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:modulix/services/database_service.dart';
import 'package:modulix/services/task_sync_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('projects upload, remote edits apply without echoes and deletes persist',
      () async {
    SharedPreferences.setMockInitialValues({});
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
    final db = await DatabaseService.instance.database;
    final records = <String, Map<String, dynamic>>{};
    final transport = MockClient((request) async {
      if (request.method == 'POST') {
        final record = jsonDecode(request.body) as Map<String, dynamic>;
        records['${record['kind']}/${record['id']}'] = record;
        return http.Response('', 201, request: request);
      }
      final kind = request.url.queryParameters['kind']?.replaceFirst('eq.', '');
      return http.Response(
          jsonEncode(
              records.values.where((row) => row['kind'] == kind).toList()),
          200,
          request: request,
          headers: {'content-type': 'application/json'});
    });
    final client =
        SupabaseClient('http://localhost', 'test-key', httpClient: transport);
    await db.insert('task_projects', {
      'id': 'p',
      'name': 'Local',
      'created_at': DateTime.now().toIso8601String()
    });
    await TaskSyncService.synchronize(client, 'user');
    expect(records['project/p']!['deleted'], false);
    expect(await db.query('task_sync_dirty'), isEmpty);
    final payload =
        Map<String, dynamic>.from(records['project/p']!['payload'] as Map);
    payload['name'] = 'Remote';
    records['project/p']!['payload'] = payload;
    await TaskSyncService.synchronize(client, 'user');
    expect((await db.query('task_projects')).single['name'], 'Remote');
    expect(await db.query('task_sync_dirty'), isEmpty);
    await db.delete('task_projects');
    await TaskSyncService.synchronize(client, 'user');
    expect(records['project/p']!['deleted'], true);
    expect(await db.query('task_projects'), isEmpty);
    await db.insert('task_projects', {
      'id': 'p',
      'name': 'Stale offline copy',
      'created_at': DateTime.now().toIso8601String()
    });
    await TaskSyncService.synchronize(client, 'user');
    expect(records['project/p']!['deleted'], true);
    expect(await db.query('task_projects'), isEmpty);
    await db.insert('task_projects', {
      'id': 'p',
      'name': 'Explicit backup restore',
      'created_at': DateTime.now().toIso8601String()
    });
    await db.rawUpdate(
        'UPDATE task_sync_dirty SET allow_restore = 1 WHERE deleted = 0');
    await TaskSyncService.synchronize(client, 'user');
    expect(records['project/p']!['deleted'], false);
    expect((await db.query('task_projects')).single['name'],
        'Explicit backup restore');
    await client.dispose();
  });
}
