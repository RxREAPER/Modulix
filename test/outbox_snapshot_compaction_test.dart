import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/services/database_service.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;

  test(
      'compacts across pages while preserving edits, owners and DLQ operations',
      () async {
    final db = await openDatabase(inMemoryDatabasePath);
    await db.execute('CREATE TABLE sync_outbox (id TEXT PRIMARY KEY, '
        'table_name TEXT, operation TEXT, payload TEXT, status TEXT, '
        'retry_count INTEGER, created_at INTEGER)');
    DatabaseService.instance.setTestDatabase(db);
    addTearDown(() async {
      DatabaseService.instance.setTestDatabase(null);
      await db.close();
    });
    final batch = db.batch();
    void add(String id, Map<String, dynamic> payload,
        {String table = 'profiles',
        String status = 'pending',
        String operation = 'UPSERT',
        int retry = 0,
        int time = 0}) {
      batch.insert('sync_outbox', {
        'id': id,
        'table_name': table,
        'operation': operation,
        'payload': jsonEncode(payload),
        'status': status,
        'retry_count': retry,
        'created_at': time,
      });
    }

    for (var i = 0; i <= 1000; i++) {
      add(
          'duplicate-$i',
          i.isEven
              ? {'id': 'owner-a', 'doctor_name': 'Doctor', 'updated_at': '$i'}
              : {'updated_at': '$i', 'doctor_name': 'Doctor', 'id': 'owner-a'},
          time: i);
    }
    add('distinct-edit', {'id': 'owner-a', 'doctor_name': 'Edited'}, time: 999);
    add('other-owner', {'id': 'owner-b', 'doctor_name': 'Doctor'});
    add('failed', {'id': 'owner-a', 'doctor_name': 'Doctor'}, status: 'failed');
    add('in-flight', {'id': 'owner-a', 'doctor_name': 'Doctor'},
        status: 'in_flight');
    add('retried', {'id': 'owner-a', 'doctor_name': 'Doctor'}, retry: 1);
    add('delete', {'id': 'owner-a', 'doctor_name': 'Doctor'},
        operation: 'DELETE');
    add('other-table', {'id': 'owner-a', 'doctor_name': 'Doctor'},
        table: 'time_logs');
    add(
        'edition-a',
        {
          'edition_id': 'a',
          'completed_videos': {'v': true}
        },
        table: 'study_editions');
    add(
        'edition-b',
        {
          'edition_id': 'b',
          'completed_videos': {'v': true}
        },
        table: 'study_editions');
    add(
        'daily-a',
        {
          'tasks_json': [
            {'id': 'a'},
            {'id': 'b'}
          ]
        },
        table: 'daily_tasks');
    add(
        'daily-reordered',
        {
          'tasks_json': [
            {'id': 'b'},
            {'id': 'a'}
          ]
        },
        table: 'daily_tasks');
    batch.insert('sync_outbox', {
      'id': 'malformed',
      'table_name': 'profiles',
      'operation': 'UPSERT',
      'status': 'pending',
      'retry_count': 0,
      'created_at': 0,
      'payload': 'invalid-json'
    });
    await batch.commit(noResult: true);
    expect(await DatabaseService.instance.compactDuplicatePendingSnapshots(),
        1000);
    final remaining =
        (await db.query('sync_outbox')).map((row) => row['id']).toSet();
    expect(remaining, {
      'duplicate-1000',
      'distinct-edit',
      'other-owner',
      'failed',
      'in-flight',
      'retried',
      'delete',
      'other-table',
      'edition-a',
      'edition-b',
      'daily-a',
      'daily-reordered',
      'malformed',
    });
    expect(
        await DatabaseService.instance.compactDuplicatePendingSnapshots(), 0);
  });
}
