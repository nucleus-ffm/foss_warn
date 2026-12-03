import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_geojson2/flutter_map_geojson2.dart';
import 'package:flutter_map_vector_tiles/flutter_map_vector_tiles.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../class/class_area.dart';
import '../class/class_warn_message.dart';
import '../services/list_handler.dart';

class VectorMapWidget extends StatefulWidget {
  final List<PolygonLayer>? polygonLayers;
  final List<MarkerLayer>? markerLayers;
  final List<Widget>? widgets;
  final MapController mapController;
  final CameraFit initialCameraFit;
  const VectorMapWidget({
    super.key,
    this.polygonLayers,
    this.markerLayers,
    this.widgets,
    required this.mapController,
    required this.initialCameraFit,
  });

  @override
  State<VectorMapWidget> createState() => _VectorMapWidgetState();

  /// create polygon layer for my places alerts
  static List<GeoJsonLayer> createPolygonLayer(
    List<WarnMessage> warnings,
    WidgetRef ref,
  ) {
    List<GeoJsonLayer> result = [];
    for (WarnMessage wm in warnings) {
      result.addAll(Area.createListOfPolygonsForAreas(wm.info.first.area, ref));
    }
    return result;
  }

  static List<GeoJsonLayer> createPolygonsForMapWarning(WidgetRef ref) {
    List<GeoJsonLayer> result = [];
    for (WarnMessage wm in mapWarningsList) {
      result.addAll(Area.createListOfPolygonsForAreas(wm.info.first.area, ref));
    }
    return result;
  }
}

class _VectorMapWidgetState extends State<VectorMapWidget> {
  Style? _style;

  // alternates:
  //   Mapbox - mapbox://styles/mapbox/streets-v12?access_token={key}
  //   Maptiler - https://api.maptiler.com/maps/outdoor/style.json?key={key}
  //   Stadia Maps - https://tiles.stadiamaps.com/styles/outdoors.json?api_key={key}
  Future<Style> _readStyle() => const StyleReader(
    uri: 'https://tileserver.gnome.org/styles/basic-preview/style.json',
    logger: Logger.console(),
  ).read();

  @override
  void initState() {
    super.initState();
    _initStyle();
  }

  Future<void> _initStyle() async {
    try {
      _style = await _readStyle();
    } catch (e, stack) {
      // ignore: avoid_print
      print(e);
      // ignore: avoid_print
      print(stack);
    }
    if (!mounted) return;
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    while (_style == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return FlutterMap(
      mapController: widget.mapController,
      options: MapOptions(
        interactionOptions: const InteractionOptions(
          flags:
              InteractiveFlag.pinchZoom |
              InteractiveFlag.drag |
              InteractiveFlag.flingAnimation |
              InteractiveFlag.doubleTapZoom,
        ),
        initialCameraFit: widget.initialCameraFit,
        //initialZoom: _style?.zoom ?? 10,
        maxZoom: 22,
        //backgroundColor: material.Theme.of(context).canvasColor
      ),
      children: [
        VectorTileLayer(
          tileProviders: _style!.providers,
          theme: _style!.theme,
          sprites: _style!.sprites,
          tileOffset: TileOffset.maplibre,
        ),
        ...widget.polygonLayers ?? [],
        ...widget.markerLayers ?? [],
        ...widget.widgets ?? [],
        SimpleAttributionLayer(
          builder: (context) => Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: 'OpenStreetMap contributors',
                  style: TextStyle(
                    decoration: TextDecoration.underline,
                    decorationColor: DefaultTextStyle.of(
                      context,
                    ).style.color,
                  ),
                  recognizer: TapGestureRecognizer()
                    ..onTap = () => launchUrl(
                      Uri.parse('https://openstreetmap.org/copyright'),
                    ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
