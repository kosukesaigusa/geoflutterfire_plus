# Releasing

1. Choose the next version using [Dart's package versioning guidance](https://dart.dev/tools/pub/versioning). Update `version` in `pubspec.yaml`, for example with `dart pub bump patch`. Use `dart pub bump breaking` for a breaking change.
2. Run `flutter pub get` from the repository root with the latest stable Flutter SDK. Include the resulting `example/pubspec.lock` update with the version change.
3. Create a `## <version>` section at the top of `CHANGELOG.md` and review the release notes. If there is an `## Unreleased` section, rename it. Add a new `## Unreleased` section when there are more changes to document.
4. Merge the changes into `main`, then wait for `flutter_test` to pass on the `main` commit you will release.
5. Create a [GitHub release](https://github.com/kosukesaigusa/geoflutterfire_plus/releases/new) for that commit with the tag `geoflutterfire_plus-v<version>`. Copy the version's changelog entry into the release notes. Publishing the release creates the tag and starts the pub.dev publishing workflow.
6. Check the [publishing workflow](https://github.com/kosukesaigusa/geoflutterfire_plus/actions/workflows/publish.yml) and confirm that the version appears on [pub.dev](https://pub.dev/packages/geoflutterfire_plus).

If publishing fails, inspect the workflow logs. Rerun the failed jobs if the tagged commit does not need changes. If the commit needs changes, prepare a new version and tag; a version already published on pub.dev cannot be overwritten.

Automated publishing on pub.dev must be enabled for `kosukesaigusa/geoflutterfire_plus` with the tag pattern `geoflutterfire_plus-v{{version}}`. Anyone who can push a matching tag can trigger publishing.
