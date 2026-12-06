# geoflutterfire_plus example 🌍

A example project of geoflutterfire_plus.

## Prerequisites

```plain
Dart: '>=3.3.0 <4.0.0'
Flutter: '>=3.19.0'
```

The Android and iOS example builds require Flutter 3.50 or later. The Android build targets API level 24 or later, and the iOS build uses Swift Package Manager for Firebase dependencies.

## Getting Started

If you would like to clone and debug this example project, run this command on example project root:

```shell
flutterfire configure
```

If `flutterfire` command is not available, see [official documentation](https://firebase.flutter.dev/docs/cli/).

This example depends on [google_maps_flutter](https://pub.dev/packages/google_maps_flutter) package and requires Google Maps API key.

Add `ios/Runner/Environment.swift` and `android/secret.properties` by yourself.

```swift
import Foundation

struct Env {
  static let googleMapApiKey = "your-api-key-here"
}
```

```properties
googleMap.apiKey=your-api-key-here
```
