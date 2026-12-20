import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_alert_archive.dart';
import 'package:foss_warn/class/class_warn_message.dart';
import 'package:foss_warn/extensions/context.dart';
import 'package:foss_warn/utils/responsive_layout.dart';
import 'package:foss_warn/widgets/warning_widget.dart';

import '../services/url_launcher.dart';

/// Loads the current archive contents. The list is re-read whenever the store
/// changes, so new alerts show up while the archive is open.
final alertArchiveProvider = FutureProvider<List<WarnMessage>>((ref) async {
  final store = await ref.watch(alertArchiveStoreProvider.future);
  return store.read();
});

class AlertArchiveView extends ConsumerWidget {
  const AlertArchiveView({
    super.key,
    required this.onAlertPressed,
    required this.onAlertUpdateThreadPressed,
  });

  final void Function(String alertId, String subscriptionId) onAlertPressed;
  final void Function() onAlertUpdateThreadPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var localization = context.localizations;

    final archiveAsync = ref.watch(alertArchiveProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(localization.alert_archive_view_title),
        actions: [
          if (archiveAsync.hasValue)
            IconButton(
              icon: Icon(
                Icons.delete,
                semanticLabel: localization.error_log_button_delete,
              ),
              tooltip: localization.error_log_button_delete,
              onPressed: () async {
                final store = await ref.read(alertArchiveStoreProvider.future);
                await store.delete();
                ref.invalidate(alertArchiveProvider);
              },
            ),
          IconButton(
            onPressed: () => launchUrlInBrowser(
              'https://docs.fosswarn.org/features/alert_archive/',
            ),
            icon: const Icon(Icons.help),
            tooltip: localization.help_tooltip,
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
        child: ResponsiveContent(
          maxWidth: 1600,
          padding: const EdgeInsets.all(8),
          child: Column(
            mainAxisSize: MainAxisSize.max,
            children: [
              Text(localization.alert_archive_view_subtitle),

              // Use .when to handle Loading, Error, and Data states cleanly
              archiveAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, stack) => Text(
                  localization.alert_archive_view_error,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                data: (archiveAlerts) {
                  return Padding(
                    padding: const EdgeInsets.only(top: 15.0),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.all(8.0),
                          child: Divider(),
                        ),
                        if (archiveAlerts.isEmpty) ...[
                          Text(localization.alert_archive_no_alert),
                        ] else
                          ResponsiveMultiColumn(
                            minColumnWidth: 340,
                            maxColumns: 3,
                            children: archiveAlerts
                                .map(
                                  (alert) => WarningWidget(
                                    warnMessage: alert,
                                    isMyPlaceWarning: false,
                                    onAlertPressed: onAlertPressed,
                                    onAlertUpdateThreadPressed:
                                        onAlertUpdateThreadPressed,
                                  ),
                                )
                                .toList(),
                          ),
                      ],
                    ),
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
