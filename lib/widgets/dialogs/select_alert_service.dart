import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_unified_push_handler.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:foss_warn/enums/alert_service.dart';
import 'package:foss_warn/extensions/context.dart';
import 'package:foss_warn/services/url_launcher.dart';
import 'package:foss_warn/widgets/dialogs/generic_dialog.dart';

import '../../class/class_alarm_manager.dart';
import '../../constants.dart' as constants;
import '../../services/subscription_handler.dart';
import 'selection_list_tile.dart';

class SelectAlertServiceDialog extends ConsumerStatefulWidget {
  const SelectAlertServiceDialog({super.key});

  @override
  ConsumerState<SelectAlertServiceDialog> createState() =>
      _SelectAlertServiceDialogState();
}

class _SelectAlertServiceDialogState
    extends ConsumerState<SelectAlertServiceDialog> {
  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;

    var userPreferences = ref.watch(userPreferencesProvider);

    return RadioGroup<AlertService>(
      groupValue: userPreferences.alertService,
      onChanged: (value) {
        if (value != null) {
          _changeAlertService(value);
        }
      },
      child: Semantics(
        container: true,
        liveRegion: true,
        label:
            "${localizations.alert_service_dialog_title}. ${localizations.alert_service_dialog_notice}",
        child: SimpleDialog(
          title: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  localizations.alert_service_dialog_title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              IconButton(
                onPressed: () => launchUrlInBrowser(
                  'https://docs.fosswarn.org/features/alert_services/',
                ),
                icon: const Icon(Icons.help),
                tooltip: localizations.alert_service_dialog_help_text,
              ),
            ],
          ),
          children: [
            SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(left: 10.0, right: 10.0),
                    child: Text(localizations.alert_service_dialog_notice),
                  ),
                  SelectionListTile<AlertService>(
                    value: AlertService.push,
                    title: Text(
                      localizations.alert_service_push,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: localizations.alert_service_push_description,
                    icon: Icons.speed,
                    selected: userPreferences.alertService == AlertService.push,
                  ),
                  SelectionListTile<AlertService>(
                    value: AlertService.poll,
                    title: Text(
                      localizations.alert_service_poll,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: localizations.alert_service_poll_description,
                    icon: Icons.refresh,
                    selected: userPreferences.alertService == AlertService.poll,
                  ),
                  SelectionListTile<AlertService>(
                    value: AlertService.pushAndPoll,
                    title: Text(
                      localizations.alert_service_push_and_poll,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle:
                        localizations.alert_service_push_and_poll_description,
                    icon: Icons.health_and_safety_rounded,
                    selected:
                        userPreferences.alertService ==
                        AlertService.pushAndPoll,
                  ),
                  SelectionListTile<AlertService>(
                    value: AlertService.nothing,
                    title: Text(
                      localizations.alert_service_nothing,
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: localizations.alert_service_nothing_description,
                    icon: Icons.update_disabled,
                    selected:
                        userPreferences.alertService == AlertService.nothing,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _changeAlertService(AlertService service) async {
    var localizations = context.localizations;
    var navigator = Navigator.of(context);
    var userPreferencesService = ref.read(userPreferencesProvider.notifier);

    // ask for confirmation
    final confirmed =
        await showDialog<bool>(
          context: context,
          builder: (_) => GenericDialog(
            title: localizations.alert_service_dialog_title,
            content: localizations.alert_service_change_removes_places_warning,
            confirmation: true,
          ),
        ) ??
        false;
    if (!confirmed) return;
    if (!mounted) return;

    switch (service) {
      case AlertService.push:
        // for the case that the user started the app without push services enabled
        // we have to setup UnifiedPush now
        var unifiedPushHandler = ref.read(unifiedPushHandlerProvider);
        unifiedPushHandler.setupUnifiedPush(context, ref);
        userPreferencesService.setAlertService(AlertService.push);
        await removeAllPlaces(ref, context);
        navigator.pop();
        AlarmManager.cancelBackgroundPollingTask();
      case AlertService.poll:
        userPreferencesService.setAlertService(AlertService.poll);
        AlarmManager.registerBackgroundPollingTask();
        var unifiedPushHandler = ref.read(unifiedPushHandlerProvider);
        unifiedPushHandler.unregisterDistributor();
        // @TODO(Nucleus): Calling onUnregistered shouldn't be necessary, but it currently is
        unifiedPushHandler.onUnregistered(constants.unifiedPushInstance);
        await removeAllPlaces(ref, context);
        navigator.pop();
      case AlertService.pushAndPoll:
        var unifiedPushHandler = ref.read(unifiedPushHandlerProvider);
        unifiedPushHandler.setupUnifiedPush(context, ref);
        userPreferencesService.setAlertService(AlertService.pushAndPoll);
        await removeAllPlaces(ref, context);
        navigator.pop();
        AlarmManager.registerBackgroundPollingTask();
      case AlertService.nothing:
        userPreferencesService.setAlertService(AlertService.nothing);
        ref.read(unifiedPushHandlerProvider).unregisterDistributor();
        await removeAllPlaces(ref, context);
        navigator.pop();
        AlarmManager.cancelBackgroundPollingTask();
    }
  }
}
