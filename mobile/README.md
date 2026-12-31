# FoodStock Mobile

Android-App (Flutter) für FoodStock. Sie spricht ausschließlich die REST-API des Backends an.

```bash
cd mobile
flutter pub get
flutter analyze
flutter test test/widget_test.dart test/model_tests.dart
flutter build apk --release --split-per-abi
```

`model_tests.dart` muss ausdrücklich genannt werden, weil `flutter test` ohne Angabe nur
Dateien mit der Endung `_test.dart` ausführt.

Die Versionsnummer steht an zwei Stellen und muss an beiden gleich sein:
`pubspec.yaml` und `lib/core/app_version.dart`.

Die Backend-Adresse ist in `lib/services/api_config.dart` voreingestellt.
