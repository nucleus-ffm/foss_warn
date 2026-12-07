import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/extensions/context.dart';

import '../../class/class_unified_push_handler.dart';
import '../../services/subscription_handler.dart';

import 'package:foss_warn/l10n/app_localizations.dart';

import '../../services/url_launcher.dart';
import 'loading_screen.dart';
import 'selection_list_tile.dart';

typedef _DistributorData = ({
  List<Map<String, String>> distributors,
  String? current,
});

class ChangeUnifiedPushDistributorDialog extends ConsumerStatefulWidget {
  const ChangeUnifiedPushDistributorDialog({super.key});

  @override
  ConsumerState<ChangeUnifiedPushDistributorDialog> createState() =>
      _ChangeUnifiedPushDistributorDialogState();
}

class _ChangeUnifiedPushDistributorDialogState
    extends ConsumerState<ChangeUnifiedPushDistributorDialog> {
  /// handle the onTap call for every distributorListTile
  /// changes the distributor
  Future<void> onDistributorTapped(Map<String, String> d) async {
    var localizations = context.localizations;
    LoadingScreen.instance().show(
      context: context,
      text: localizations
          .change_unified_push_distributor_dialog_loading_screen_change_distributor,
    );
    // register distributor if one is selected, otherwise do nothing
    if (d["distributor"] != null) {
      UnifiedPushHandler unifiedPushHandler = ref.watch(
        unifiedPushHandlerProvider,
      );

      try {
        await unifiedPushHandler.changeDistributor(d["distributor"]!, ref);
      } on UnifiedPushRegistrationTimeoutError {
        if (!mounted) {
          return;
        }
        LoadingScreen.instance().showResult(
          text: localizations
              .change_unified_push_distributor_dialog_loading_screen_timeout_error,
        );
        debugPrint(
          "[changeUnifiedPushDistributor] UnifiedPush registration failed",
        );

        Navigator.pop(context);
        return;
      }
    }

    if (!mounted) {
      return;
    }

    // resubscribe for all subscription
    await resubscribeForAllArea(context, ref);

    if (!mounted) {
      return;
    }
    Navigator.pop(context, d["distributor"]);
  }

  Future<_DistributorData> _loadDistributors(
    UnifiedPushHandler unifiedPushHandler,
  ) async {
    final distributors = await unifiedPushHandler.getListOfDistributors();
    final current = await unifiedPushHandler.getDistributor();
    return (distributors: distributors, current: current);
  }

  /// build the selection ListTiles
  Widget buildSelection(_DistributorData data, AppLocalizations localizations) {
    final distributors = data.distributors;
    final current = data.current;

    final body = distributors.isNotEmpty
        ? localizations.change_unified_push_distributor_dialog_body
        : localizations
              .change_unified_push_distributor_dialog_body_no_distributor_found;

    return Semantics(
      container: true,
      liveRegion: true,
      label:
          "${localizations.change_unified_push_distributor_dialog_title}. "
          "$body",
      child: SimpleDialog(
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Expanded(
              child: Text(
                localizations.change_unified_push_distributor_dialog_title,
              ),
            ),
            IconButton(
              onPressed: () => launchUrlInBrowser(
                'https://docs.fosswarn.org/features/push_services/#select-your-push-service',
              ),
              icon: const Icon(Icons.help),
              tooltip: localizations.alert_service_dialog_help_text,
            ),
          ],
        ),
        children: [
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: Text(
                  localizations.change_unified_push_distributor_dialog_body,
                ),
              ),
              if (distributors.isNotEmpty)
                RadioGroup<String>(
                  groupValue: current,
                  onChanged: (value) {
                    if (value == null) return;

                    final distributor = distributors.firstWhere(
                      (d) => d["distributor"] == value,
                      orElse: () => <String, String>{},
                    );
                    if (distributor.isNotEmpty) {
                      onDistributorTapped(distributor);
                    }
                  },
                  child: Column(
                    children: [
                      for (final d in distributors)
                        SelectionListTile<String>(
                          value: d["distributor"] ?? "",
                          title: Text("${d["name"]} (${d["distributor"]})"),
                          icon: Icons.public,
                          selected: d["distributor"] == current,
                        ),
                    ],
                  ),
                )
              else
                Text(
                  localizations
                      .change_unified_push_distributor_dialog_body_no_distributor_found,
                ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;
    var unifiedPushHandler = ref.read(unifiedPushHandlerProvider);

    return FutureBuilder<_DistributorData>(
      future: _loadDistributors(unifiedPushHandler),
      builder:
          (BuildContext context, AsyncSnapshot<_DistributorData> snapshot) {
            if (!snapshot.hasData) {
              return const CircularProgressIndicator();
            } else {
              return buildSelection(snapshot.data!, localizations);
            }
          },
    );
  }
}
