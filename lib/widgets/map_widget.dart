import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_geojson2/flutter_map_geojson2.dart';
import 'package:flutter_map_vector_tiles/flutter_map_vector_tiles.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:foss_warn/class/class_error_logger.dart';
import 'package:foss_warn/class/class_location_tracker.dart';
import 'package:foss_warn/class/class_user_preferences.dart';
import 'package:foss_warn/constants.dart' as constants;
import 'package:foss_warn/extensions/context.dart';
import 'package:foss_warn/widgets/map_alert_sheet.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../class/class_area.dart';
import '../class/class_fpas_place.dart';
import '../class/class_warn_message.dart';
import '../services/alert_api/fpas.dart';
import '../services/list_handler.dart';

class MapWidget extends ConsumerStatefulWidget {
  final List<PolygonLayer>? polygonLayers;
  final List<GeoJsonLayer>? geoJsonLayers;
  final List<MarkerLayer>? markerLayers;
  final List<TileLayer>? tileLayers;
  final List<Widget>? widgets;
  final MapController mapController;
  final CameraFit initialCameraFit;
  final bool displayAllWarnings;
  final bool smallAttribution;
  final bool displayCurrentLocation;

  const MapWidget({
    super.key,
    this.polygonLayers,
    this.geoJsonLayers,
    this.markerLayers,
    this.widgets,
    this.tileLayers,
    required this.mapController,
    required this.initialCameraFit,
    this.smallAttribution = false,
    this.displayAllWarnings = false,
    this.displayCurrentLocation = false,
  });

  /// create polygon layer for my places alerts
  static List<GeoJsonLayer> createPolygonLayer(
    List<WarnMessage> warnings,
    WidgetRef ref,
  ) {
    List<GeoJsonLayer> result = [];
    for (var warning in warnings) {
      result.addAll(
        Area.createListOfPolygonsForAreas(warning.info.first.area, ref),
      );
    }
    return result;
  }

  /// create a polygon layer with all subscriptions bounding boxes as polygons
  /// This allows users to easy check which areas they have subscribed for
  static List<PolygonLayer> createSubscriptionsBoundingBox(WidgetRef ref) {
    var subscriptions = ref.read(myPlacesProvider);
    List<Polygon> polygons = [];

    if (subscriptions.isEmpty) {
      return [];
    }

    for (Place p in subscriptions) {
      polygons.add(p.boundingBox.getAsPolygon());
    }

    return [PolygonLayer(polygonCulling: true, polygons: polygons)];
  }

  @override
  ConsumerState<MapWidget> createState() => _MapWidgetState();
}

class _MapWidgetState extends ConsumerState<MapWidget> {
  Style? _style;
  bool styleRequested = false;
  MarkerLayer? currentLocationMakerLayer;
  bool locationLookupInProgress = false;

  /// Fetch the map style for the all alerts map
  Future<void> _initMapStyle(FPASApi alertAPI) async {
    try {
      _style = await alertAPI.getMapStyle();
    } catch (e) {
      debugPrint(
        "[map_widget.dart] Error while loading map style ${e.toString()}",
      );
      ErrorLogger.writeLog("map_widget.dart", "initMapStyle", e.toString());
    }
    if (!mounted) return;
    setState(() {});
  }

  /// Action that run when the users presses somewhere on the map. If the
  /// displayAllAlerts mode is enable, this fetches all alerts and display a
  /// modalBottomSheet with the alert information
  Future<void> _onMapTapped(TapPosition tagPosition, LatLng latLng) async {
    if (widget.displayAllWarnings) {
      await showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        builder: (_) => MapAlertSheet(latLng, ref),
      );
    }
  }

  /// fetch the current position and if available build markerLayer with it
  Future<void> _buildPositionMarkerLayer() async {
    setState(() {
      locationLookupInProgress = true;
    });
    var locationTracker = ref.read(locationTrackerProvider);
    await LocationTracker.checkLocationPermission(context);
    Position? pos = await locationTracker.determinePosition(exactPositon: true);
    if (pos != null) {
      LatLng currentLocation = LatLng(pos.latitude, pos.longitude);
      currentLocationMakerLayer = MarkerLayer(
        markers: [
          Marker(
            point: currentLocation,
            child: const Icon(Icons.circle, color: Colors.blueAccent),
          ),
        ],
      );
    }
    if (!mounted) return;
    setState(() {
      locationLookupInProgress = false;
    });
  }

  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    var userPreferences = ref.watch(userPreferencesProvider);
    var localizations = context.localizations;

    // load the map style in case we need it and we don't have it already
    if (widget.displayAllWarnings && _style == null && !styleRequested) {
      _initMapStyle(ref.read(alertApiProvider));
      // to avoid requesting the style multiple times
      styleRequested = true;
    }

    return FlutterMap(
      mapController: widget.mapController,
      options: MapOptions(
        initialCameraFit: widget.initialCameraFit,
        interactionOptions: const InteractionOptions(
          flags: InteractiveFlag.all & ~InteractiveFlag.rotate,
        ),
        onLongPress: (tagPosition, latLng) => _onMapTapped(tagPosition, latLng),
      ),

      children: [
        TileLayer(
          urlTemplate: UserPreferences.osmTileServerURL,
          userAgentPackageName: constants.httpUserAgent,
          tileProvider: NetworkTileProvider(
            cachingProvider: BuiltInMapCachingProvider.getOrCreateInstance(
              maxCacheSize: 1_000_000_000, // 1 GB is the default
            ),
          ),
          tileBuilder:
              (BuildContext context, Widget tileWidget, TileImage tile) {
                // there is not build in dark mode with the tiles form osm.org therefore we
                // have to manipulate the incoming tiles with some color magic
                return userPreferences.selectedThemeMode == ThemeMode.dark ||
                        (userPreferences.selectedThemeMode ==
                                ThemeMode.system &&
                            MediaQuery.of(context).platformBrightness ==
                                Brightness.dark)
                    ? ColorFiltered(
                        colorFilter: UserPreferences.mapDarkMode,
                        child: tileWidget,
                      )
                    : ColorFiltered(
                        colorFilter: UserPreferences.mapLightMode,
                        child: tileWidget,
                      );
              },
        ),
        widget.displayAllWarnings
            ? _style != null
                  ? VectorTileLayer(
                      tileProviders: _style!.providers,
                      theme: _style!.theme,
                      sprites: _style!.sprites,
                      tileOffset: TileOffset.maplibre,
                    )
                  : const SizedBox()
            : const SizedBox(),
        ...?widget.geoJsonLayers,
        ...widget.polygonLayers ?? [],
        ...widget.markerLayers ?? [],
        ...widget.widgets ?? [],
        currentLocationMakerLayer ?? const SizedBox(),
        // allow to hide the attribution text for widgets
        widget.smallAttribution
            ? SimpleAttributionLayer(
                builder: (context) => Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'OSM',
                        style: TextStyle(
                          decoration: TextDecoration.underline,
                          decorationColor: DefaultTextStyle.of(context)
                              .style
                              .color,
                        ),
                        recognizer: TapGestureRecognizer()
                          ..onTap = () => launchUrl(
                            Uri.parse('https://openstreetmap.org/copyright'),
                          ),
                      ),
                    ],
                  ),
                ),
              )
            : SafeArea(
                child: SimpleAttributionLayer(
                  builder: (context) => Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'OpenStreetMap contributors',
                          style: TextStyle(
                            decoration: TextDecoration.underline,
                            decorationColor: DefaultTextStyle.of(context)
                                .style
                                .color,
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
              ),
        widget.displayCurrentLocation
            ? Positioned(
                bottom: 35,
                right: 10,
                child: FloatingActionButton(
                  tooltip:
                      localizations.map_view_current_location_button_tooltip,
                  onPressed: () {
                    if (!locationLookupInProgress) {
                      _buildPositionMarkerLayer();
                    }
                  },
                  child: locationLookupInProgress
                      ? const CircularProgressIndicator()
                      : const Icon(Icons.gps_fixed),
                ),
              )
            : const SizedBox(),
      ],
    );
  }
}
