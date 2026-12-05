import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:modulix/services/database_service.dart';
import 'package:sqflite/sqflite.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('concurrent database initialization failures reach both callers',
      () async {
    final service = DatabaseService.instance;
    service.setTestDatabase(null);
    final initialization = Completer<Database>();
    service.setTestDatabaseInitializer(() => initialization.future);
    addTearDown(() {
      service.setTestDatabaseInitializer(null);
      service.setTestDatabase(null);
    });
    final first = service.database;
    final second = service.database;
    final observed = Future.wait([
      expectLater(first, throwsA(isA<StateError>())),
      expectLater(second, throwsA(isA<StateError>())),
    ]);
    initialization.completeError(StateError('storage unavailable'));
    await observed;
    await Future<void>.delayed(Duration.zero);
  });
}
