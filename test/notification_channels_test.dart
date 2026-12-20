import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foss_warn/class/class_notification_service.dart';

void main() {
  test('filters individually disabled notification channels', () {
    final channels = [
      const AndroidNotificationChannel(
        "disabled",
        "Disabled",
        importance: Importance.none,
      ),
      const AndroidNotificationChannel(
        "enabled",
        "Enabled",
        importance: Importance.high,
      ),
      const AndroidNotificationChannel(
        "low",
        "Low",
        importance: Importance.low,
      ),
    ];

    final disabled = NotificationService.filterDisabledNotificationChannels(
      channels,
    );

    expect(disabled.map((channel) => channel.id), ["disabled"]);
  });

  test('returns no disabled channels for an empty list', () {
    expect(NotificationService.filterDisabledNotificationChannels([]), isEmpty);
  });
}
