import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:foss_warn/services/warnings.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    await SharedPreferencesState.initialize();
  });

  setUp(() async {
    await SharedPreferencesState.instance.clear();
  });

  test('polling triggers a fetch on every tick', () async {
    var fetchCount = 0;
    final container = ProviderContainer(
      overrides: [
        // short interval so the test does not take 5 seconds per tick
        alertPollingIntervalProvider.overrideWithValue(
          const Duration(milliseconds: 20),
        ),
        alertsFutureProvider.overrideWith((ref) async {
          fetchCount++;
        }),
      ],
    );
    addTearDown(container.dispose);

    final sub = container.listen(alertsProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 300));
    sub.close();

    // One fetch happens when the provider is first built, one for the first
    // tick, and one for every later tick. When the polling stream only emits
    // identical values, Riverpod filters those updates and the count stays at
    // two - new places would then not be fetched until the app restarts.
    expect(
      fetchCount,
      greaterThanOrEqualTo(3),
      reason: "every polling tick has to invalidate the alert fetch",
    );
  }, timeout: const Timeout(Duration(seconds: 30)));

  test('polling resumes when the view is shown again', () async {
    var fetchCount = 0;
    final container = ProviderContainer(
      overrides: [
        alertPollingIntervalProvider.overrideWithValue(
          const Duration(milliseconds: 20),
        ),
        alertsFutureProvider.overrideWith((ref) async {
          fetchCount++;
        }),
      ],
    );
    addTearDown(container.dispose);

    // a view is visible and the polling runs
    final sub = container.listen(alertsProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 100));
    sub.close();

    // the view was left (e.g. to add a place), polling is paused
    await Future<void>.delayed(const Duration(milliseconds: 100));

    // the view is shown again, polling has to continue
    final sub2 = container.listen(alertsProvider, (_, _) {});
    await Future<void>.delayed(const Duration(milliseconds: 50));
    final fetchesBeforeResume = fetchCount;
    await Future<void>.delayed(const Duration(milliseconds: 150));
    sub2.close();

    expect(
      fetchCount,
      greaterThan(fetchesBeforeResume),
      reason: "polling has to resume after the view is shown again",
    );
  }, timeout: const Timeout(Duration(seconds: 30)));
}
