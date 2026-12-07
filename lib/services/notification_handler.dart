import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/enums/notification_channel.dart';
import 'package:foss_warn/extensions/list.dart';
import 'package:foss_warn/l10n/app_localizations.dart';
import 'package:foss_warn/services/list_handler.dart';
import 'package:foss_warn/services/localization.dart';
import 'package:foss_warn/services/warnings.dart';

import '../class/class_error_logger.dart';
import '../class/class_notification_service.dart';
import '../class/class_user_preferences.dart';
import '../class/class_warn_message.dart';
import '../enums/notification_message_type.dart';
import 'alert_api/fpas.dart';
import 'api_handler.dart';

/// handles the incoming push notifications
void handleIncomingNotification(String rawPayload, WidgetRef ref) {
  // @TODO(Nucleus): This is not the perfect solution as we can not check for already read alerts or if the alert is just an update. It would be preferable if we could fetch all alerts like we did before. Currently, this results in a "concurrent modification during iteration" error if the app is launched by a notification.

  // Resolve localizations without a BuildContext so the push path also works
  // when no widget is mounted.
  final localizations = platformAppLocalizations;
  var userPreferences = ref.read(userPreferencesProvider);

  if (userPreferences.showDebugNotification) {
    handleDebugNotification(rawPayload, ref, localizations);
  }
  try {
    var payload = jsonDecode(rawPayload) as Map<String, dynamic>;

    NotificationMessageType messageType = NotificationMessageType.fromString(
      payload["type"],
    );

    switch (messageType) {
      case NotificationMessageType.added:
        newAlertNotification(payload, ref);
      case NotificationMessageType.subscribe:
        subscriptionConfirmationNotification(payload, ref, localizations);
      case NotificationMessageType.unsubscribe:
        break; //@TODO (Nucleus): implement
      case NotificationMessageType.update:
        newAlertNotification(payload, ref);
      case NotificationMessageType.unknown:
        break; //@TODO (Nucleus): implement
    }
  } on FormatException catch (e) {
    debugPrint("Payload is not a json: $e");
  }
}

/// displays a notification with the raw message if case debug notifications
/// are enabled in the settings
void handleDebugNotification(
  String payload,
  WidgetRef ref,
  AppLocalizations localizations,
) {
  var userPreferences = ref.read(userPreferencesProvider);

  if (userPreferences.showDebugNotification) {
    NotificationService.showNotification(
      // ensure that the first 10 ids are not used, as there are used for other notifications
      id: Random().nextInt(100) + 10,
      title: localizations.debug_notification_title,
      body: localizations.debug_notification_body(payload),
      payload: "",
      channel: NotificationChannel.debug,
    );
  }
}

Future<void> newAlertNotification(
  Map<String, dynamic> payload,
  WidgetRef ref,
) async {
  var userPreferences = ref.read(userPreferencesProvider);
  String? addedAlertId;

  try {
    addedAlertId = payload["alert_id"];
    if (addedAlertId != null) {
      WarnMessage alert = await ref
          .read(alertApiProvider)
          .getAlertDetail(
            alertId: addedAlertId,
            placeId: "Not used", // @TODO(Nucleus): using a placeholder here mean notifying pushAndPoll users twice
          );
      var places = ref.read(myPlacesProvider);
      var alertsService = ref.read(processedAlertsProvider.notifier);

      // apply the update relations against the alerts we already know, so an
      // update of an alert we notified about uses the quiet update channel
      var knownAlerts = ref.read(processedAlertsProvider).updateEntry(alert);
      var alertToNotify = applyUpdateRelations(knownAlerts)
          .firstWhereOrNull((element) => element == alert);

      await showNotification(
        [?alertToNotify],
        places,
        userPreferences,
        alertsService,
      );
    }
  } on AlertUnavailableError catch (e) {
    debugPrint("Alert is not available anymore: $e");
    ErrorLogger.writeLog(
      "class_unified_push_handler.dart",
      "onMessage",
      "Alert $addedAlertId is not available anymore",
    );
  }
}

/// display a notification with the confirmation of the subscription
void subscriptionConfirmationNotification(
  Map<String, dynamic> payload,
  WidgetRef ref,
  AppLocalizations localizations,
) {
  String confirmationId = payload["confirmation_id"];

  // only show this notification when the user wants to receive debug notifications
  if (ref.read(userPreferencesProvider).showDebugNotification) {
    NotificationService.showNotification(
      id: confirmationId.hashCode,
      title: localizations.subscription_confirmation_title,
      body: localizations.subscription_confirmation_body,
      payload: confirmationId,
      channel: NotificationChannel.other,
    );
  }
}
