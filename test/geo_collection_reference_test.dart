import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geoflutterfire_plus/geoflutterfire_plus.dart';

void main() {
  group('GeoCollectionReference writing methods', () {
    late _RecordingDocumentReference<Object> document;
    late _RecordingCollectionReference<Object> collection;
    late GeoCollectionReference<Object> reference;

    setUp(() {
      document = _RecordingDocumentReference<Object>();
      collection = _RecordingCollectionReference<Object>(document);
      reference = GeoCollectionReference<Object>(collection);
    });

    test('add forwards the data and returns the created reference', () async {
      final data = {'field': 'value'};

      final result = await reference.add(data);

      expect(result, same(document));
      expect(collection.calls, hasLength(1));
      expect(collection.calls.single.memberName, #add);
      expect(collection.calls.single.positionalArguments, [data]);
    });

    test('set forwards the id, data, and options', () async {
      final data = {'field': 'value'};
      final options = SetOptions(merge: true);

      await reference.set(id: 'documentId', data: data, options: options);

      expect(collection.calls.single.memberName, #doc);
      expect(collection.calls.single.positionalArguments, ['documentId']);
      expect(document.calls.single.memberName, #set);
      expect(document.calls.single.positionalArguments, [data, options]);
    });

    test('updatePoint writes the geopoint and geohash', () async {
      const geopoint = GeoPoint(35.681236, 139.767125);

      await reference.updatePoint(
        id: 'documentId',
        field: 'geo',
        geopoint: geopoint,
      );

      expect(collection.calls.single.memberName, #doc);
      expect(collection.calls.single.positionalArguments, ['documentId']);
      expect(document.calls.single.memberName, #update);
      expect(document.calls.single.positionalArguments, [
        {
          'geo': {'geopoint': geopoint, 'geohash': 'xn76urx66'},
        },
      ]);
    });

    test('delete forwards the id to the collection reference', () async {
      await reference.delete('documentId');

      expect(collection.calls.single.memberName, #doc);
      expect(collection.calls.single.positionalArguments, ['documentId']);
      expect(document.calls.single.memberName, #delete);
    });
  });
}

// ignore: subtype_of_sealed_class
class _RecordingCollectionReference<T> implements CollectionReference<T> {
  _RecordingCollectionReference(this.document);

  final DocumentReference<T> document;
  final List<Invocation> calls = [];

  @override
  dynamic noSuchMethod(final Invocation invocation) {
    calls.add(invocation);
    if (invocation.memberName == #add) {
      return Future<DocumentReference<T>>.value(document);
    }
    if (invocation.memberName == #doc) {
      return document;
    }
    return super.noSuchMethod(invocation);
  }
}

// ignore: subtype_of_sealed_class
class _RecordingDocumentReference<T> implements DocumentReference<T> {
  final List<Invocation> calls = [];

  @override
  dynamic noSuchMethod(final Invocation invocation) {
    calls.add(invocation);
    if (invocation.memberName == #set ||
        invocation.memberName == #update ||
        invocation.memberName == #delete) {
      return Future<void>.value();
    }
    return super.noSuchMethod(invocation);
  }
}
