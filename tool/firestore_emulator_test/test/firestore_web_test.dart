import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_core_web/firebase_core_web.dart';
import 'package:cloud_firestore_web/cloud_firestore_web.dart';
import 'package:flutter_web_plugins/flutter_web_plugins.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geoflutterfire_plus/geoflutterfire_plus.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late CollectionReference<Map<String, dynamic>> locations;
  late GeoCollectionReference<Map<String, dynamic>> geoLocations;
  const centerPoint = GeoPoint(35.681236, 139.767125);
  const nearPoint = GeoPoint(35.682, 139.767125);
  const farPoint = GeoPoint(35.78, 139.767125);
  final center = GeoFirePoint(centerPoint);

  GeoPoint pointFrom(Map<String, dynamic> data) =>
      (data['geo'] as Map<String, dynamic>)['geopoint'] as GeoPoint;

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
    final firestore = FirebaseFirestore.instance;
    firestore.useFirestoreEmulator('127.0.0.1', 18765);
    locations = firestore.collection('compat_locations');
    geoLocations = GeoCollectionReference(locations);
    await locations.doc('center').set({'geo': center.data, 'active': true});
    await locations.doc('near').set({
      'geo': const GeoFirePoint(nearPoint).data,
      'active': true,
    });
    await locations.doc('far').set({
      'geo': const GeoFirePoint(farPoint).data,
      'active': true,
    });
    await locations.doc('inactive').set({
      'geo': const GeoFirePoint(nearPoint).data,
      'active': false,
    });
  });

  test('fetches nearby documents and applies additional filters', () async {
    final results = await geoLocations.fetchWithinWithDistance(
      center: center,
      radiusInKm: 1,
      field: 'geo',
      geopointFrom: pointFrom,
      strictMode: true,
      queryBuilder: (query) => query.where('active', isEqualTo: true),
    );

    expect(results.map((result) => result.documentSnapshot.id),
        ['center', 'near']);
    expect(results.first.distanceFromCenterInKm, closeTo(0, 0.001));
  });

  test('subscribes to updates when a document moves outside the radius',
      () async {
    final stream = geoLocations.subscribeWithin(
      center: center,
      radiusInKm: 1,
      field: 'geo',
      geopointFrom: pointFrom,
      strictMode: true,
      queryBuilder: (query) => query.where('active', isEqualTo: true),
    );
    final first = await stream.first.timeout(const Duration(seconds: 20));
    expect(first.map((snapshot) => snapshot.id), ['center', 'near']);

    final afterMove = geoLocations
        .subscribeWithin(
          center: center,
          radiusInKm: 1,
          field: 'geo',
          geopointFrom: pointFrom,
          strictMode: true,
          queryBuilder: (query) => query.where('active', isEqualTo: true),
        )
        .firstWhere((snapshots) => snapshots.length == 1);
    await geoLocations.updatePoint(
        id: 'near', field: 'geo', geopoint: farPoint);
    final updated = await afterMove.timeout(const Duration(seconds: 20));
    expect(updated.single.id, 'center');
  });
}
