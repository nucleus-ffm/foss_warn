import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_app_state.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:foss_warn/enums/alert_service.dart';
import 'package:foss_warn/extensions/context.dart';
import 'package:foss_warn/extensions/list.dart';

import '../services/list_handler.dart';
import 'dialogs/error_dialog.dart';
import 'dialogs/invalid_subscription_dialog.dart';

class ConnectionError extends ConsumerWidget {
  const ConnectionError({
    super.key,
    required this.onNotificationSelfCheckPressed,
  });

  final VoidCallback onNotificationSelfCheckPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var localizations = context.localizations;
    var places = ref.watch(myPlacesProvider);
    var appState = ref.watch(appStateProvider);
    var theme = Theme.of(context);

    var userPreferences = ref.watch(userPreferencesProvider);

    if (appState.areWarningsFromCache) {
      return Container(
        padding: const EdgeInsets.only(left: 10, right: 10, bottom: 6, top: 6),
        color: Colors.orange,
        child: Row(
          children: [
            const Icon(Icons.info, color: Colors.white),
            const SizedBox(width: 10),
            Flexible(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Text(
                  localizations.connection_error_no_internet,
                  style: Theme.of(context).textTheme.displaySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (appState.error) {
      // The label must live on the tappable node, otherwise screen readers
      // focus an unlabeled button and the text separately.
      return Semantics(
        container: true,
        label:
            "${localizations.connection_error_app_error}. ${localizations.connection_error_app_error_action}",
        child: InkWell(
          onTap: () => showDialog(
            context: context,
            builder: (BuildContext context) => const ErrorDialog(),
          ),
          child: Container(
            padding: const EdgeInsets.only(
              left: 10,
              right: 10,
              bottom: 6,
              top: 6,
            ),
            color: theme.colorScheme.errorContainer,
            child: Row(
              children: [
                Icon(Icons.error, color: theme.colorScheme.onErrorContainer),
                const SizedBox(width: 10),
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ExcludeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            localizations.connection_error_app_error,
                            style: TextStyle(
                              fontSize: 14,
                              color: theme.colorScheme.onErrorContainer,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            localizations.connection_error_app_error_action,
                            style: TextStyle(
                              fontSize: 14,
                              color: theme.colorScheme.onErrorContainer,
                              fontStyle: FontStyle.italic,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (places.hasExpiredPlaces) {
      return Semantics(
        container: true,
        label:
            "${localizations.connection_error_subscription_expired}. ${localizations.connection_error_subscription_expired_action}",
        child: InkWell(
          onTap: () => showDialog(
            context: context,
            builder: (BuildContext context) =>
                const InvalidSubscriptionDialog(),
          ),
          child: Container(
            padding: const EdgeInsets.only(
              left: 10,
              right: 10,
              bottom: 6,
              top: 6,
            ),
            color: theme.colorScheme.errorContainer,
            child: Row(
              children: [
                Icon(Icons.error, color: theme.colorScheme.onErrorContainer),
                const SizedBox(width: 10),
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ExcludeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            localizations.connection_error_subscription_expired,
                            style: TextStyle(
                              fontSize: 14,
                              color: theme.colorScheme.onErrorContainer,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            localizations
                                .connection_error_subscription_expired_action,
                            style: TextStyle(
                              fontSize: 14,
                              color: theme.colorScheme.onErrorContainer,
                              fontStyle: FontStyle.italic,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (appState.pushNotificationSetupError &&
        (userPreferences.alertService == AlertService.push ||
            userPreferences.alertService == AlertService.pushAndPoll)) {
      return Semantics(
        container: true,
        label:
            "${localizations.connection_error_push_notification_setup_error}. ${localizations.connection_error_push_notification_setup_error_action}",
        child: InkWell(
          onTap: onNotificationSelfCheckPressed,
          child: Container(
            padding: const EdgeInsets.only(
              left: 10,
              right: 10,
              bottom: 6,
              top: 6,
            ),
            color: theme.colorScheme.error,
            child: Row(
              children: [
                Icon(Icons.info, color: theme.colorScheme.onError),
                const SizedBox(width: 10),
                Flexible(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: ExcludeSemantics(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            localizations
                                .connection_error_push_notification_setup_error,
                            style: TextStyle(
                              fontSize: 14,
                              color: theme.colorScheme.onError,
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            localizations
                                .connection_error_push_notification_setup_error_action,
                            style: TextStyle(
                              fontSize: 14,
                              fontStyle: FontStyle.italic,
                              color: theme.colorScheme.onError,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    if (appState.isFirstFetch) {
      return Container(
        padding: const EdgeInsets.only(left: 10, right: 10, bottom: 6, top: 6),
        color: theme.colorScheme.inversePrimary,
        child: Row(
          children: [
            const Icon(Icons.update, color: Colors.green),
            const SizedBox(width: 10),
            Flexible(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Text(
                  localizations.connection_error_first_fetch,
                  style: theme.textTheme.displaySmall,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return const SizedBox();
  }
}
