import 'dart:math' as math;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_firestore_web/cloud_firestore_web.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_web/firebase_core_web.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:geoflutterfire_plus/geoflutterfire_plus.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FirebaseFirestore firestore;
  late CollectionReference<Map<String, dynamic>> locations;
  late GeoCollectionReference<Map<String, dynamic>> geoLocations;
  const centerPoint = GeoPoint(35.68259375, 139.75);
  final center = GeoFirePoint(centerPoint);
  const inside = GeoPoint(35.88259375, 139.75);
  const outside = GeoPoint(35.91, 139.75);
  const earthRadius = (6378137 + 6357852.3) / 2000;
  final justOutside = GeoPoint(
      centerPoint.latitude + 25.0002 / earthRadius * 180 / math.pi,
      centerPoint.longitude);

  GeoPoint nestedPoint(Map<String, dynamic> data) =>
      (data['geo'] as Map<String, dynamic>)['geopoint'] as GeoPoint;
  GeoPoint rootPoint(Map<String, dynamic> data) =>
      data['coordinate'] as GeoPoint;
  Map<String, dynamic> record(GeoPoint point, int timestamp) =>
      {'geo': GeoFirePoint(point).data, 'timestamp': timestamp};

  setUpAll(() async {
    FirebaseCoreWeb.registerWith(Registrar());
    FirebaseFirestoreWeb.registerWith(Registrar());
    await Firebase.initializeApp(
      options: const FirebaseOptions(
        apiKey: 'demo-key',
        appId: '1:123456789:web:demo',
        messagingSenderId: '123456789',
        projectId: 'demo-geoflutterfire-compat',
      ),
    );
    firestore = FirebaseFirestore.instance;
    firestore.useFirestoreEmulator('127.0.0.1', 18765);
    locations = firestore.collection('issue_locations');
    geoLocations = GeoCollectionReference(locations);
    final root = firestore.collection('issue_root');
    final dateline = firestore.collection('issue_dateline');
    await Future.wait([
      locations.doc('center').set(record(centerPoint, 1)),
      locations.doc('inside').set(record(inside, 10)),
      locations.doc('outside').set(record(outside, 20)),
      locations.doc('just_outside').set(record(justOutside, 20)),
      root.doc('root').set({
        'hash': center.geohash,
        'coordinate': centerPoint,
      }),
      dateline.doc('east').set(record(const GeoPoint(0, 179.9), 1)),
      dateline.doc('west').set(record(const GeoPoint(0, -179.9), 1)),
      dateline.doc('outside').set(record(const GeoPoint(0, 0), 1)),
      firestore
          .doc('issue_parents/a/issue_places/same')
          .set(record(centerPoint, 1)),
      firestore.doc('issue_parents/b/issue_places/same').set(record(inside, 1)),
    ]);
  });

  test('fetch and subscription include all nearby documents and enforce radius',
      () async {
    final fetched = await geoLocations.fetchWithinWithDistance(
      center: center,
      radiusInKm: 25,
      field: 'geo',
      geopointFrom: nestedPoint,
      strictMode: true,
    );
    expect(fetched.map((value) => value.documentSnapshot.id),
        ['center', 'inside']);
    expect(fetched.last.distanceFromCenterInKm, closeTo(22.228, 0.002));

    final subscribed = await geoLocations
        .subscribeWithin(
          center: center,
          radiusInKm: 25,
          field: 'geo',
          geopointFrom: nestedPoint,
          strictMode: true,
        )
        .first
        .timeout(const Duration(seconds: 20));
    expect(subscribed.map((value) => value.id), ['center', 'inside']);
  });

  test('additional inequality and orderBy work with geohash filters', () async {
    final result = await geoLocations.fetchWithin(
      center: center,
      radiusInKm: 25,
      field: 'geo',
      geopointFrom: nestedPoint,
      strictMode: true,
      queryBuilder: (query) => query
          .where('timestamp', isGreaterThanOrEqualTo: 10)
          .orderBy('timestamp'),
    );
    expect(result.map((value) => value.id), ['inside']);
  });

  test('global limit selects nearest results after combining all ranges',
      () async {
    final results = await geoLocations.fetchWithin(
      center: center,
      radiusInKm: 25,
      field: 'geo',
      geopointFrom: nestedPoint,
      strictMode: true,
      limit: 1,
    );
    expect(results.map((value) => value.id), ['center']);
    final streamResults = await geoLocations
        .subscribeWithinWithDistance(
          center: center,
          radiusInKm: 25,
          field: 'geo',
          geopointFrom: nestedPoint,
          strictMode: true,
          limit: 1,
        )
        .first
        .timeout(const Duration(seconds: 20));
    expect(streamResults.map((value) => value.documentSnapshot.id), ['center']);
    expect(
      () => geoLocations.subscribeWithin(
        center: center,
        radiusInKm: 25,
        field: 'geo',
        geopointFrom: nestedPoint,
        limit: 0,
      ),
      throwsArgumentError,
    );
  });

  test('root-level custom geohash works for fetch and subscription', () async {
    final query = GeoCollectionReference(firestore.collection('issue_root'));
    final fetched = await query.fetchWithin(
      center: center,
      radiusInKm: 1,
      geohashField: 'hash',
      geopointFrom: rootPoint,
      strictMode: true,
    );
    final subscribed = await query
        .subscribeWithin(
          center: center,
          radiusInKm: 1,
          geohashField: 'hash',
          geopointFrom: rootPoint,
          strictMode: true,
        )
        .first
        .timeout(const Duration(seconds: 20));
    expect(fetched.map((value) => value.id), ['root']);
    expect(subscribed.map((value) => value.id), ['root']);
  });

  test('collection group keeps identical IDs under different parents',
      () async {
    final query = GeoQuery(firestore.collectionGroup('issue_places'));
    final fetched = await query.fetchWithin(
      center: center,
      radiusInKm: 25,
      field: 'geo',
      geopointFrom: nestedPoint,
      strictMode: true,
    );
    final subscribed = await query
        .subscribeWithin(
          center: center,
          radiusInKm: 25,
          field: 'geo',
          geopointFrom: nestedPoint,
          strictMode: true,
        )
        .first
        .timeout(const Duration(seconds: 20));
    expect(fetched.map((value) => value.reference.path).toSet(), {
      'issue_parents/a/issue_places/same',
      'issue_parents/b/issue_places/same',
    });
    expect(subscribed.map((value) => value.reference.path).toSet(),
        fetched.map((value) => value.reference.path).toSet());
  });

  test('collection groups support typed converters and additional filters',
      () async {
    final collectionGroup =
        firestore.collectionGroup('issue_places').withConverter<GeoPoint>(
              fromFirestore: (snapshot, _) => nestedPoint(snapshot.data()!),
              toFirestore: (point, _) => record(point, 1),
            );
    final query = GeoQuery(collectionGroup);
    final results = await query.fetchWithin(
      center: center,
      radiusInKm: 25,
      field: 'geo',
      geopointFrom: (point) => point,
      strictMode: true,
      queryBuilder: (query) => query.where('timestamp', isEqualTo: 1),
    );
    expect(results.map((value) => value.data()).toSet(), {centerPoint, inside});
  });

  test('fetch and stream rectangles crossing the antimeridian', () async {
    final query =
        GeoCollectionReference(firestore.collection('issue_dateline'));
    final bounds = GeoBounds(
      southwest: const GeoPoint(-1, 179),
      northeast: const GeoPoint(1, -179),
    );
    final fetched = await query.fetchInBounds(
      bounds: bounds,
      field: 'geo',
      geopointFrom: nestedPoint,
    );
    final subscribed = await query
        .subscribeInBounds(
          bounds: bounds,
          field: 'geo',
          geopointFrom: nestedPoint,
        )
        .first
        .timeout(const Duration(seconds: 20));
    expect(fetched.map((value) => value.id), ['east', 'west']);
    expect(subscribed.map((value) => value.id), ['east', 'west']);
    final datelineRadius = await query.fetchWithin(
      center: const GeoFirePoint(GeoPoint(0, 179.9)),
      radiusInKm: 25,
      field: 'geo',
      geopointFrom: nestedPoint,
      strictMode: true,
    );
    expect(datelineRadius.map((value) => value.id), ['east', 'west']);
  });

  test('a subscription updates when a document enters the search', () async {
    final entered = geoLocations
        .subscribeWithin(
          center: center,
          radiusInKm: 25,
          field: 'geo',
          geopointFrom: nestedPoint,
          strictMode: true,
        )
        .firstWhere(
            (results) => results.any((result) => result.id == 'moving'));
    await locations.doc('moving').set(record(inside, 1));
    final results = await entered.timeout(const Duration(seconds: 20));
    expect(results.map((result) => result.id), contains('moving'));
  });

  test('an existing ordered collection group can be used directly', () async {
    final raw = firestore
        .collectionGroup('issue_places')
        .where('timestamp', isGreaterThanOrEqualTo: 1)
        .orderBy('timestamp');
    final results = await GeoQuery(raw).fetchWithin(
      center: center,
      radiusInKm: 25,
      field: 'geo',
      geopointFrom: nestedPoint,
      strictMode: true,
    );
    expect(results.map((value) => value.reference.path).toSet(), {
      'issue_parents/a/issue_places/same',
      'issue_parents/b/issue_places/same',
    });
  });

  test('a query can order both timestamp and geohash', () async {
    final result = await GeoQuery(locations).fetchWithin(
      center: center,
      radiusInKm: 25,
      field: 'geo',
      geopointFrom: nestedPoint,
      strictMode: true,
      queryBuilder: (query) => query
          .where('timestamp', isGreaterThanOrEqualTo: 10)
          .orderBy('timestamp')
          .orderBy('geo.geohash'),
    );
    expect(result.map((value) => value.id), ['inside']);
  });

  test('an existing query cursor keeps its original ordering', () async {
    final raw = locations.orderBy('timestamp').startAt([10]);
    final results = await GeoQuery(raw).fetchWithin(
      center: center,
      radiusInKm: 25,
      field: 'geo',
      geopointFrom: nestedPoint,
      strictMode: true,
    );
    expect(results.map((value) => value.id), ['inside']);
  });

  test('an existing document cursor keeps its original ordering', () async {
    final anchor = await locations.doc('center').get();
    final raw = locations
        .where('timestamp', isGreaterThanOrEqualTo: 10)
        .orderBy('timestamp')
        .orderBy('geo.geohash')
        .startAfterDocument(anchor);
    final results = await GeoQuery(raw).fetchWithin(
      center: center,
      radiusInKm: 25,
      field: 'geo',
      geopointFrom: nestedPoint,
      strictMode: true,
    );
    expect(results.map((value) => value.id), ['inside']);
  });
}
