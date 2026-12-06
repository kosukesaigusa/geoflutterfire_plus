# Firestore emulator test

This package tests the public query API against a local Firestore emulator in Chrome. The `demo-geoflutterfire-compat` project and its Firebase options are used only for the emulator.

Install Flutter, Java 21, Chrome, and the Firebase CLI. Then run:

```shell
flutter pub get
firebase emulators:exec --only firestore --project demo-geoflutterfire-compat \
  'flutter test --platform chrome --no-pub --no-test-assets'
```
