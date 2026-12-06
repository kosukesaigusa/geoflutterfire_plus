# Changelog

## Unreleased

* Fix radius searches that missed locations near geohash boundaries, high latitudes, and the antimeridian.
* Correct neighboring geohashes across the antimeridian and poles.
* **Breaking:** Strict radius filtering now uses unrounded distances without an additional buffer; non-strict results can also change with the new search ranges.
* Add a global result limit and support additional Firestore ordering with geohash range filters.
* Add `GeoQuery` for collection-group searches, root-level geohashes, and rectangular bounds.
* **Breaking:** `GeoDocumentSnapshot.distanceFromCenterInKm` now reports the unrounded distance.
* **Breaking:** Geohash searches now use range filters; existing Firestore indexes and security rules may need adjustment.
* **Breaking:** Remove the testing-only `geoQuery` method and `rangeQueryEndAtCharacter` constructor parameter.
* **Breaking:** `queryBuilder` must return a non-null `Query`.

## 0.1.0

* **Breaking:** Require Dart 3.3.0 and Flutter 3.19.0 or later.
* Support `cloud_firestore` 4.17.5 through 7.x and `rxdart` 0.27.x through 0.28.x.
* Remove generated test mocks and their code-generation dependencies.

## 0.0.34

* Fix `geoQuery` to apply `geohash` `orderBy` before `queryBuilder` (thanks to [@radvansky-tomas](https://github.com/radvansky-tomas)).

## 0.0.33

* Update dependency package versions.

## 0.0.32

* Update dependency package versions.

## 0.0.31

* Update dependency package versions.

## 0.0.30

* Update dependency package versions.

## 0.0.29

* Update dependency package versions.

## 0.0.28

* Update dependency package versions.

## 0.0.27

* Update dependency package versions.

## 0.0.26

* Update dependency package versions.

## 0.0.25

* Remove fake_cloud_firestore from dependency.
* Update rxdart dependency version.

## 0.0.24

* Improve `isCacheFirst` option in `GeoCollectionReference` class `fetchWithin` method (thanks to [@Kurczaak](https://github.com/Kurczaak)).

## 0.0.23

* Add `isCacheFirst` option to `GeoCollectionReference` class `fetchWithin` method (thanks to [@Kurczaak](https://github.com/Kurczaak)).

## 0.0.22

* Update dependency package versions.
* Update example.

## 0.0.21

* Update dependency package versions.

## 0.0.20

* Update dependency package versions.

## 0.0.19

* Update dependency package versions.

## 0.0.18

* Update dependency package versions.

## 0.0.17

* Update dependency package versions.

## 0.0.16

* Update dependency package versions.

## 0.0.15

* Allow to specify `geohash` field name (thanks to [@iabdousd](https://github.com/iabdousd)).
* Update dependency package versions.

## 0.0.14

* Update dependency package versions.

## 0.0.13

* Update dependency package versions.

## 0.0.12

* Update dependency package versions.

## 0.0.11

* Update Flutter/Dart SDK to the currently latest version.
* Update all_lint_rules.yaml and refactor related codes.

## 0.0.10

* Update README.md
* Add using GeoFlutterFire2 example for smooth comparison.

## 0.0.9

* Update dependency package versions.

## 0.0.8

* Fix a bug by removing duplicated Geohash when the given detecting radius is too big.

## 0.0.7

* Refactor `neighborGeohashesOf` method related codes
* Add unit tests and achieved 100% coverage in `geo_fire_point.dart`, `math.dart`, and `utils.dart`.

## 0.0.6

* Update README.md

## 0.0.5

* Update `GeoCollection.set` methods `SetOptions` parameter.
* Update README.md.

## 0.0.4

* Enables to specify whether to return geo query stream as broadcast.
* Refactor `GeoFirePoint` class.

## 0.0.3

* Fix a typo in pubspec.yaml homepage URL.

## 0.0.2

* Refactors
* Update README.md

## 0.0.1

* Initial release
