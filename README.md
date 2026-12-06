# geoflutterfire_plus 🌍

[![version][version-badge]][package]
[![MIT License][license-badge]][license]
[![PRs Welcome][prs-badge]](https://makeapullrequest.com)

geoflutterfire_plus allows your Flutter apps to query geographic data saved in Cloud Firestore.

This package is forked from [GeoFlutterFire](https://github.com/DarshanGowda0/GeoFlutterFire) and whole codes are redesigned with some new features, and will be maintained to work with latest Flutter SDK, Dart SDK, and other dependency packages.

![example](https://user-images.githubusercontent.com/13669049/223426938-392e3c65-fe92-4a7c-aad8-82ae6d296bce.gif)

## Getting started

Prerequisites are following.

```plain
Dart: '>=3.3.0 <4.0.0'
Flutter: '>=3.19.0'
```

Run this command in your project.

```shell
flutter pub add geoflutterfire_plus
```

Or, add dependency to your `pubspec.yaml`.

```yaml
dependencies:
  geoflutterfire_plus: <latest-version>
```

## Dependency compatibility

This package allows `cloud_firestore` versions `>=4.17.5 <8.0.0` and `rxdart` versions `>=0.27.0 <0.29.0`. The dependency solver selects versions compatible with the application's Flutter SDK and other packages. Newer Firestore releases can require newer Flutter and Dart SDKs than this package's minimum.

Older Firestore major versions remain available so existing apps can adopt this package without upgrading every Firebase plugin at once. The supported range will be reviewed when `cloud_firestore` 8 is supported. An older major version may be removed in a breaking package release if its dependencies can no longer be resolved or tested; the CI matrix records the versions under test.

Firestore 5.0.0 and 6.0.0 can fail to compile when combined with certain newer transitive platform-interface releases, even when dependency resolution succeeds. Prefer a later compatible patch or minor release in the same major version. CI tests representative combinations; it cannot cover every dependency graph.

## Geohash and geo queries

Refer to Firebase official document [Geo queries](https://firebase.google.com/docs/firestore/solutions/geoqueries) to understand what Geohash is, why you need to save geo location as Geohash, and how to query them. It will also help you understand limitations of using Geohashes for querying locations.

## Save geo data

In order to save geo data as documents of Cloud Firestore, use `GeoFirePoint`. `GeoFirePoint.data` gives geopoint (`GeoPoint` type defined in `cloud_firestore` package) and Geohash string.

```dart
// Define GeoFirePoint by instantiating GeoFirePoint with latitude and longitude.
final GeoFirePoint geoFirePoint = GeoFirePoint(GeoPoint(35.681236, 139.767125));

// Gets GeoPoint instance and Geohash string as Map<String, dynamic>.
final Map<String, dynamic> data = geoFirePoint.data;

// {geopoint: Instance of 'GeoPoint', geohash: xn76urx66}
print(data);
```

`GeoCollectionReference` instance provides `add` method to create a new document in the collection (internally, just calling `add` method of `cloud_firestore`).

```dart
// Adds new documents to locations collection.
GeoCollectionReference<Map<String, dynamic>>(
  FirebaseFirestore.instance.collection('locations'),
).add(<String, dynamic>{
  'geo': geoFirePoint.data,
  'name': name,
  'isVisible': true,
});
```

Or, you can just call `add` or `set` method of `cloud_firestore` to save the data. For example,

```dart
// Adds new documents to locations collection.
FirebaseFirestore.instance.collection('locations').add(
  <String, dynamic>{
    'geo': geoFirePoint.data,
    'name': 'Tokyo Station',
    'isVisible': true,
  },
);
```

The created document would be like the screenshot below. Geohash string (`geohash`) and Cloud Firestore GeoPoint data (`geopoint`) is saved in `geo` field as map type.

![Cloud Firestore](https://user-images.githubusercontent.com/13669049/210048071-e437839c-f1da-4307-b5ad-63aeba2b30e9.png)

In order to set or update the pair of latitude and longitude as `cloud_firestore` GeoPoint and also Geohash string on the specified document's given field, `GeoCollectionReference.set` or `GeoCollectionReference.updatePoint` methods are available.

```dart
// Sets a new document by giving geoFirePoint.data to 'geo' field.
GeoCollectionReference(FirebaseFirestore.instance.collection('locations'))
    .set(
  id: 'your-document-id',
  data: {
    'geo': geoFirePoint.data,
    'foo': 'foo',
    'bar': 'bar',
  },
  options: SetOptions(merge: true),
);

// Updates an existing document's 'geo' field by giving GeoPoint instance.
GeoCollectionReference(FirebaseFirestore.instance.collection('locations'))
    .updatePoint(
  id: 'your-document-id',
  field: 'geo',
  geopoint: GeoPoint(35.681236, 139.767125),
);
```

## Query geo data

In order to query location documents within a 50 km radius of a given point, you will write query like the following:

### Basic query

```dart
// cloud_firestore [GeoPoint] of Tokyo Station.
const GeoPoint tokyoStation = GeoPoint(35.681236, 139.767125);

// Center of the geo query.
final GeoFirePoint center = GeoFirePoint(tokyoStation);

// Detection range from the center point.
const double radiusInKm = 50;

// Field name of Cloud Firestore documents where the geohash is saved.
const String field = 'geo';
```

```dart
// Reference to locations collection.
final CollectionReference<Map<String, dynamic>> collectionReference =
    FirebaseFirestore.instance.collection('locations');

// Function to get GeoPoint instance from Cloud Firestore document data.
GeoPoint geopointFrom(Map<String, dynamic> data) =>
     (data['geo'] as Map<String, dynamic>)['geopoint'] as GeoPoint;
```

```dart
// Streamed document snapshots of geo query under given conditions.
final Stream<List<DocumentSnapshot<Map<String, dynamic>>>> stream =
    GeoCollectionReference<Map<String, dynamic>>(collectionReference)
        .subscribeWithin(
  center: center,
  radiusInKm: radiusInKm,
  field: field,
  geopointFrom: geopointFrom,
);
```

#### Using `withConverter`

If you would like to use `withConverter` to type-safely write query, first, you need to define its entity class and factory constructors.

```dart
/// An entity of Cloud Firestore location document.
class Location {
  Location({
    required this.geo,
    required this.name,
    required this.isVisible,
  });

  factory Location.fromJson(Map<String, dynamic> json) => Location(
        geo: Geo.fromJson(json['geo'] as Map<String, dynamic>),
        name: json['name'] as String,
        isVisible: (json['isVisible'] ?? false) as bool,
      );

  factory Location.fromDocumentSnapshot(DocumentSnapshot documentSnapshot) =>
      Location.fromJson(documentSnapshot.data()! as Map<String, dynamic>);

  final Geo geo;
  final String name;
  final bool isVisible;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'geo': geo.toJson(),
        'name': name,
        'isVisible': isVisible,
      };
}

/// An entity of `geo` field of Cloud Firestore location document.
class Geo {
  Geo({
    required this.geohash,
    required this.geopoint,
  });

  factory Geo.fromJson(Map<String, dynamic> json) => Geo(
        geohash: json['geohash'] as String,
        geopoint: json['geopoint'] as GeoPoint,
      );

  final String geohash;
  final GeoPoint geopoint;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'geohash': geohash,
        'geopoint': geopoint,
      };
}
```

Then, define typed collection reference.

```dart
/// Reference to the collection where the location data is stored.
final typedCollectionReference =
    FirebaseFirestore.instance.collection('locations').withConverter<Location>(
          fromFirestore: (ds, _) => Location.fromDocumentSnapshot(ds),
          toFirestore: (obj, _) => obj.toJson(),
        );

// Function to get GeoPoint instance from Location instance.
GeoPoint geopointFrom: (Location location) => location.geo.geopoint;
```

You can write query in the same way as the first example.

```dart
// Streamed typed document snapshots of geo query under given conditions.
final Stream<List<DocumentSnapshot<Location>>> stream =
    GeoCollectionReference<Location>(typedCollectionReference).subscribeWithin(
  center: center,
  radiusInKm: radiusInKm,
  field: field,
  geopointFrom: geopointFrom,
);
```

#### Custom query conditions

If you would like to add custom query conditions, `queryBuilder` parameter of `fetchWithin` (`fetchWithinWithDistance`) / `subscribeWithin` (`subscribeWithinWithDistance`) method is available.

For example, when you filter only `isVisible` field is `true` documents, your `queryBuilder` would be like this:

```dart
// Custom query condition.
Query<Location> queryBuilder(Query<Location> query) =>
    query.where('isVisible', isEqualTo: true);
```

Then, just give the `queryBuilder` to the parameter of `fetchWithin` (`fetchWithinWithDistance`) / `subscribeWithin` (`subscribeWithinWithDistance`) method.

🚨 Note: Custom query condition may require a composite index. If the index is not created, you will see the "[cloud_firestore/failed-precondition] The query requires an index..." error from Firestore on the debug console. You can create the index by clicking the link in the error message.

```dart
// Streamed typed document snapshots of geo query under custom query conditions.
final Stream<List<DocumentSnapshot<Map<String, dynamic>>>> stream =
    GeoCollectionReference<Map<String, dynamic>>(typedCollectionReference)
        .subscribeWithin(
  center: center,
  radiusInKm: radiusInKm,
  field: field,
  geopointFrom: geopointFrom,
  // Specify queryBuilder parameter here.
  queryBuilder: queryBuilder,
);
```

Additional `where` and `orderBy` clauses can be added in `queryBuilder`. The package adds geohash range filters to each query. Firestore applies its [normal restrictions on multiple range fields](https://firebase.google.com/docs/firestore/query-data/multiple-range-fields) and may require a composite index; the ordering of indexed fields can also affect index reads. The combined radius results are always sorted by distance, regardless of the Firestore ordering. When upgrading, review existing indexes and security rules against the range filters.

```dart
queryBuilder: (query) => query
    .where('updatedAt', isGreaterThanOrEqualTo: cutoff)
    .orderBy('updatedAt'),
```

#### Result limits and read costs

Use the search's `limit` parameter to return at most that many nearest results:

```dart
final nearest = await GeoCollectionReference(collectionReference).fetchWithin(
  center: center,
  radiusInKm: 50,
  field: 'geo',
  geopointFrom: geopointFrom,
  strictMode: true,
  limit: 3,
);
```

Each search runs up to nine independent Firestore geohash queries. The package merges and deduplicates their results, filters by distance when `strictMode` is true, and then applies the result limit. There is no default maximum number of documents read. The result limit does not reduce Firestore reads or charges. An additional Firestore `.limit(N)` on the input query or in `queryBuilder` applies separately to each range, returning at most `9 × N` documents before deduplication. It can discard nearer documents, so it cannot be used to select the nearest results. Listener updates can incur additional reads over time. See [Firestore pricing](https://firebase.google.com/docs/firestore/pricing) for document and index-entry read charges.

Without strict mode, results may include documents outside the requested radius, including when a result limit is set. Strict mode compares the unrounded spherical distance against the radius. Stored geohashes must have at least nine characters, as produced by `GeoFirePoint`, and must correspond to the stored coordinates. A stale geohash can cause documents to be missed. Since the underlying queries run independently, results may temporarily combine snapshots from different moments when documents change.

Subscriptions use Firestore's default listener settings: they can emit cached data first, and metadata-only changes do not trigger a new event. The subscription methods do not currently expose `includeMetadataChanges`. See [Firestore offline listeners](https://firebase.google.com/docs/firestore/manage-data/enable-offline#listen_to_offline_data) for how cache metadata affects listener events.

#### Root-level geohash and collection groups

Omit `field` when the geohash is stored at the document root. Use `geohashField` to specify its name. The `geopointFrom` callback can read the point from any field.

```dart
final results = await GeoCollectionReference(collectionReference).fetchWithin(
  center: center,
  radiusInKm: 50,
  geohashField: 'hash',
  geopointFrom: (data) => data['coordinates'] as GeoPoint,
  strictMode: true,
);
```

Use `GeoQuery` to search an existing Firestore query, including a collection group or a query with a converter. In Firestore Standard edition, a basic collection-group search requires an ascending collection-group index on the geohash field, such as `geo.geohash`. Additional filters or ordering can require a composite collection-group index. Configure security rules that allow the query; Firestore's missing-index error links to the index setup when needed. See [Firestore index scopes](https://firebase.google.com/docs/firestore/query-data/index-overview#index_modes_and_query_scopes).

```dart
final places = FirebaseFirestore.instance.collectionGroup('places');
final results = await GeoQuery(places).fetchWithin(
  center: center,
  radiusInKm: 50,
  field: 'geo',
  geopointFrom: geopointFrom,
  strictMode: true,
);
```

#### Rectangular bounds

Use `GeoBounds` for rectangular searches. If the western longitude is greater than the eastern longitude, the rectangle crosses the antimeridian. Points on the boundary are included. `fetchInBounds` and `subscribeInBounds` return results in document-path order.

```dart
final bounds = GeoBounds(
  southwest: const GeoPoint(35.60, 139.65),
  northeast: const GeoPoint(35.75, 139.85),
);

final results = await GeoCollectionReference(collectionReference).fetchInBounds(
  bounds: bounds,
  field: 'geo',
  geopointFrom: geopointFrom,
);
```

#### Pagination

For a fixed result list, paginate the list returned by `fetchWithin` after fetching it. This preserves distance order but reads the entire matching set before returning the first page. Fetching a new list for each page can also cause duplicates or omissions when documents change.

```dart
final results = await GeoCollectionReference(collectionReference).fetchWithin(
  center: center,
  radiusInKm: 50,
  field: 'geo',
  geopointFrom: geopointFrom,
  strictMode: true,
);
const pageSize = 20;
final firstPage = results.take(pageSize).toList();
final secondPage = results.skip(pageSize).take(pageSize).toList();
```

Firestore cursors on individual geohash queries do not provide globally distance-ordered pages. Cursors supplied in a Firestore query or `queryBuilder` apply to each underlying range query. A document-snapshot cursor can be rejected unless the geohash field is explicitly included in the Firestore ordering before the cursor is created. This package does not currently provide server-side nearest-first pagination.

## Examples

If you would like to try out the features, refer to the example project.

## Development

Run the package checks with:

```shell
flutter pub get
flutter analyze lib test
flutter test
```

The compatibility workflow tests representative Firestore and RxDart versions, the minimum supported Flutter SDK, and the latest stable Flutter SDK. It also builds the example for Android and iOS. See the [Firestore emulator test](https://github.com/kosukesaigusa/geoflutterfire_plus/tree/main/tool/firestore_emulator_test) for the query integration test.

For package releases, see the [release guide](https://github.com/kosukesaigusa/geoflutterfire_plus/blob/main/.github/RELEASING.md).

[version-badge]: https://img.shields.io/pub/v/geoflutterfire_plus.svg
[package]: https://pub.dartlang.org/packages/geoflutterfire_plus
[license-badge]: https://img.shields.io/github/license/KosukeSaigusa/geoflutterfire_plus.svg
[license]: https://github.com/KosukeSaigusa/geoflutterfire_plus/blob/master/LICENSE
[prs-badge]: https://img.shields.io/badge/PRs-welcome-brightgreen.svg?style=flat-square
