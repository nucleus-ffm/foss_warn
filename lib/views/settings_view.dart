import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_alarm_manager.dart';
import 'package:foss_warn/class/class_app_state.dart';
import 'package:foss_warn/class/class_location_tracker.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:foss_warn/enums/alert_service.dart';
import 'package:foss_warn/services/alert_api/fpas.dart';
import 'package:foss_warn/extensions/context.dart';
import 'package:foss_warn/l10n/app_localizations.dart';

import '../class/class_unified_push_handler.dart';
import '../services/subscription_handler.dart';
import '../services/url_launcher.dart';
import '../widgets/dialogs/choose_theme_dialog.dart';
import '../widgets/dialogs/alert_archive_retention_dialog.dart';

import '../widgets/dialogs/font_size_dialog.dart';
import '../widgets/dialogs/change_unified_push_distributor_dialog.dart';
import '../widgets/dialogs/select_alert_service.dart';
import '../widgets/dialogs/sort_by_dialog.dart';

import 'package:foss_warn/logging.dart';

final _log = Logger('app.settings_view');

class Settings extends ConsumerStatefulWidget {
  const Settings({
    required this.onNotificationSelfCheckPressed,
    required this.onNotificationSettingsPressed,
    required this.onIntroductionPressed,
    required this.onDevSettingsPressed,
    required this.onAlertArchivePressed,
    super.key,
  });

  final VoidCallback onNotificationSelfCheckPressed;
  final VoidCallback onNotificationSettingsPressed;
  final VoidCallback onIntroductionPressed;
  final VoidCallback onDevSettingsPressed;
  final VoidCallback onAlertArchivePressed;

  @override
  ConsumerState<Settings> createState() => _SettingsState();
}

class _SettingsState extends ConsumerState<Settings> {
  final TextEditingController frequencyController = TextEditingController();
  final TextEditingController fpasServerURLController = TextEditingController();
  bool _fpasServerURLError = false;
  final _platform = const MethodChannel("flutter.native/helper");
  String selectedDistributor = "None";

  Future<void> readSelectedDistributor() async {
    var unifiedPushHandler = ref.read(unifiedPushHandlerProvider);
    String? distributor = await unifiedPushHandler.getDistributor();
    selectedDistributor = distributor ?? "None";
    setState(() {});
  }

  @override
  void initState() {
    var userPreferences = ref.read(userPreferencesProvider);

    frequencyController.text = userPreferences.frequencyOfAPICall
        .toInt()
        .toString();
    fpasServerURLController.text = userPreferences.fossPublicAlertServerUrl
        .toString();

    WidgetsBinding.instance.addPostFrameCallback((_) {
      readSelectedDistributor();
    });
    super.initState();
  }

  @override
  void dispose() {
    frequencyController.dispose();
    fpasServerURLController.dispose();
    super.dispose();
  }

  Widget _settingsTag(String message) {
    return Container(
      margin: const EdgeInsets.only(bottom: 1),
      padding: const EdgeInsets.only(left: 5, right: 5),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: Theme.of(context).colorScheme.tertiary,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.new_releases,
            color: Theme.of(context).colorScheme.onTertiary,
          ),
          const SizedBox(width: 5),
          Text(
            message,
            style: TextStyle(
              fontStyle: FontStyle.italic,
              color: Theme.of(context).colorScheme.onTertiary,
            ),
          ),
        ],
      ),
    );
  }

  String _archiveRetentionLabel(AppLocalizations localizations, int months) {
    if (months <= 0) {
      return localizations.alert_archive_retention_unlimited;
    }
    return localizations.alert_archive_retention_months(months);
  }

  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;
    var theme = Theme.of(context);

    const double indentOfCategoriesTitles = 15;
    double trailingTextWidth = MediaQuery.of(context).size.width / 3;

    final Map<int, String> startViewLabels = {
      0: localizations.settings_start_view_all_warnings,
      1: localizations.settings_start_view_only_my_places,
    };

    var userPreferences = ref.watch(userPreferencesProvider);
    var userPreferencesService = ref.read(userPreferencesProvider.notifier);
    var alertApi = ref.read(alertApiProvider);

    return Scaffold(
      appBar: AppBar(title: Text(localizations.settings)),
      body: SingleChildScrollView(
        padding: EdgeInsets.only(
          top: 10,
          bottom: MediaQuery.paddingOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(
                left: indentOfCategoriesTitles,
                top: indentOfCategoriesTitles,
              ),
              child: Text(
                localizations.settings_notification,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
            ),
            ListTile(
              title: Text(localizations.settings_android_notification_settings),
              onTap: () => _openNotificationSettings(),
            ),
            ListTile(
              title: Text(localizations.settings_app_notification_settings),
              onTap: widget.onNotificationSettingsPressed,
            ),
            ListTile(
              title: Text(localizations.settings_select_alert_service_title),
              subtitle: Text(
                localizations.settings_select_alert_service_subtitle,
              ),
              trailing: SizedBox(
                width: trailingTextWidth,
                child: Text(
                  userPreferences.alertService.getLocalizedName(context),
                ),
              ),
              onTap: () {
                showDialog(
                  context: context,
                  builder: (BuildContext context) {
                    return const SelectAlertServiceDialog();
                  },
                );
              },
            ),
            userPreferences.alertService == AlertService.push ||
                    userPreferences.alertService == AlertService.pushAndPoll
                ? Column(
                    children: [
                      ListTile(
                        title: Text(
                          localizations.settings_select_push_service_title,
                        ),
                        subtitle: Text(
                          localizations.settings_select_push_service_subtitle,
                        ),
                        trailing: SizedBox(
                          width: trailingTextWidth,
                          child: Text(selectedDistributor),
                        ),
                        onTap: () async {
                          String? picked = await showDialog(
                            context: context,
                            builder: (BuildContext context) =>
                                const ChangeUnifiedPushDistributorDialog(),
                          );
                          if (picked != null) {
                            selectedDistributor = picked;
                            setState(() {});
                          }
                        },
                      ),
                      ListTile(
                        title: Text(
                          localizations.notification_self_check_title,
                        ),
                        subtitle: Text(
                          localizations.settings_self_check_subtitle,
                        ),
                        onTap: widget.onNotificationSelfCheckPressed,
                      ),
                    ],
                  )
                : const SizedBox(),
            const Divider(height: 50, indent: 15.0, endIndent: 15.0),
            ListTile(
              dense: true,
              visualDensity: VisualDensity.compact,
              title: Text(
                localizations.settings_location_settings,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              trailing: IconButton(
                onPressed: () => launchUrlInBrowser(
                  'https://docs.fosswarn.org/features/location_tracking/',
                ),
                icon: const Icon(Icons.help),
              ),
            ),
            ListTile(
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _settingsTag("Experimental"),
                  Text(localizations.settings_location_tracking_title),
                ],
              ),
              subtitle: Text(localizations.settings_location_tracking_subtitle),
              trailing: Switch(
                value: userPreferences.locationTracking,
                onChanged: (value) async {
                  if (value) {
                    bool result = await LocationTracker.checkLocationPermission(
                      context,
                    );
                    // only update the settings, if the enabling the location tracking
                    // was successful
                    if (result) {
                      userPreferencesService.setLocationTracking(value);
                      if (!context.mounted) return;
                      var locationTracker = ref.read(locationTrackerProvider);
                      locationTracker.init(context);
                      await locationTracker.subscribeForCurrentLocation();
                      await AlarmManager.registerBackgroundLocationTask();
                    }
                  } else {
                    ref
                        .read(appStateProvider.notifier)
                        .setReSubscriptionInProgress(true);
                    userPreferencesService.setLocationTracking(value);
                    var locationTracker = ref.read(locationTrackerProvider);
                    await locationTracker.removeCurrentLocationSubscription();
                    ref
                        .read(appStateProvider.notifier)
                        .setReSubscriptionInProgress(false);
                    AlarmManager.cancelBackgroundLocationTask();
                  }
                },
              ),
            ),
            const Divider(height: 50, indent: 15.0, endIndent: 15.0),
            ListTile(
              dense: true,
              visualDensity: VisualDensity.compact,
              title: Text(
                "FOSS Public Alert Server",
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: theme.colorScheme.primary,
                ),
              ),
              trailing: IconButton(
                onPressed: () => launchUrlInBrowser(
                  'https://docs.fosswarn.org/features/alert_server/',
                ),
                icon: const Icon(Icons.help),
              ),
            ),
            ListTile(
              title: TextField(
                controller: fpasServerURLController,
                decoration: InputDecoration(
                  labelText: localizations
                      .settings_foss_public_alert_server_enter_url_label_text,
                  errorText: _fpasServerURLError
                      ? localizations
                            .settings_foss_public_alert_server_enter_url_error
                      : null,
                ),
                onChanged: (value) {
                  setState(() {
                    _fpasServerURLError = false;
                  });
                },
                onSubmitted: (newUrl) async {
                  try {
                    var serverSettings = await alertApi.fetchServerSettings(
                      overrideUrl: newUrl,
                    );
                    userPreferencesService.setFossPublicAlertServerUrl(
                      serverSettings.url,
                    );
                    userPreferencesService.setFossPublicAlertServerOperator(
                      serverSettings.operator,
                    );
                    userPreferencesService
                        .setFossPublicAlertServerPrivacyNotice(
                          serverSettings.privacyNotice,
                        );
                    userPreferencesService
                        .setFossPublicAlertServerTermsOfService(
                          serverSettings.termsOfService,
                        );
                    if (!context.mounted) return;
                    _fpasServerURLError = false;
                    setState(() {});
                  } catch (e, stackTrace) {
                    _log.warning(
                      "Could not load the server settings",
                      e,
                      stackTrace,
                    );
                    _fpasServerURLError = true;
                    if (!context.mounted) return;
                    setState(() {});
                  }
                  try {
                    // only rotate if the user uses push
                    final usesPush =
                        userPreferences.alertService == AlertService.push ||
                        userPreferences.alertService ==
                            AlertService.pushAndPoll;
                    // only execute if new url is valid
                    if (usesPush && !_fpasServerURLError) {
                      // The server changed, set the vapid key as well
                      // rotate vapid key which also migrate the subscriptions to
                      // the new server
                      await ref
                          .read(unifiedPushHandlerProvider)
                          .rotateVapidKey(context, ref);
                      if (!context.mounted) return;
                      await resubscribeForAllArea(context, ref);
                    }
                  } catch (e, stackTrace) {
                    if (!context.mounted) return;
                    final snackBar = SnackBar(
                      content: Text(
                        localizations.settings_migrate_to_new_server_failed,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.onErrorContainer,
                        ),
                      ),
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .errorContainer,
                    );
                    var scaffoldMessenger = ScaffoldMessenger.of(context);
                    scaffoldMessenger.showSnackBar(snackBar);
                    _log.warning(
                      "Could not migrate the subscriptions to the new server",
                      e,
                      stackTrace,
                    );
                  }
                },
              ),
            ),
            userPreferences.fossPublicAlertServerOperator != ""
                ? ListTile(
                    leading: const Icon(Icons.account_balance),
                    title: Text(
                      localizations.settings_foss_public_alert_server_operator(
                        userPreferences.fossPublicAlertServerOperator,
                      ),
                    ),
                  )
                : const SizedBox(),
            userPreferences.fossPublicAlertServerTermsOfService != ""
                ? ListTile(
                    leading: const Icon(Icons.open_in_new),
                    title: Text(
                      localizations
                          .settings_foss_public_alert_server_terms_of_service,
                    ),
                    onTap: () {
                      launchUrlInBrowser(
                        userPreferences.fossPublicAlertServerTermsOfService,
                      );
                    },
                  )
                : const SizedBox(),
            userPreferences.fossPublicAlertServerPrivacyNotice != ""
                ? ListTile(
                    leading: const Icon(Icons.open_in_new),
                    title: Text(
                      localizations.settings_foss_public_alert_server_privacy,
                    ),
                    onTap: () {
                      launchUrlInBrowser(
                        userPreferences.fossPublicAlertServerPrivacyNotice,
                      );
                    },
                  )
                : const SizedBox(),
            const Divider(height: 50, indent: 15.0, endIndent: 15.0),
            Padding(
              padding: const EdgeInsets.only(left: indentOfCategoriesTitles),
              child: Text(
                localizations.settings_display,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
            ListTile(
              title: Text(localizations.settings_start_view),
              trailing: DropdownButton<int>(
                value: userPreferences.startScreen,
                icon: const Icon(Icons.arrow_downward),
                iconSize: 24,
                elevation: 16,
                style: TextStyle(color: theme.colorScheme.primary),
                underline: Container(
                  height: 2,
                  color: theme.colorScheme.primary,
                ),
                onChanged: (int? newValue) {
                  userPreferencesService.setStartScreen(newValue!);
                },
                items: [0, 1].map<DropdownMenuItem<int>>((value) {
                  return DropdownMenuItem<int>(
                    value: value,
                    child: Text(startViewLabels[value]!),
                  );
                }).toList(),
              ),
            ),
            ListTile(
              title: Text(localizations.settings_show_extended_metadata),
              trailing: Switch(
                value: userPreferences.showExtendedMetadata,
                onChanged: (value) {
                  userPreferencesService.setShowExtendedMetadata(value);
                },
              ),
            ),
            ListTile(
              title: Text(localizations.settings_color_schema),
              onTap: () {
                showDialog(
                  context: context,
                  builder: (BuildContext context) {
                    return const ChooseThemeDialog();
                  },
                );
              },
            ),
            ListTile(
              title: Text(localizations.settings_font_size),
              onTap: () {
                showDialog(
                  context: context,
                  builder: (BuildContext context) {
                    return const FontSizeDialog();
                  },
                );
              },
            ),
            ListTile(
              title: Text(localizations.settings_sorting),
              onTap: () {
                showDialog(
                  context: context,
                  builder: (BuildContext context) {
                    return const SortByDialog();
                  },
                );
              },
            ),
            const Divider(height: 50, indent: 15.0, endIndent: 15.0),
            Padding(
              padding: const EdgeInsets.only(left: indentOfCategoriesTitles),
              child: Text(
                localizations.settings_extended_settings,
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
            ListTile(
              title: Text((localizations.settings_show_welcome_dialog)),
              onTap: widget.onIntroductionPressed,
            ),
            ListTile(
              title: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _settingsTag("Experimental"),
                  Text(localizations.settings_alert_archive_title),
                ],
              ),
              subtitle: Text(localizations.settings_alert_archive_subtitle),
              trailing: Switch(
                value: userPreferences.alertArchive,
                onChanged: (value) {
                  userPreferencesService.setAlertArchive(value);
                },
              ),
            ),
            if (userPreferences.alertArchive) ...[
              ListTile(
                title: Text(
                  localizations.settings_alert_archive_retention_title,
                ),
                subtitle: Text(
                  _archiveRetentionLabel(
                    localizations,
                    userPreferences.alertArchiveRetentionMonths,
                  ),
                ),
                onTap: () {
                  showDialog(
                    context: context,
                    builder: (BuildContext context) {
                      return const AlertArchiveRetentionDialog();
                    },
                  );
                },
              ),
              ListTile(
                title: Text(localizations.settings_alert_archive_open),
                onTap: widget.onAlertArchivePressed,
              ),
            ],
            ListTile(
              title: Text(localizations.settings_dev_settings),
              onTap: widget.onDevSettingsPressed,
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _openNotificationSettings() async {
    try {
      await _platform.invokeMethod("openNotificationSettings");
    } on PlatformException catch (e, stackTrace) {
      _log.warning("Could not open the notification settings", e, stackTrace);
    }
  }
}
