import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:rxdart/rxdart.dart';

import 'geo_bounds.dart';
import 'geo_fire_point.dart';
import 'geohash_ranges.dart';
import 'math.dart';

/// A collection with geographic queries and document write operations.
class GeoCollectionReference<T> extends GeoQuery<T> {
  /// Creates a geographic collection reference.
  GeoCollectionReference(this._collectionReference)
      : super(_collectionReference);

  final CollectionReference<T> _collectionReference;

  /// Creates a document with [data].
  Future<DocumentReference<T>> add(final T data) =>
      _collectionReference.add(data);

  /// Sets [data] on the document.
  Future<void> set({
    required final String id,
    required final T data,
    final SetOptions? options,
  }) =>
      _collectionReference.doc(id).set(data, options);

  /// Updates a nested geographic field with a geopoint and geohash.
  Future<void> updatePoint({
    required final String id,
    required final String field,
    required final GeoPoint geopoint,
  }) =>
      _collectionReference.doc(id).update(<String, dynamic>{
        field: GeoFirePoint(geopoint).data,
      });

  /// Deletes a document from the collection.
  Future<void> delete(final String id) => _collectionReference.doc(id).delete();
}

/// Geographic searches on a Firestore collection or collection-group query.
///
/// Each search runs at most nine geohash range queries. Results are merged and
/// deduplicated by document path. A search limit applies after the merge; a
/// limit on the Firestore query applies separately to each range query.
/// Document-snapshot cursors may require an explicit geohash ordering.
class GeoQuery<T> {
  /// Creates a geographic search from a Firestore query.
  GeoQuery(this._query);

  final Query<T> _query;

  /// Subscribes to documents near [center], ordered by distance.
  ///
  /// [field] is the optional parent of [geohashField]; omit it when the hash
  /// is a root field. [limit] is applied after merging and sorting results.
  Stream<List<DocumentSnapshot<T>>> subscribeWithin({
    required final GeoFirePoint center,
    required final double radiusInKm,
    final String? field,
    final String geohashField = 'geohash',
    required final GeoPoint Function(T obj) geopointFrom,
    final Query<T> Function(Query<T> query)? queryBuilder,
    final bool strictMode = false,
    final bool asBroadcastStream = false,
    final int? limit,
  }) =>
      subscribeWithinWithDistance(
        center: center,
        radiusInKm: radiusInKm,
        field: field,
        geohashField: geohashField,
        geopointFrom: geopointFrom,
        queryBuilder: queryBuilder,
        strictMode: strictMode,
        asBroadcastStream: asBroadcastStream,
        limit: limit,
      ).map(
        (final results) =>
            results.map((final result) => result.documentSnapshot).toList(),
      );

  /// Subscribes to documents near [center] with their distances in kilometers.
  ///
  /// Strict mode filters using the unrounded distance; non-strict mode can
  /// include points outside the radius. A result limit does not reduce reads.
  Stream<List<GeoDocumentSnapshot<T>>> subscribeWithinWithDistance({
    required final GeoFirePoint center,
    required final double radiusInKm,
    final String? field,
    final String geohashField = 'geohash',
    required final GeoPoint Function(T obj) geopointFrom,
    final Query<T> Function(Query<T> query)? queryBuilder,
    final bool strictMode = false,
    final bool asBroadcastStream = false,
    final int? limit,
  }) {
    _validateLimit(limit);
    final bounds = boundsForRadius(center.geopoint, radiusInKm);
    final queries = _queries(bounds, field, geohashField, queryBuilder);
    final stream = _subscribe(queries).map(
      (final documents) => _nearbyResults(
        documents,
        center,
        radiusInKm,
        geopointFrom,
        strictMode,
        limit,
      ),
    );
    return asBroadcastStream ? stream.asBroadcastStream() : stream;
  }

  /// Fetches documents near [center], ordered by distance.
  ///
  /// [field] is the optional parent of [geohashField]; omit it when the hash
  /// is a root field. [limit] is applied after merging and sorting results.
  Future<List<DocumentSnapshot<T>>> fetchWithin({
    required final GeoFirePoint center,
    required final double radiusInKm,
    final String? field,
    final String geohashField = 'geohash',
    required final GeoPoint Function(T obj) geopointFrom,
    final Query<T> Function(Query<T> query)? queryBuilder,
    final bool strictMode = false,
    final bool isCacheFirst = false,
    final int? limit,
  }) async =>
      (await fetchWithinWithDistance(
        center: center,
        radiusInKm: radiusInKm,
        field: field,
        geohashField: geohashField,
        geopointFrom: geopointFrom,
        queryBuilder: queryBuilder,
        strictMode: strictMode,
        isCacheFirst: isCacheFirst,
        limit: limit,
      ))
          .map((final result) => result.documentSnapshot)
          .toList();

  /// Fetches documents near [center] with their distances in kilometers.
  ///
  /// Strict mode filters using the unrounded distance; non-strict mode can
  /// include points outside the radius. A result limit does not reduce reads.
  Future<List<GeoDocumentSnapshot<T>>> fetchWithinWithDistance({
    required final GeoFirePoint center,
    required final double radiusInKm,
    final String? field,
    final String geohashField = 'geohash',
    required final GeoPoint Function(T obj) geopointFrom,
    final Query<T> Function(Query<T> query)? queryBuilder,
    final bool strictMode = false,
    final bool isCacheFirst = false,
    final int? limit,
  }) async {
    _validateLimit(limit);
    final bounds = boundsForRadius(center.geopoint, radiusInKm);
    final queries = _queries(bounds, field, geohashField, queryBuilder);
    final documents = await _fetch(queries, isCacheFirst);
    return _nearbyResults(
      documents,
      center,
      radiusInKm,
      geopointFrom,
      strictMode,
      limit,
    );
  }

  /// Fetches documents in [bounds], including points on its boundary.
  ///
  /// Results are ordered by document path. The rectangle may cross the
  /// antimeridian. The result limit is applied after merging and filtering.
  Future<List<DocumentSnapshot<T>>> fetchInBounds({
    required final GeoBounds bounds,
    final String? field,
    final String geohashField = 'geohash',
    required final GeoPoint Function(T obj) geopointFrom,
    final Query<T> Function(Query<T> query)? queryBuilder,
    final bool isCacheFirst = false,
    final int? limit,
  }) async {
    _validateLimit(limit);
    final queries = _queries(bounds, field, geohashField, queryBuilder);
    return _boundsResults(
      await _fetch(queries, isCacheFirst),
      bounds,
      geopointFrom,
      limit,
    );
  }

  /// Subscribes to documents in [bounds], ordered by document path.
  Stream<List<DocumentSnapshot<T>>> subscribeInBounds({
    required final GeoBounds bounds,
    final String? field,
    final String geohashField = 'geohash',
    required final GeoPoint Function(T obj) geopointFrom,
    final Query<T> Function(Query<T> query)? queryBuilder,
    final bool asBroadcastStream = false,
    final int? limit,
  }) {
    _validateLimit(limit);
    final queries = _queries(bounds, field, geohashField, queryBuilder);
    final stream = _subscribe(queries).map(
      (final documents) =>
          _boundsResults(documents, bounds, geopointFrom, limit),
    );
    return asBroadcastStream ? stream.asBroadcastStream() : stream;
  }

  List<Query<T>> _queries(
    final GeoBounds bounds,
    final String? field,
    final String geohashField,
    final Query<T> Function(Query<T>)? queryBuilder,
  ) {
    final path = field == null ? geohashField : '$field.$geohashField';
    if (path.split('.').any((final component) => component.isEmpty)) {
      throw ArgumentError.value(path, 'geohashField', 'Invalid field path');
    }
    return geohashRangesForBounds(bounds).map((final range) {
      var query = _query;
      if (queryBuilder != null) {
        query = queryBuilder(query);
      }
      return query
          .where(path, isGreaterThanOrEqualTo: range.start)
          .where(path, isLessThanOrEqualTo: range.end);
    }).toList();
  }

  Stream<List<QueryDocumentSnapshot<T>>> _subscribe(
    final List<Query<T>> queries,
  ) =>
      Rx.combineLatest<List<QueryDocumentSnapshot<T>>,
          List<QueryDocumentSnapshot<T>>>(
        queries.map(
          (final query) =>
              query.snapshots().map((final snapshot) => snapshot.docs),
        ),
        (final snapshots) => [for (final batch in snapshots) ...batch],
      );

  Future<List<QueryDocumentSnapshot<T>>> _fetch(
    final List<Query<T>> queries,
    final bool isCacheFirst,
  ) async {
    final batches = await Future.wait(
      queries.map((final query) async {
        var snapshot = await query.get(
          GetOptions(
            source: isCacheFirst ? Source.cache : Source.serverAndCache,
          ),
        );
        if (isCacheFirst && snapshot.docs.isEmpty) {
          snapshot = await query.get(const GetOptions(source: Source.server));
        }
        return snapshot.docs;
      }),
    );
    return [for (final batch in batches) ...batch];
  }

  List<GeoDocumentSnapshot<T>> _nearbyResults(
    final List<QueryDocumentSnapshot<T>> documents,
    final GeoFirePoint center,
    final double radiusInKm,
    final GeoPoint Function(T) geopointFrom,
    final bool strictMode,
    final int? limit,
  ) {
    final results = <GeoDocumentSnapshot<T>>[];
    for (final document in _unique(documents)) {
      final distance = preciseDistanceInKm(
        geopoint1: center.geopoint,
        geopoint2: geopointFrom(document.data()),
      );
      if (!strictMode || distance <= radiusInKm) {
        results.add(
          GeoDocumentSnapshot(
            documentSnapshot: document,
            distanceFromCenterInKm: distance,
          ),
        );
      }
    }
    results.sort((final a, final b) {
      final distance =
          a.distanceFromCenterInKm.compareTo(b.distanceFromCenterInKm);
      return distance != 0
          ? distance
          : a.documentSnapshot.reference.path
              .compareTo(b.documentSnapshot.reference.path);
    });
    return limit == null ? results : results.take(limit).toList();
  }

  List<DocumentSnapshot<T>> _boundsResults(
    final List<QueryDocumentSnapshot<T>> documents,
    final GeoBounds bounds,
    final GeoPoint Function(T) geopointFrom,
    final int? limit,
  ) {
    final results = _unique(documents)
        .where(
          (final document) => bounds.contains(geopointFrom(document.data())),
        )
        .toList()
      ..sort(
        (final a, final b) => a.reference.path.compareTo(b.reference.path),
      );
    return limit == null ? results : results.take(limit).toList();
  }

  Iterable<QueryDocumentSnapshot<T>> _unique(
    final List<QueryDocumentSnapshot<T>> documents,
  ) =>
      <String, QueryDocumentSnapshot<T>>{
        for (final document in documents) document.reference.path: document,
      }.values;

  void _validateLimit(final int? limit) {
    if (limit != null && limit <= 0) {
      throw ArgumentError.value(limit, 'limit', 'Must be positive');
    }
  }
}

/// A Firestore document and its distance from a search center in kilometers.
class GeoDocumentSnapshot<T> {
  /// Creates a geographic document result.
  GeoDocumentSnapshot({
    required this.documentSnapshot,
    required this.distanceFromCenterInKm,
  });

  /// The fetched document.
  final DocumentSnapshot<T> documentSnapshot;

  /// The unrounded distance from the search center, in kilometers.
  final double distanceFromCenterInKm;
}
