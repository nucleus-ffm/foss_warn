import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_fpas_place.dart';
import 'package:foss_warn/extensions/context.dart';

import '../map_widget.dart';

class MetaInfoForPlaceDialog extends ConsumerStatefulWidget {
  final Place myPlace;
  const MetaInfoForPlaceDialog({super.key, required this.myPlace});

  @override
  ConsumerState<MetaInfoForPlaceDialog> createState() =>
      _DeletePlaceDialogState();
}

class _DeletePlaceDialogState extends ConsumerState<MetaInfoForPlaceDialog> {
  @override
  Widget build(BuildContext context) {
    var localizations = context.localizations;
    var navigator = Navigator.of(context);
    final MapController mapController = MapController();
    var mediaQuery = MediaQuery.of(context);

    var fpasPlace = widget.myPlace;

    List<Widget> generateMetaInfo(Place place) {
      return [
        SizedBox(
          width: mediaQuery.size.width * 0.7,
          height: 200,
          child: MapWidget(
            smallAttribution: true,
            initialCameraFit: CameraFit.bounds(
              bounds: LatLngBounds.fromPoints(
                fpasPlace.boundingBox.getAsPolygon().points,
              ),
              padding: const EdgeInsets.all(30),
            ),
            mapController: mapController,
            widgets: const [],
            polygonLayers: [...MapWidget.createSubscriptionsBoundingBox(ref)],
            displayAllWarnings: false,
          ),
        ),
        const SizedBox(height: 15),
        Text(
          "${localizations.meta_info_for_place_dialog_bounding_box_max}:\n"
          "\t\t${localizations.meta_info_for_place_dialog_longitude}: "
          "${fpasPlace.boundingBox.maxLatLng.longitude}\n"
          "\t\t${localizations.meta_info_for_place_dialog_latitude}: "
          "${fpasPlace.boundingBox.maxLatLng.latitude}",
        ),
        const SizedBox(height: 15),
        Text(
          "${localizations.meta_info_for_place_dialog_bounding_box_min}:\n"
          "\t\t${localizations.meta_info_for_place_dialog_longitude}: "
          "${fpasPlace.boundingBox.minLatLng.longitude}\n"
          "\t\t${localizations.meta_info_for_place_dialog_latitude}: "
          "${fpasPlace.boundingBox.minLatLng.latitude}",
        ),
        const SizedBox(height: 15),
        SelectableText(
          "${localizations.meta_info_for_place_dialog_subscription_id}:\n"
          "${fpasPlace.subscriptionId}",
        ),
      ];
    }

    final title =
        "${localizations.meta_info_for_place_dialog_headline} ${widget.myPlace.name}";

    return Semantics(
      container: true,
      liveRegion: true,
      label: title,
      child: AlertDialog(
        title: Text(title),
        content: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: generateMetaInfo(widget.myPlace),
        ),
        actions: <Widget>[
          ElevatedButton(
            onPressed: () => navigator.pop(),
            child: Text(localizations.main_dialog_close),
          ),
        ],
      ),
    );
  }
}
