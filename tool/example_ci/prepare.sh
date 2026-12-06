#!/usr/bin/env bash
set -euo pipefail

cp tool/example_ci/firebase_options.dart example/lib/firebase_options.dart
cp tool/example_ci/secret.properties example/android/secret.properties
cp tool/example_ci/google-services.json example/android/app/google-services.json
cp tool/example_ci/Environment.swift example/ios/Runner/Environment.swift
cp tool/example_ci/GoogleService-Info.plist example/ios/Runner/GoogleService-Info.plist
