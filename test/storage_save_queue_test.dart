import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/services/storage_service.dart';
import 'package:modulix/services/backend_metrics.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('clear cannot fall back to a previous account legacy app state',
      () async {
    SharedPreferences.setMockInitialValues({
      'flowmd_flutter_app_state':
          jsonEncode(AppState.empty.copyWith(doctorName: 'Legacy').toJson()),
    });
    final storage = await StorageService.init();
    expect(storage.load().doctorName, 'Legacy');
    await storage.save(AppState.empty.copyWith(doctorName: 'Current'));
    await storage.clear();
    expect(storage.load().doctorName, AppState.empty.doctorName);
    expect(
        (await SharedPreferences.getInstance())
            .getString('flowmd_flutter_app_state'),
        isNull);
  });
  test('save bursts settle every caller and persist newest state', () async {
    SharedPreferences.setMockInitialValues({});
    final storage = await StorageService.init();
    BackendMetrics.reset();
    await Future.wait([
      for (var i = 0; i < 50; i++)
        storage.save(AppState.empty.copyWith(doctorName: 'Doctor $i')),
    ]);
    expect(storage.load().doctorName, 'Doctor 49');
    expect(BackendMetrics.snapshot['state_write_count'], lessThan(50));
    await storage.clear();
    expect(storage.load().doctorName, AppState.empty.doctorName);
  });
}
