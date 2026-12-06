import 'package:cloud_firestore/cloud_firestore.dart';

import 'geo_validation.dart';

/// A latitude/longitude rectangle, including its boundary.
///
/// A west longitude greater than the east longitude crosses the antimeridian.
class GeoBounds {
  /// Creates a rectangle from its southwest and northeast corners.
  GeoBounds({required this.southwest, required this.northeast}) {
    validateGeoPoint(southwest, 'southwest');
    validateGeoPoint(northeast, 'northeast');
    if (southwest.latitude > northeast.latitude) {
      throw ArgumentError('Invalid geographic bounds');
    }
  }

  /// The southern and western edges.
  final GeoPoint southwest;

  /// The northern and eastern edges.
  final GeoPoint northeast;

  /// Whether [point] is inside the rectangle or on its boundary.
  bool contains(final GeoPoint point) {
    validateGeoPoint(point, 'point');
    if (point.latitude < southwest.latitude ||
        point.latitude > northeast.latitude) {
      return false;
    }
    final west = southwest.longitude;
    final east = northeast.longitude;
    bool containsLongitude(final double longitude) => west <= east
        ? longitude >= west && longitude <= east
        : longitude >= west || longitude <= east;

    return containsLongitude(point.longitude) ||
        (point.longitude == 180 && containsLongitude(-180)) ||
        (point.longitude == -180 && containsLongitude(180));
  }
}
