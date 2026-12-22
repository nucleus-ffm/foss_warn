import 'package:flutter_test/flutter_test.dart';
import 'package:foss_warn/views/notification_selfcheck_view.dart';

List<SelfCheckTask> tasks({
  SelfCheckState notificationPermission = SelfCheckState.passed,
  SelfCheckState distributors = SelfCheckState.passed,
  SelfCheckState selectedDistributor = SelfCheckState.passed,
  SelfCheckState endpoint = SelfCheckState.passed,
  SelfCheckState server = SelfCheckState.passed,
  SelfCheckState subscription = SelfCheckState.passed,
  SelfCheckState notification = SelfCheckState.passed,
  SelfCheckState exactAlarmPermission = SelfCheckState.passed,
  bool hasDisabledChannels = false,
}) {
  return failedSelfCheckTasks(
    notificationPermission: notificationPermission,
    distributors: distributors,
    selectedDistributor: selectedDistributor,
    endpoint: endpoint,
    server: server,
    subscription: subscription,
    notification: notification,
    exactAlarmPermission: exactAlarmPermission,
    hasDisabledChannels: hasDisabledChannels,
  );
}

void main() {
  test('nothing failed means nothing to refresh', () {
    expect(tasks(), isEmpty);
  });

  test('returns all failed checks in refresh order', () {
    expect(
      tasks(
        notificationPermission: SelfCheckState.notPassed,
        hasDisabledChannels: true,
        distributors: SelfCheckState.notPassed,
        selectedDistributor: SelfCheckState.notPassed,
        endpoint: SelfCheckState.notPassed,
        server: SelfCheckState.notPassed,
        subscription: SelfCheckState.notPassed,
        notification: SelfCheckState.notPassed,
        exactAlarmPermission: SelfCheckState.notPassed,
      ),
      [
        SelfCheckTask.notificationPermission,
        SelfCheckTask.notificationChannels,
        SelfCheckTask.distributors,
        SelfCheckTask.selectedDistributor,
        SelfCheckTask.endpoint,
        SelfCheckTask.server,
        SelfCheckTask.subscription,
        SelfCheckTask.exactAlarmPermission,
      ],
    );
  });

  test('actionSuggested is not treated as a failure', () {
    expect(tasks(server: SelfCheckState.actionSuggested), isEmpty);
  });

  test('a failed notification check re-runs the subscription test', () {
    expect(tasks(notification: SelfCheckState.notPassed), [
      SelfCheckTask.subscription,
    ]);
  });

  test('refreshing the endpoint also refreshes an unknown server result', () {
    expect(
      tasks(endpoint: SelfCheckState.notPassed, server: SelfCheckState.unknown),
      [SelfCheckTask.endpoint, SelfCheckTask.server],
    );
  });

  test('an unknown server result alone is not refreshed', () {
    expect(tasks(server: SelfCheckState.unknown), isEmpty);
  });
}
