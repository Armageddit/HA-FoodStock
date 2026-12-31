# FoodStock Mobile

Android-App (Flutter) für FoodStock. Sie spricht ausschließlich die REST-API des Backends an.

```bash
cd mobile
flutter pub get
flutter analyze
flutter test
flutter build apk --release --split-per-abi
```

Die Versionsnummer steht an zwei Stellen und muss an beiden gleich sein:
`pubspec.yaml` und `lib/core/app_version.dart`.

Die Backend-Adresse wird in der App eingestellt und gespeichert. Der Vorgabewert steht in
`lib/services/api_config.dart`.

## Aufbau

| Ordner | Inhalt |
| --- | --- |
| `lib/scan/` | Kamera, Barcode- und MHD-Erkennung, ohne Oberfläche |
| `lib/services/` | Zugriffe auf das Backend |
| `lib/models/` | Datenformate des Backends (`*.g.dart` erzeugt `dart run build_runner build`) |
| `lib/ui/` | Seiten, gemeinsame Bausteine in `lib/ui/widgets/` |

### Regeln für die Kamera

- Es gibt nur ein Kamera-Paket (`camera`) und nur einen Besitzer: `ScanCamera`. Zwei Pakete
  gleichzeitig (früher `mobile_scanner` und `camera`) haben sich gegenseitig blockiert.
- Seiten rufen nur `start()` und `stop()` auf. `ScanCamera` öffnet und schließt nacheinander,
  bemerkt ausbleibende Bilder und startet die Kamera dann selbst neu.
- `takePicture()` wird nicht benutzt, weil die Aufnahme auf Samsung-Geräten hängen blieb.
  Ein „Foto“ ist das aktuelle Bild aus dem laufenden Bildstrom.
- Ausgewertet wird genau der sichtbare Rahmen. Ein erkanntes MHD wird nie ohne Bestätigung gebucht.

## Test gegen ein echtes Backend

`test/backend_contract_test.dart` prüft alle Aufrufe der App gegen ein lokal gestartetes Backend
mit leerer Testdatenbank. Ohne die Variablen wird er übersprungen. Er schreibt Testdaten und
lehnt deshalb alles außer `localhost` ab.

```bash
FOODSTOCK_TEST_URL=http://127.0.0.1:8055 FOODSTOCK_TEST_USER=... FOODSTOCK_TEST_PASSWORD=... \
  flutter test test/backend_contract_test.dart
```
