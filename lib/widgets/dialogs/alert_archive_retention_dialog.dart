import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:foss_warn/extensions/context.dart';

/// Lets the user choose how long alerts stay in the archive.
class AlertArchiveRetentionDialog extends ConsumerStatefulWidget {
  const AlertArchiveRetentionDialog({super.key});

  @override
  ConsumerState<AlertArchiveRetentionDialog> createState() =>
      _AlertArchiveRetentionDialogState();
}

class _AlertArchiveRetentionDialogState
    extends ConsumerState<AlertArchiveRetentionDialog> {
  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;
    var theme = Theme.of(context);
    var navigator = Navigator.of(context);

    var userPreferences = ref.watch(userPreferencesProvider);
    var userPreferencesService = ref.read(userPreferencesProvider.notifier);

    // The values offered in the settings. 0 means "keep everything".
    const List<int> retentionOptions = [3, 6, 12, 0];

    String labelFor(int months) {
      switch (months) {
        case 0:
          return localizations.alert_archive_retention_unlimited;
        case 3:
          return localizations.alert_archive_retention_months(3);
        case 6:
          return localizations.alert_archive_retention_months(6);
        case 12:
          return localizations.alert_archive_retention_months(12);
        default:
          return localizations.alert_archive_retention_months(months);
      }
    }

    return Semantics(
      container: true,
      liveRegion: true,
      label: localizations.alert_archive_retention_title,
      child: SimpleDialog(
        title: Text(localizations.alert_archive_retention_title),
        children: [
          for (final months in retentionOptions)
            ListTile(
              title: Text(labelFor(months)),
              leading: const Padding(
                padding: EdgeInsets.all(8.0),
                child: Icon(Icons.calendar_today_outlined),
              ),
              selectedColor: theme.colorScheme.primary,
              selected: userPreferences.alertArchiveRetentionMonths == months,
              onTap: () {
                userPreferencesService.setAlertArchiveRetentionMonths(months);
                navigator.pop();
              },
            ),
        ],
      ),
    );
  }
}
