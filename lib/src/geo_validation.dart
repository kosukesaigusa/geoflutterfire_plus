import 'package:cloud_firestore/cloud_firestore.dart';

/// Rejects non-finite or out-of-range geographic coordinates.
void validateGeoPoint(final GeoPoint point, final String name) {
  if (!point.latitude.isFinite ||
      !point.longitude.isFinite ||
      point.latitude < -90 ||
      point.latitude > 90 ||
      point.longitude < -180 ||
      point.longitude > 180) {
    throw ArgumentError.value(point, name, 'Invalid geographic coordinates');
  }
}
