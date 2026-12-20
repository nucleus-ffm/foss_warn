import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_fpas_place.dart';
import 'package:foss_warn/extensions/context.dart';
import 'package:foss_warn/services/warnings.dart';

import 'dialogs/delete_place_dialog.dart';
import 'dialogs/meta_info_for_place_dialog.dart';

class MyPlaceWidget extends ConsumerWidget {
  const MyPlaceWidget({
    required this.place,
    required this.onPressed,
    super.key,
  });

  final Place place;
  final void Function(String placeSubscriptionId) onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    var theme = Theme.of(context);
    var localizations = context.localizations;

    // the alerts this place shows when it is opened: superseded alerts are
    // only listed inside the update thread of their newer version
    var warnings = ref
        .watch(alertsProvider)
        .where(
          (alert) =>
              alert.placeId == place.id &&
              !alert.hideWarningBecauseThereIsANewerVersion,
        )
        .toList();

    Widget buildStatusButton() {
      // check the number of warnings and display check or warning
      if (warnings.isEmpty) {
        return TextButton(
          style: TextButton.styleFrom(
            backgroundColor: theme.colorScheme.secondary,
            foregroundColor: theme.colorScheme.onSecondary,
            shape: const CircleBorder(),
            padding: const EdgeInsets.all(15),
          ),
          onPressed: () {},
          child: Icon(Icons.check, color: theme.colorScheme.onSecondary),
        );
      }

      if (warnings.every((warning) => warning.read)) {
        return TextButton(
          style: TextButton.styleFrom(
            backgroundColor: Colors.grey,
            shape: const CircleBorder(),
            padding: const EdgeInsets.all(15),
          ),
          onPressed: () => onPressed(place.id),
          child: const Icon(Icons.mark_chat_read, color: Colors.white),
        );
      }

      return TextButton(
        style: TextButton.styleFrom(
          backgroundColor: Colors.red,
          shape: const CircleBorder(),
          padding: const EdgeInsets.all(15),
        ),
        onPressed: () => onPressed(place.id),
        child: const Icon(Icons.warning, color: Colors.white),
      );
    }

    return Card(
      color: place.isExpired
          ? theme.colorScheme.outlineVariant
          : theme.cardColor,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onLongPress: () {
          debugPrint("DeletePlaceDialog opened");
          showDialog(
            context: context,
            builder: (BuildContext context) {
              return DeletePlaceDialog(myPlace: place);
            },
          );
        },
        onTap: warnings.isNotEmpty ? () => onPressed(place.id) : null,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              IconButton(
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (BuildContext context) {
                      return MetaInfoForPlaceDialog(myPlace: place);
                    },
                  );
                },
                icon: const Icon(Icons.location_city),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      place.isForCurrentLocation != null &&
                              place.isForCurrentLocation!
                          ? localizations.location_tracking_place_name
                          : place.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      localizations.my_place_warnings_count(warnings.length),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              buildStatusButton(),
            ],
          ),
        ),
      ),
    );
  }
}
