import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_app_state.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:foss_warn/extensions/context.dart';
import 'package:foss_warn/extensions/list.dart';
import 'package:foss_warn/services/warnings.dart';
import 'package:latlong2/latlong.dart';

import '../class/class_alarm_manager.dart';
import '../class/class_bounding_box.dart';
import '../class/class_fpas_place.dart';
import '../class/class_unified_push_handler.dart';
import '../services/alert_api/fpas.dart';
import '../services/api_handler.dart';
import '../services/list_handler.dart';
import '../services/subscription_handler.dart';
import '../widgets/dialogs/error_dialog.dart';
import '../widgets/dialogs/notification_troubleshoot_dialog.dart';
import '../widgets/dialogs/system_information_dialog.dart';

import 'package:foss_warn/logging.dart';

final _log = Logger('app.dev_settings_view');

class DevSettings extends ConsumerStatefulWidget {
  const DevSettings({required this.onShowLogFilePressed, super.key});

  final VoidCallback onShowLogFilePressed;

  @override
  ConsumerState<DevSettings> createState() => _DevSettingsState();
}

class _DevSettingsState extends ConsumerState<DevSettings> {
  final EdgeInsets _settingsTileListPadding = const EdgeInsets.fromLTRB(
    25,
    2,
    25,
    2,
  );
  final TextEditingController maxSizeOfSubscriptionBoundingBox =
      TextEditingController();

  @override
  void dispose() {
    maxSizeOfSubscriptionBoundingBox.dispose();
    super.dispose();
  }

  @override
  void initState() {
    var userPreferences = ref.read(userPreferencesProvider);
    maxSizeOfSubscriptionBoundingBox.text = userPreferences
        .maxSizeOfSubscriptionBoundingBox
        .toString();

    super.initState();
  }

  static const List<(Level, String)> _logLevels = [
    (Level.FINEST, 'trace'),
    (Level.FINE, 'debug'),
    (Level.INFO, 'info'),
    (Level.WARNING, 'warning'),
    (Level.SEVERE, 'error'),
  ];

  Level _selectedLogLevel() {
    final current = AppLogger.minimumLevel;
    return _logLevels.any((entry) => entry.$1 == current)
        ? current
        : Level.FINEST;
  }

  String _levelLabel(Level level) {
    for (final (candidate, label) in _logLevels) {
      if (candidate == level) return label;
    }
    return level.name.toLowerCase();
  }

  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;
    var theme = Theme.of(context);
    var scaffoldMessenger = ScaffoldMessenger.of(context);
    var focusScope = FocusScope.of(context);

    var userPreferences = ref.watch(userPreferencesProvider);
    var userPreferencesService = ref.watch(userPreferencesProvider.notifier);
    var warningService = ref.read(processedAlertsProvider.notifier);

    return Scaffold(
      appBar: AppBar(title: Text(localizations.dev_settings_headline)),
      body: SingleChildScrollView(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        child: Column(
          children: [
            ListTile(
              contentPadding: _settingsTileListPadding,
              title: Text(
                "${localizations.dev_settings_delete_list_of_read_warnings} & \n${localizations.dev_settings_delete_notification_list}",
              ),
              subtitle: Text(
                "${localizations.dev_settings_delete_list_of_read_warnings_text} & \n${localizations.dev_settings_delete_notification_list_text}",
              ),
              onTap: () {
                warningService.resetReadAndNotificationStatusForAllWarnings();

                final snackBar = SnackBar(
                  content: Text(
                    localizations.dev_settings_success,
                    style: const TextStyle(color: Colors.black),
                  ),
                  backgroundColor: Colors.green[100],
                );

                scaffoldMessenger.showSnackBar(snackBar);
              },
            ),
            ListTile(
              contentPadding: _settingsTileListPadding,
              title: Text(localizations.dev_settings_remove_cached_alerts),
              onTap: () {
                warningService.deleteAllAlerts();

                final snackBar = SnackBar(
                  content: Text(
                    localizations.dev_settings_success,
                    style: const TextStyle(color: Colors.black),
                  ),
                  backgroundColor: Colors.green[100],
                );

                scaffoldMessenger.showSnackBar(snackBar);
              },
            ),
            ListTile(
              contentPadding: _settingsTileListPadding,
              title: Text(
                localizations.dev_settings_collect_system_information_title,
              ),
              subtitle: Text(
                localizations.dev_settings_collect_system_information_subtitle,
              ),
              onTap: () {
                _log.fine("collect system information");
                showDialog(
                  context: context,
                  builder: (BuildContext context) =>
                      const SystemInformationDialog(),
                );
                final snackBar = SnackBar(
                  content: Text(
                    localizations
                        .dev_settings_collect_system_information_snackbar,
                    style: const TextStyle(color: Colors.black),
                  ),
                  backgroundColor: Colors.green[100],
                );

                scaffoldMessenger.showSnackBar(snackBar);
              },
            ),
            ListTile(
              contentPadding: _settingsTileListPadding,
              title: Text(localizations.dev_settings_show_error_messages_title),
              subtitle: Text(
                localizations.dev_settings_show_error_messages_subtitle,
              ),
              onTap: () {
                _log.fine("Opening the error dialog");
                showDialog(
                  context: context,
                  builder: (BuildContext context) => const ErrorDialog(),
                );
              },
            ),
            ListTile(
              contentPadding: _settingsTileListPadding,
              title: Text(
                localizations.dev_settings_open_log_file_viewer_title,
              ),
              subtitle: Text(
                localizations.dev_settings_open_log_file_viewer_subtitle,
              ),
              onTap: widget.onShowLogFilePressed,
            ),
            ListTile(
              contentPadding: _settingsTileListPadding,
              title: const Text('Log level'),
              subtitle: Text(
                'Records below this level are discarded. '
                'Current: ${_levelLabel(AppLogger.minimumLevel)}',
              ),
              trailing: DropdownButton<Level>(
                value: _selectedLogLevel(),
                items: [
                  for (final (level, label) in _logLevels)
                    DropdownMenuItem(value: level, child: Text(label)),
                ],
                onChanged: (level) {
                  if (level == null) return;
                  AppLogger.setMinimumLevel(level);
                  unawaited(
                    SharedPreferencesState.instance.setString(
                      AppLogger.logLevelPreferenceKey,
                      levelLabel(level),
                    ),
                  );
                  setState(() {});
                },
              ),
            ),
            ListTile(
              contentPadding: _settingsTileListPadding,
              title: Text(
                localizations.dev_settings_max_size_bounding_box_title,
              ),
              subtitle: Text(
                localizations.dev_settings_max_size_bounding_box_subtitle,
              ),
              trailing: SizedBox(
                width: 100,
                child: TextField(
                  keyboardType: TextInputType.number,
                  inputFormatters: <TextInputFormatter>[
                    FilteringTextInputFormatter.digitsOnly,
                  ],
                  controller: maxSizeOfSubscriptionBoundingBox,
                  onChanged: (value) {
                    if (value != "") {
                      if (double.parse(value) > 1) {
                        setState(() {
                          userPreferencesService
                              .setMaxSizeOfSubscriptionBoundingBox(
                                int.parse(value),
                              );
                        });
                      }
                    }
                  },
                  onTapOutside: (e) {
                    // Check whether the text field is in focus,
                    // because this method is executed every time
                    // you tap somewhere in the settings, even
                    // if the text field is not in focus at all
                    if (focusScope.isFirstFocus) {
                      focusScope.unfocus();
                    }
                  },
                  onEditingComplete: () {
                    focusScope.unfocus();
                  },
                  decoration: const InputDecoration(),
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            ),
            ListTile(
              contentPadding: _settingsTileListPadding,
              title: Text(localizations.dev_settings_subscribe_for_test_alert),
              trailing: Switch(
                value: userPreferences.subscribeForTestAlerts,
                onChanged: (value) async {
                  String testAlertPlaceName = "Test Alerts - Point Nemo";
                  var api = ref.read(alertApiProvider);

                  if (value) {
                    try {
                      await subscribeForArea(
                        // FPAS publishes its test alerts for Point Nemo as
                        // this point has the maximal distance to the next
                        // coast in the world.
                        boundingBox: BoundingBox(
                          minLatLng: const LatLng(-48.8767, -124.3933),
                          maxLatLng: const LatLng(-47.8767, -122.3933),
                        ),
                        selectedPlaceName: testAlertPlaceName,
                        context: context,
                        ref: ref,
                      );
                      userPreferencesService.setSubscribeForTestAlerts(value);
                    } on RegisterAreaError {
                      // do not set the switch to true
                    } on SocketException {
                      // do not set the switch to true
                    } on UnifiedPushRegistrationTimeoutError {
                      // do not se the switch to true
                    } on UnifiedPushRegistrationError {
                      // do not se the switch to true
                    }
                  } else {
                    // remove subscription for Point Nemo
                    var places = ref.read(myPlacesProvider.notifier);
                    ref
                        .read(appStateProvider.notifier)
                        .setReSubscriptionInProgress(true);
                    Place? place = places.places.firstWhereOrNull(
                      (p) => p.name == testAlertPlaceName,
                    );
                    if (place != null) {
                      try {
                        await api.unregisterArea(
                          subscriptionId: place.subscriptionId!,
                        );
                        await places.remove(place);
                        userPreferencesService.setSubscribeForTestAlerts(value);
                      } on UnregisterAreaError {
                        // we currently can not unsubscribe - show a snack bar to inform the
                        // user to check their internet connection
                        final snackBar = SnackBar(
                          content: Text(
                            localizations.delete_place_error,
                            style: TextStyle(
                              color: theme.colorScheme.onErrorContainer,
                            ),
                          ),
                          backgroundColor: theme.colorScheme.errorContainer,
                        );
                        scaffoldMessenger.showSnackBar(snackBar);
                      }
                    } else {
                      // place was manually removed by the user
                      userPreferencesService.setSubscribeForTestAlerts(value);
                    }
                    ref
                        .read(appStateProvider.notifier)
                        .setReSubscriptionInProgress(false);
                  }
                },
              ),
            ),
            ListTile(
              contentPadding: _settingsTileListPadding,
              title: Text(localizations.dev_settings_show_debug_notification),
              trailing: Switch(
                value: userPreferences.showDebugNotification,
                onChanged: (value) async {
                  userPreferencesService.setShowDebugNotification(
                    !userPreferences.showDebugNotification,
                  );
                },
              ),
            ),
            ListTile(
              contentPadding: _settingsTileListPadding,
              title: Text(
                localizations.dev_settings_troubleshoot_notifications,
              ),
              onTap: () {
                showDialog(
                  context: context,
                  builder: (BuildContext context) =>
                      const NotificationTroubleshootDialog(),
                );
              },
            ),
            ListTile(
              contentPadding: _settingsTileListPadding,
              title: Text(localizations.dev_settings_restrict_search_to_cities),
              trailing: Switch(
                value: userPreferences.restrictSearchToCities,
                onChanged: (value) async {
                  userPreferencesService.setRestrictSearchToCities(
                    !userPreferences.restrictSearchToCities,
                  );
                },
              ),
            ),
            ListTile(
              contentPadding: _settingsTileListPadding,
              title: const Text("Cancel background tasks"),
              onTap: () {
                AlarmManager.cancelBackgroundPollingTask();
                AlarmManager.cancelBackgroundLocationTask();
              },
            ),
          ],
        ),
      ),
    );
  }
}
