import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:foss_warn/class/class_bounding_box.dart';
import 'package:foss_warn/class/class_fpas_place.dart';
import 'package:foss_warn/class/class_map_camera_fit.dart';
import 'package:latlong2/latlong.dart';
import 'package:material_ui/material_ui.dart';

Place _place({
  required String id,
  required LatLng minLatLng,
  required LatLng maxLatLng,
}) {
  return Place(
    id: id,
    name: id,
    boundingBox: BoundingBox(minLatLng: minLatLng, maxLatLng: maxLatLng),
  );
}

void main() {
  group("MapCameraFit", () {
    test("falls back to Germany without places", () {
      final cameraFit = MapCameraFit.forPlaces([]);

      expect(cameraFit, isA<FitCoordinates>());
      final coordinates = cameraFit as FitCoordinates;
      expect(coordinates.coordinates, MapCameraFit.germanyCoordinates);
      expect(coordinates.padding, MapCameraFit.padding);
    });

    test("fits the smallest box around all places", () {
      final places = [
        _place(
          id: "a",
          minLatLng: const LatLng(48.0, 7.0),
          maxLatLng: const LatLng(50.0, 9.0),
        ),
        _place(
          id: "b",
          minLatLng: const LatLng(52.0, 5.0),
          maxLatLng: const LatLng(54.0, 11.0),
        ),
        _place(
          id: "nested",
          minLatLng: const LatLng(49.0, 6.0),
          maxLatLng: const LatLng(50.0, 8.0),
        ),
      ];

      final cameraFit = MapCameraFit.forPlaces(places);

      expect(cameraFit, isA<FitBounds>());
      final bounds = cameraFit as FitBounds;
      expect(bounds.bounds.southWest, const LatLng(48.0, 5.0));
      expect(bounds.bounds.northEast, const LatLng(54.0, 11.0));
      expect(bounds.padding, const EdgeInsets.all(30));
      expect(bounds.maxZoom, MapCameraFit.maxZoom);
    });

    test("limits the zoom for a single place", () {
      final place = _place(
        id: "single",
        minLatLng: const LatLng(53.5, 9.9),
        maxLatLng: const LatLng(53.6, 10.0),
      );

      final cameraFit = MapCameraFit.forPlaces([place]);

      expect(cameraFit, isA<FitBounds>());
      final bounds = cameraFit as FitBounds;
      expect(bounds.bounds.southWest, const LatLng(53.5, 9.9));
      expect(bounds.bounds.northEast, const LatLng(53.6, 10.0));
      expect(bounds.maxZoom, MapCameraFit.maxZoom);
    });

    test("fits a zero-size bounding box without invalid values", () {
      final place = _place(
        id: "point",
        minLatLng: const LatLng(51.0, 10.0),
        maxLatLng: const LatLng(51.0, 10.0),
      );
      final camera = MapCamera(
        crs: const Epsg3857(),
        center: const LatLng(51.0, 10.0),
        zoom: 5,
        rotation: 0,
        nonRotatedSize: const Size(800, 600),
        maxZoom: 22,
      );

      final fittedCamera = MapCameraFit.forPlaces([place]).fit(camera);

      expect(fittedCamera.zoom, MapCameraFit.maxZoom);
      expect(fittedCamera.center.latitude.isFinite, isTrue);
      expect(fittedCamera.center.longitude.isFinite, isTrue);
    });
  });
}
