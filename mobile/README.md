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
- Barcodes werden bei 1× fast im ganzen Bild gesucht, das MHD bei 2× in einem schmalen Rahmen.
- Bei mehreren Barcodes zählt der in der Bildmitte. Liegt dort keiner, fragt die App nach
  (`BarcodeVote`), sie rät nie.
- Am Bildrand gilt für das MHD ein Schutzrahmen (`joinWords`): Ein Datum ohne oder mit einstelligem
  Tag zählt nur, wenn daneben Platz für die fehlenden Ziffern wäre. „Daneben“ richtet sich nach der
  Schrift, auch auf einer gedrehten Packung. Schräge Zeilen zählen nicht.
- Bei mehreren Daten zählt „MHD“ oder „haltbar“ mehr als ein bloßes „bis“. Bleibt offen, welches das
  Herstelldatum ist, wird nichts erkannt. Echte Aufdrucke dazu stehen in
  `test/scan/date_prints_test.dart`, neue Fehlerfälle gehören dorthin.
- Ein Datum von heute oder früher könnte das Herstelldatum sein, dessen MHD noch nicht im Bild ist
  (`MaybeMade`). Steht „MHD“ nicht direkt davor, zählt es erst, wenn das Bild ruhig steht (`StillWatch`).
- Ausgewertet wird genau der sichtbare Rahmen. Ein erkanntes MHD wird nie ohne Bestätigung gebucht.

## Test gegen ein echtes Backend

`test/backend_contract_test.dart` prüft alle Aufrufe der App gegen ein lokal gestartetes Backend
mit leerer Testdatenbank. Ohne die Variablen wird er übersprungen. Er schreibt Testdaten und
lehnt deshalb alles außer `localhost` ab.

```bash
FOODSTOCK_TEST_URL=http://127.0.0.1:8055 FOODSTOCK_TEST_USER=... FOODSTOCK_TEST_PASSWORD=... \
  flutter test test/backend_contract_test.dart
```

## Gerätetest

`integration_test/device_test.dart` prüft auf einem angeschlossenen Handy die echte Kamera, die
Erkennung mit künstlich erzeugten Bildern und den ganzen Ablauf gegen das lokale Test-Backend.
Mit `-P appIdSuffix=.test` entsteht eine eigene App. Die installierte App und ihre Anmeldung
bleiben unberührt. Nicht `flutter test integration_test` ohne diesen Zusatz benutzen: Das
deinstalliert am Ende die normale App.

```bash
flutter build apk --release --target-platform android-arm64 -t integration_test/device_test.dart \
  -P appIdSuffix=.test --dart-define=FOODSTOCK_TEST_URL=http://127.0.0.1:8055 \
  --dart-define=FOODSTOCK_TEST_USER=... --dart-define=FOODSTOCK_TEST_PASSWORD=...
adb reverse tcp:8055 tcp:8055
adb install -r build/app/outputs/flutter-apk/app-release.apk
adb shell pm grant com.foodstock.foodstockmobile.test android.permission.CAMERA
adb shell am start -n com.foodstock.foodstockmobile.test/com.foodstock.foodstockmobile.MainActivity
adb logcat -s flutter
```
