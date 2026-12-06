import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';

import 'geo_bounds.dart';
import 'geo_validation.dart';
import 'math.dart' show earthMeanRadiusInKm;

const _base32 = '0123456789bcdefghjkmnpqrstuvwxyz';
const _maximumBits = 45; // GeoFirePoint writes nine-character geohashes.
const _maximumRanges = 9;
// Expand the candidate rectangle by about 6 micrometers to cover rounding at
// geohash boundaries. Strict filtering still uses the original radius.
const _angularRoundingMargin = 1e-12;

/// A lexicographic range of geohashes suitable for Firestore cursors.
class GeohashRange {
  /// Creates a range from its inclusive cursor bounds.
  const GeohashRange(this.start, this.end);

  /// The inclusive start cursor.
  final String start;

  /// The inclusive end cursor.
  final String end;
}

/// A conservative latitude/longitude rectangle containing a spherical circle.
GeoBounds boundsForRadius(final GeoPoint center, final double radiusInKm) {
  if (!radiusInKm.isFinite || radiusInKm <= 0) {
    throw ArgumentError.value(
      radiusInKm,
      'radiusInKm',
      'Must be positive and finite',
    );
  }
  validateGeoPoint(center, 'center');
  final angle = radiusInKm / earthMeanRadiusInKm + _angularRoundingMargin;
  final lat = center.latitude * math.pi / 180;
  final south = math.max(-math.pi / 2, lat - angle);
  final north = math.min(math.pi / 2, lat + angle);
  var west = -180.0;
  var east = 180.0;
  if (angle < math.pi && south > -math.pi / 2 && north < math.pi / 2) {
    final delta =
        math.asin((math.sin(angle) / math.cos(lat)).clamp(-1.0, 1.0)) *
            180 /
            math.pi;
    west = center.longitude - delta;
    east = center.longitude + delta;
    if (west < -180) {
      west += 360;
    }
    if (east > 180) {
      east -= 360;
    }
  }
  return GeoBounds(
    southwest: GeoPoint(south * 180 / math.pi, west),
    northeast: GeoPoint(north * 180 / math.pi, east),
  );
}

/// Covers [bounds] with at most nine geohash ranges.
///
/// The cover may include points outside the rectangle and must be filtered.
List<GeohashRange> geohashRangesForBounds(final GeoBounds bounds) {
  var selectedBits = 1;
  late _Grid selected;
  for (var bits = 1; bits <= _maximumBits; bits++) {
    final grid = _Grid(bounds, bits);
    if (grid.cellCount > _maximumRanges) {
      break;
    }
    selectedBits = bits;
    selected = grid;
  }
  final ranges = [
    for (var lat = selected.firstLatitude; lat <= selected.lastLatitude; lat++)
      for (final span in selected.longitudeSpans)
        for (var lon = span.first; lon <= span.last; lon++)
          _cellRange(lon, lat, selectedBits),
  ]..sort((final a, final b) => a.start.compareTo(b.start));

  final merged = <GeohashRange>[];
  for (final range in ranges) {
    if (merged.isNotEmpty && merged.last.end.compareTo(range.start) >= 0) {
      final previous = merged.removeLast();
      final end =
          previous.end.compareTo(range.end) >= 0 ? previous.end : range.end;
      merged.add(GeohashRange(previous.start, end));
    } else {
      merged.add(range);
    }
  }
  return merged;
}

class _Span {
  const _Span(this.first, this.last);
  final int first;
  final int last;
}

class _Grid {
  _Grid(final GeoBounds bounds, final int bits) {
    final longitudeCells = 1 << ((bits + 1) ~/ 2);
    final latitudeCells = 1 << (bits ~/ 2);
    firstLatitude = _first(bounds.southwest.latitude, -90, 180, latitudeCells);
    lastLatitude = _last(bounds.northeast.latitude, -90, 180, latitudeCells);
    final west = bounds.southwest.longitude;
    final east = bounds.northeast.longitude;
    final spans = <_Span>[];
    void addSpan(final double first, final double last) {
      spans.add(
        _Span(
          _first(first, -180, 360, longitudeCells),
          _last(last, -180, 360, longitudeCells),
        ),
      );
    }

    if (west <= east) {
      addSpan(west, east);
      if (west == -180) {
        addSpan(180, 180);
      }
      if (east == 180) {
        addSpan(-180, -180);
      }
    } else {
      addSpan(west, 180);
      addSpan(-180, east);
    }
    spans.sort((final a, final b) => a.first.compareTo(b.first));
    longitudeSpans = [];
    for (final span in spans) {
      if (longitudeSpans.isNotEmpty &&
          span.first <= longitudeSpans.last.last + 1) {
        final previous = longitudeSpans.removeLast();
        longitudeSpans
            .add(_Span(previous.first, math.max(previous.last, span.last)));
      } else {
        longitudeSpans.add(span);
      }
    }
  }

  late final int firstLatitude;
  late final int lastLatitude;
  late final List<_Span> longitudeSpans;

  int get cellCount =>
      (lastLatitude - firstLatitude + 1) *
      longitudeSpans.fold<int>(
        0,
        (final total, final span) => total + span.last - span.first + 1,
      );
}

// Include the cell on each side of an exact grid boundary.
int _first(
  final double value,
  final double origin,
  final double width,
  final int count,
) =>
    (((value - origin) / width * count).ceil() - 1).clamp(0, count - 1);

int _last(
  final double value,
  final double origin,
  final double width,
  final int count,
) =>
    ((value - origin) / width * count).floor().clamp(0, count - 1);

GeohashRange _cellRange(
  final int longitude,
  final int latitude,
  final int bits,
) {
  final longitudeBits = (bits + 1) ~/ 2;
  final latitudeBits = bits ~/ 2;
  final chars = <int>[];
  var value = 0;
  for (var bit = 0; bit < bits; bit++) {
    final isLongitude = bit.isEven;
    final shift = (isLongitude ? longitudeBits : latitudeBits) - 1 - bit ~/ 2;
    value =
        (value << 1) | (((isLongitude ? longitude : latitude) >> shift) & 1);
    if (bit % 5 == 4) {
      chars.add(value);
      value = 0;
    }
  }
  final padding = (5 - bits % 5) % 5;
  if (padding > 0) {
    chars.add(value << padding);
  }
  final prefix =
      chars.take(chars.length - 1).map((final c) => _base32[c]).join();
  final last = chars.last;
  final next = last + (1 << padding);
  return GeohashRange(
    '$prefix${_base32[last]}',
    next < 32 ? '$prefix${_base32[next]}' : '$prefix~',
  );
}
