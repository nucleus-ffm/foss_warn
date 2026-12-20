import 'package:material_ui/material_ui.dart';
import 'package:foss_warn/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_app_state.dart';
import 'package:foss_warn/extensions/list.dart';
import 'package:foss_warn/services/list_handler.dart';
import 'package:foss_warn/services/warnings.dart';
import 'package:foss_warn/utils/responsive_layout.dart';
import 'package:foss_warn/widgets/connection_error_widget.dart';
import 'package:foss_warn/widgets/warning_widget.dart';

class WarningsView extends ConsumerWidget {
  const WarningsView({
    required this.onAlertPressed,
    required this.onAlertUpdateThreadPressed,
    required this.onNotificationSelfCheckPressed,
    super.key,
  });

  final void Function(String alertId, String subscriptionId) onAlertPressed;
  final VoidCallback onAlertUpdateThreadPressed;
  final VoidCallback onNotificationSelfCheckPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var places = ref.watch(myPlacesProvider);
    var appState = ref.watch(appStateProvider);

    // the sorted alerts, with the update relations applied: an alert that has
    // a newer version is only listed inside the update thread of that version
    var alerts = ref
        .watch(alertsProvider)
        .where((alert) => !alert.hideWarningBecauseThereIsANewerVersion)
        .toList();

    // Just to detect if we have an error while polling for alerts.
    // We don't actually use the value otherwise.
    var alertsSnapshot = ref.watch(alertsFutureProvider);

    Widget body;
    if (places.isEmpty) {
      body = const _NoPlacesConfigured();
    } else if (alerts.isEmpty) {
      body = const _NoWarnings();
    } else {
      body = SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
        child: ResponsiveContent(
          maxWidth: 1600,
          child: ResponsiveMultiColumn(
            minColumnWidth: 340,
            maxColumns: 3,
            children: [
              for (var place in places) ...[
                for (var warning in alerts.where(
                  (warning) => warning.placeId == place.id,
                )) ...[
                  WarningWidget(
                    warnMessage: warning,
                    isMyPlaceWarning: true,
                    onAlertPressed: onAlertPressed,
                    onAlertUpdateThreadPressed: onAlertUpdateThreadPressed,
                  ),
                ],
              ],
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        if (alertsSnapshot.hasError ||
            places.hasExpiredPlaces ||
            alertsSnapshot.isLoading ||
            appState.pushNotificationSetupError) ...[
          ConnectionError(
            onNotificationSelfCheckPressed: onNotificationSelfCheckPressed,
          ),
        ],
        Expanded(child: body),
      ],
    );
  }
}

class _NoWarnings extends StatelessWidget {
  const _NoWarnings();

  @override
  Widget build(BuildContext context) {
    var localizations = AppLocalizations.of(context)!;
    var theme = Theme.of(context);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ResponsiveContent(
          maxWidth: 720,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                localizations.all_warnings_everything_ok,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 25,
                  fontWeight: FontWeight.bold,
                ),
              ),
              Icon(
                Icons.check_circle_rounded,
                size: 160,
                color: theme.colorScheme.secondary,
              ),
              Text(
                localizations.all_warnings_everything_ok_text,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoPlacesConfigured extends StatelessWidget {
  const _NoPlacesConfigured();

  @override
  Widget build(BuildContext context) {
    var localizations = AppLocalizations.of(context)!;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ResponsiveContent(
          maxWidth: 720,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                localizations.all_warnings_no_places_chosen,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                localizations.my_place_no_place_added_text,
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
