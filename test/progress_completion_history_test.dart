import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import 'package:modulix/models/app_state.dart';
import 'package:modulix/providers/app_state_provider.dart';
import 'package:modulix/services/metrics_service.dart';
import 'package:modulix/services/storage_service.dart';

class _App extends AppStateNotifier {
  final AppState initial;
  _App(this.initial);
  @override
  Future<AppState> build() async => initial;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  sqfliteFfiInit();
  databaseFactory = databaseFactoryFfi;
  test('undoing an older video completion adjusts its original study day',
      () async {
    SharedPreferences.setMockInitialValues({});
    await StorageService.init();
    final now = DateTime.now();
    final old = now.subtract(const Duration(days: 2));
    final oldKey = MetricsService.todayKey(5, old);
    final todayKey = MetricsService.todayKey(5, now);
    final app = AppState(editions: {
      'marrow_8': EditionState(
          completedVideos: {'v': old.toIso8601String()},
          dailyHistory: {oldKey: 1, todayKey: 2})
    });
    final container = ProviderContainer(
        overrides: [appStateProvider.overrideWith(() => _App(app))]);
    addTearDown(container.dispose);
    await container.read(appStateProvider.future);
    await container.read(appStateProvider.notifier).markVideoIncomplete('v');
    final result = container.read(appStateProvider).valueOrNull!.currentEdition;
    expect(result.completedVideos.containsKey('v'), isFalse);
    expect(result.dailyHistory[oldKey], isNull);
    expect(result.dailyHistory[todayKey], 2);
  });
}
