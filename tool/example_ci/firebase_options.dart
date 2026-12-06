import 'package:firebase_core/firebase_core.dart';

class DefaultFirebaseOptions {
  static const currentPlatform = FirebaseOptions(
    apiKey: 'demo-key',
    appId: '1:123456789:android:demo',
    messagingSenderId: '123456789',
    projectId: 'demo-geoflutterfire-compat',
  );
}
