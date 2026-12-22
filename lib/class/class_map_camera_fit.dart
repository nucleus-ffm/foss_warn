import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

import 'class_fpas_place.dart';

/// Calculates camera positions for maps that show the user's places.
class MapCameraFit {
  MapCameraFit._();

  /// Space between the fitted places and the map edges.
  static const EdgeInsets padding = EdgeInsets.all(30);

  /// Prevents zooming in too far when only one small place is subscribed.
  static const double maxZoom = 12;

  /// Rough outline of Germany, shown while no place is subscribed.
  static const List<LatLng> germanyCoordinates = [
    LatLng(52.815, 7.009),
    LatLng(53.264, 14.326),
    LatLng(48.236, 12.964),
    LatLng(48.704, 7.932),
    LatLng(51.096, 6.746),
  ];

  /// Fits the smallest bounding box that contains all [places] into the map.
  ///
  /// Falls back to [germanyCoordinates] when [places] is empty.
  static CameraFit forPlaces(List<Place> places) {
    if (places.isEmpty) {
      return const CameraFit.coordinates(
        coordinates: germanyCoordinates,
        padding: padding,
      );
    }

    final points = <LatLng>[
      for (final place in places) ...[
        place.boundingBox.minLatLng,
        place.boundingBox.maxLatLng,
      ],
    ];

    return CameraFit.bounds(
      bounds: LatLngBounds.fromPoints(points),
      padding: padding,
      maxZoom: maxZoom,
    );
  }
}
