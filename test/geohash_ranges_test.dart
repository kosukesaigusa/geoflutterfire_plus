import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geoflutterfire_plus/geoflutterfire_plus.dart';
import 'package:geoflutterfire_plus/src/geohash_ranges.dart';
import 'package:geoflutterfire_plus/src/math.dart';

bool _covered(final GeoPoint point, final List<GeohashRange> ranges) {
  final hash = GeoFirePoint(point).geohash;
  return ranges.any(
    (final range) =>
        hash.compareTo(range.start) >= 0 && hash.compareTo(range.end) <= 0,
  );
}

GeoPoint _destination(
  final GeoPoint center,
  final double distance,
  final double bearing,
) {
  const earthRadius = (6378137 + 6357852.3) / 2000;
  final angularDistance = distance / earthRadius;
  final latitude = center.latitude * math.pi / 180;
  final longitude = center.longitude * math.pi / 180;
  final targetLatitude = math.asin(
    math.sin(latitude) * math.cos(angularDistance) +
        math.cos(latitude) * math.sin(angularDistance) * math.cos(bearing),
  );
  final targetLongitude = longitude +
      math.atan2(
        math.sin(bearing) * math.sin(angularDistance) * math.cos(latitude),
        math.cos(angularDistance) -
            math.sin(latitude) * math.sin(targetLatitude),
      );
  final degrees = targetLongitude * 180 / math.pi;
  return GeoPoint(targetLatitude * 180 / math.pi, (degrees + 540) % 360 - 180);
}

void main() {
  test('covers reported missing point and the antimeridian', () {
    const center = GeoPoint(35.68259375, 139.75);
    const target = GeoPoint(35.88259375, 139.75);
    expect(
      _covered(target, geohashRangesForBounds(boundsForRadius(center, 25))),
      isTrue,
    );

    const dateline = GeoPoint(0, 179.9999);
    const across = GeoPoint(0, -179.9999);
    expect(
      _covered(across, geohashRangesForBounds(boundsForRadius(dateline, 1))),
      isTrue,
    );
  });

  test('covers random spherical destinations including polar circles', () {
    final random = math.Random(230);
    for (var i = 0; i < 2500; i++) {
      final latitude = i % 10 == 0
          ? (i.isEven ? 1 : -1) * (89 + random.nextDouble())
          : random.nextDouble() * 180 - 90;
      final center = GeoPoint(latitude, random.nextDouble() * 360 - 180);
      final radius = math.pow(10, random.nextDouble() * 7.2 - 3).toDouble();
      final ranges = geohashRangesForBounds(boundsForRadius(center, radius));
      expect(ranges.length, inInclusiveRange(1, 9));
      for (var sample = 0; sample < 12; sample++) {
        final point = _destination(
          center,
          radius * random.nextDouble(),
          random.nextDouble() * 2 * math.pi,
        );
        expect(
          _covered(point, ranges),
          isTrue,
          reason: 'center=$center radius=$radius point=$point',
        );
      }
    }
  });

  test('covers rectangle interiors, boundaries, and both dateline encodings',
      () {
    final bounds = GeoBounds(
      southwest: const GeoPoint(-10, 170),
      northeast: const GeoPoint(10, -170),
    );
    final ranges = geohashRangesForBounds(bounds);
    for (final latitude in [-10.0, 0.0, 10.0]) {
      for (final longitude in [170.0, 179.0, 180.0, -180.0, -179.0, -170.0]) {
        final point = GeoPoint(latitude, longitude);
        expect(bounds.contains(point), isTrue);
        expect(_covered(point, ranges), isTrue, reason: '$point');
      }
    }
    expect(bounds.contains(const GeoPoint(0, 0)), isFalse);
    final edge = GeoBounds(
      southwest: const GeoPoint(-1, -180),
      northeast: const GeoPoint(1, -170),
    );
    expect(edge.contains(const GeoPoint(0, 180)), isTrue);
    expect(
      _covered(const GeoPoint(0, 180), geohashRangesForBounds(edge)),
      isTrue,
    );
  });

  test('merges adjacent ranges without adding queries for the whole world', () {
    final bounds = GeoBounds(
      southwest: const GeoPoint(-90, -180),
      northeast: const GeoPoint(90, 180),
    );
    final ranges = geohashRangesForBounds(bounds);
    expect(ranges, hasLength(1));
    expect(ranges.single.start, '0');
    expect(ranges.single.end, '~');
  });

  test('covers randomly generated rectangle interiors', () {
    final random = math.Random(262);
    for (var i = 0; i < 1000; i++) {
      final south = random.nextDouble() * 180 - 90;
      final north = south + random.nextDouble() * (90 - south);
      final west = random.nextDouble() * 360 - 180;
      final longitudeWidth = random.nextDouble() * 360;
      final east = (west + longitudeWidth + 180) % 360 - 180;
      final bounds = GeoBounds(
        southwest: GeoPoint(south, west),
        northeast: GeoPoint(north, east),
      );
      final ranges = geohashRangesForBounds(bounds);
      expect(ranges.length, inInclusiveRange(1, 9));
      for (var j = 0; j < 20; j++) {
        final latitude = south + random.nextDouble() * (north - south);
        final longitude =
            (west + random.nextDouble() * longitudeWidth + 180) % 360 - 180;
        final point = GeoPoint(latitude, longitude);
        expect(bounds.contains(point), isTrue);
        expect(_covered(point, ranges), isTrue, reason: '$point');
      }
    }
  });

  test('covers near-boundary distances and circles at the poles', () {
    final random = math.Random(12345);
    for (final latitude in [-90.0, -89.999, 0.0, 89.999, 90.0]) {
      for (final radius in [0.00001, 1.0, 25.0, 1000.0, 20000.0]) {
        final center = GeoPoint(latitude, 179.9999);
        final ranges = geohashRangesForBounds(boundsForRadius(center, radius));
        for (var i = 0; i < 100; i++) {
          final point = _destination(
            center,
            radius * (1 - 1e-12),
            random.nextDouble() * 2 * math.pi,
          );
          expect(
            _covered(point, ranges),
            isTrue,
            reason: 'center=$center radius=$radius point=$point',
          );
        }
      }
    }
  });

  test('covers rectangle corners on geohash grid boundaries', () {
    final random = math.Random(262244);
    for (var i = 0; i < 12000; i++) {
      final latitudeCells = 1 << (1 + random.nextInt(20));
      final longitudeCells = 1 << (1 + random.nextInt(20));
      final south =
          random.nextInt(latitudeCells + 1) / latitudeCells * 180 - 90;
      final west =
          random.nextInt(longitudeCells + 1) / longitudeCells * 360 - 180;
      final north = (south + random.nextDouble() * 0.01).clamp(-90.0, 90.0);
      final east = (west + random.nextDouble() * 0.01).clamp(-180.0, 180.0);
      final bounds = GeoBounds(
        southwest: GeoPoint(south, west),
        northeast: GeoPoint(north, east),
      );
      final ranges = geohashRangesForBounds(bounds);
      for (final latitude in [south, north]) {
        for (final longitude in [west, east]) {
          final point = GeoPoint(latitude, longitude);
          expect(
            _covered(point, ranges),
            isTrue,
            reason: 'bounds=$south,$west to $north,$east '
                'point=$latitude,$longitude',
          );
        }
      }
    }
  });

  test('covers points just inside circles at geohash grid boundaries', () {
    final random = math.Random(189230);
    for (var i = 0; i < 12000; i++) {
      final cells = 1 << (1 + random.nextInt(20));
      final axisPoint = random.nextInt(cells + 1) / cells;
      final longitude = i.isEven;
      final target = longitude
          ? GeoPoint(0, axisPoint * 360 - 180)
          : GeoPoint(axisPoint * 180 - 90, 17.1234567);
      final delta = 0.00001 + random.nextDouble() * 0.01;
      final center = longitude
          ? GeoPoint(0, (target.longitude + delta + 180) % 360 - 180)
          : GeoPoint((target.latitude + delta).clamp(-90.0, 90.0), 17.1234567);
      final radius = preciseDistanceInKm(geopoint1: center, geopoint2: target) *
          (1 + 1e-12);
      if (radius == 0) {
        continue;
      }
      final ranges = geohashRangesForBounds(boundsForRadius(center, radius));
      expect(
        _covered(target, ranges),
        isTrue,
        reason: 'center=${center.latitude},${center.longitude} radius=$radius '
            'target=${target.latitude},${target.longitude}',
      );
    }
  });

  test('neighboring geohashes wrap the antimeridian and poles', () {
    const eastern = GeoFirePoint(GeoPoint(0.0001, 179.99999));
    const western = GeoFirePoint(GeoPoint(0.0001, -179.99999));
    expect(eastern.neighbors[2], western.geohash);
    expect(western.neighbors[6], eastern.geohash);

    const north = GeoFirePoint(GeoPoint(89.99999, 0.1));
    const acrossNorthPole = GeoFirePoint(GeoPoint(89.99999, -179.9));
    expect(north.neighbors[0], acrossNorthPole.geohash);
  });

  test('equivalent pole and antimeridian coordinates have zero distance', () {
    expect(
      preciseDistanceInKm(
        geopoint1: const GeoPoint(0, 180),
        geopoint2: const GeoPoint(0, -180),
      ),
      0,
    );
    expect(
      preciseDistanceInKm(
        geopoint1: const GeoPoint(90, 10),
        geopoint2: const GeoPoint(90, -170),
      ),
      0,
    );
  });

  test('rejects invalid radii and inverted latitude bounds', () {
    for (final radius in [0.0, -1.0, double.nan, double.infinity]) {
      expect(
        () => boundsForRadius(const GeoPoint(0, 0), radius),
        throwsArgumentError,
      );
    }
    expect(
      () => GeoBounds(
        southwest: const GeoPoint(5, 0),
        northeast: const GeoPoint(4, 1),
      ),
      throwsArgumentError,
    );
  });
}
