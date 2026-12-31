# Spec t_full_image_ocr — Gesamtes Bild auswerten statt ROI-Crop für System-Kamera

## 1. Befund (User, S25 Ultra / Android 16)

1. System-Kamera (Fotografieren über native Android-Kamera, `image_picker`) funktioniert — Aufnahme + OCR laufen.
2. Kritikpunkt: Beim Fotografieren mit der System-Kamera ist der ROI-Zielrahmen (80 % Breite, ~29 % Höhe, zentriert) in der **nativen Samsung-Kamera-App unsichtbar**. Der Nutzer sieht nicht, welcher Bildbereich ausgewertet wird → Verwirrung / Gefahr von abgeschnittenem Text.
3. Anforderung des Nutzers: „Dann lieber das gesamte Bild auswerten."

## 2. Analyse von `lib/ui/ocr_testbench_page.dart`

### 2.1 Wie das Bild an `_processImageForOcr()` übergeben wird

- **Embedded In-App-Kamera** (`_takePhoto()`, Zeilen 146–163):
  ```dart
  final image = await _controller!.takePicture().timeout(...);
  await _processImageForOcr(File(image.path));
  ```
- **System-Kamera (native Kamera, image_picker)** (`_takePhotoWithSystemCamera()`, Zeilen 205–240):
  ```dart
  final picker = ImagePicker();
  final XFile? photo = await picker.pickImage(
    source: ImageSource.camera,
    maxWidth: 1920, maxHeight: 1080, imageQuality: 85,
  );
  await _processImageForOcr(File(photo.path));
  ```
- **Beide Pfade enden exakt in derselben Methode**: `_processImageForOcr(File imageFile)` (Zeilen 242–305). Das Bild wird **unmittelbar** als `File` übergeben — es gibt keine separate Vorverarbeitung, kein Crop vor dem Aufruf, keine Metadata-Übermittlung über die Quelle.

### 2.2 Wo das Pixel-Cropping auf den ROI-Ausschnitt stattfindet

Im Body von `_processImageForOcr()` (Zeilen 242–305), **nach** der EXIF-Orientierungskorrektur:

```dart
// ROI berechnen (wie ScanPage): 80% Breite, ~29% Höhe, zentriert
final roiLeft     = (imgw * 0.10).round();
final roiWidth    = (imgw * 0.80).round();
final roiHeight   = (imgh * 0.29).round();
final roiTop      = (imgh - roiHeight).round() ~/ 2;
final cropped = img.copyCrop(fixed, x: roiLeft, y: roiTop,
                             width: roiWidth, height: roiHeight);
final croppedPath = '${tempDir.path}/ocr_crop_${DateTime.now().millisecondsSinceEpoch}.png';
final croppedBytes = img.encodePng(cropped);
await File(croppedPath).writeAsBytes(croppedBytes);
// ML Kit
final inputImage = InputImage.fromFilePath(croppedPath);
```

**Root Cause:** Der Blind-Crop ist **hardcodiert und quellenunabhängig**. Weder `_takePhoto()` noch `_takePhotoWithSystemCamera()` können einen Vollbildmodus wählen, weil sie nur den Dateipfad übergeben. Die Quelle (`image_picker` vs. `CameraController`) geht beim Übergang verloren.

### 2.3 Folgeeffekte im UI-Teil

- Vorschau zeigt **nur** das zugeschnittene Bild (`_croppedImagePath`, Zeilen 477–495, Label „ROI-Zugeschnittenes Bild (MHD-Zone)" mit `Icons.crop`).
- Debug-Info zeigt „Vorher" (_beforeW/_beforeH = Original) und „Nachher" (_afterW/_afterH = Cropped) — damit ließe sich der Modus sogar rückwirkend anzeigen, ist aber aktuell nicht im UI gebunden.

## 3. Design-Entscheidung

### 3.1 Warum keine Unterscheidung „nur bei image_picker" ohne Flag

`ImagePicker.pickImage(source: ImageSource.camera)` liefert **keine Quelle-Metadaten** und keine ROI-Informations. Eine implizite Logik „wenn image_picker → Full Frame" wäre schwer testbar, verhaltensabhängig und bricht, falls zukünftig auch andere Quellen (`Gallery`, `CameraX`) in dieselbe Pipeline laufen.

### 3.2 Entscheidung: explizites Flag, Default pro Quelle

- Neue Option `bool fullImageMode` an `_processImageForOcr(File imageFile, {bool fullImageMode = false})`.
- **Default `false`** (bestehende ROI-Logik) → sichert backward compatibility für Embedded-Kamera und alle zukünftigen Pfade.
- **System-Kamera-Pfad ruft auf mit `fullImageMode: true`**.
- **Embedded-Kamera-Pfad** (`_takePhoto`) ruft mit `fullImageMode: false` (oder weggelassen, Default) → kein Funktionsänderung gegenüber aktuell.

### 3.3 UI: Toggle „Gesamtes Bild auswerten" (empfohlen)

Da die Seite ein **Testlabor** ist und beide Modi diagnostischen Wert haben, wird ein `SwitchListTile`/Toggle hinzugefügt:

- **Standard (neue Installation)**: `fullImageMode = true` für die System-Kamera, da dies die Nutzer-Anforderung direkt erfüllt und auf System-Kamera kein ROI-Rahmen sichtbar ist.
- Toggle erlaubt Wechsel zwischen:
  - „Gesamtes Bild auswerten" (Full Frame, kein Crop)
  - „Ausschnitt (ROI)" (80 % Breite / 29 % Höhe, wie bisher)
- Persistenz über `SharedPreferences` (`ocr_full_image_mode`), optional getrennt pro Quelle; mindestens global.

**Alternativ Option B (nur Default ändern):** System-Kamera immer Full Frame, Embedded immer ROI, ohne Toggle. Diese Option ist im Code einfacher, aber weniger flexibel und liefert weniger Diagnose-Information. Sie wird als fallback für den Fall gewählt, dass der Nutzer später kein Toggle in der UI will.

## 4. Spezifikation der Implementierung

### 4.1 Änderung `_processImageForOcr()` (Zeilen 242–305)

```dart
Future<void> _processImageForOcr(
  File imageFile, {
  bool fullImageMode = false,
}) async {
  ...
  // ROI berechnen (wie ScanPage): 80% Breite, ~29% Höhe, zentriert
  final roiLeft = (imgw * 0.10).round();
  final roiWidth = (imgw * 0.80).round();
  final roiHeight = (imgh * 0.29).round();
  final roiTop = (imgh - roiHeight).round() ~/ 2;

  final cropped;
  if (fullImageMode) {
    cropped = fixed;
  } else if (roiWidth <= 0 || roiHeight <= 0) {
    throw Exception('Ungültige ROI');
  } else {
    cropped = img.copyCrop(fixed, x: roiLeft, y: roiTop,
                           width: roiWidth, height: roiHeight);
    if (cropped.width <= 0 || cropped.height <= 0)
      throw Exception('Crop ungültig');
  }
  final croppedPath = ...;      // bei Full Frame: Kopie des Originals (gleiche Pfade/Logik)
  final croppedBytes = img.encodePng(cropped);
  ...
  final inputImage = InputImage.fromFilePath(croppedPath);
  ...
  setState(() {
    _afterW = cropped.width;
    _afterH = cropped.height;
  });
}
```

- Bei `fullImageMode = true` wird **das orientierungskorrigierte Originalbild** (nicht weiter bearbeitet) an ML Kit übergeben. Keine Blind-Crop-Operation, keine ROI-Randwerte.
- Pfade/Temp-Datei bleiben identisch, damit die bestehende ML-Kit-Pipeline (InputImage.fromFilePath) unverändert arbeitet.
- EXIF-Orientation-Bake bleibt erhalten (wichtig: Android liefert oft 90°).

### 4.2 Aufrufstellen

- `_takePhotoWithSystemCamera()` (Zeile 226):
  ```dart
  await _processImageForOcr(File(photo.path), fullImageMode: true);
  ```
- `_takePhoto()` (Zeile 163):
  ```dart
  await _processImageForOcr(File(image.path)); // Default false, ROI bleibt
  ```
- Falls `lib/ui/mhd_ocr_page.dart` später dieselbe OCR-Pipeline nutzt (bisher Mock/ScanService), dort ebenfalls `fullImageMode`-Parameter bereitstellen.

### 4.3 UI-Erweiterung (Testlabor)

Vor der Steuerleiste (nach der Kamera-Card, ca. Zeile 456) einen Modus-Switch einfügen:

```dart
SwitchListTile(
  title: const Text('Gesamtes Bild auswerten'),
  subtitle: const Text('Full Frame statt ROI-Zuschnitt (Standard bei System-Kamera)'),
  value: _fullImageMode,
  onChanged: (v) => setState(() => _fullImageMode = v),
),
```

- State-Variablen: `bool _fullImageMode = true;` und `String? _croppedImagePath` bleibt erhalten (bei Full Frame zeigt es das Originalbild — Label sollte dann kontextuell wechseln, z.B. „Ausgewertetes Bild" / „ROI-Zugeschnittenes Bild").
- Persistenz (optional): `_loadFullImagePref()` / `_saveFullImagePref()` über `SharedPreferences` (`ocr_full_image_mode`, bool).
- Bei Full Frame das Bild im Vorschau-Card zeigen (`Image.file(File(_croppedImagePath!))`) — unverändert wie bisher, da der „cropped" Pfad nun das Original ist.
- Debug-Info „Nachher"-Dimensionen zeigen dann die Originalgröße (Konsistenz: _beforeW == _afterW, _recognitionMs steigt merklich).

### 4.4 Label/Icon-Anpassung

- Icon `Icons.crop` im Vorschau-Card ist bei Full Frame irreführend → bei `fullImageMode` auf `Icons.image` (oder kein Icon) wechseln; Titel: „Ausgewertetes Bild (Volles Format)".
- Optional: Hinweiszeile bei Full Frame anzeigen: „Kein Crop — gesamtes Foto wird von ML Kit erkannt."

## 5. Erwartete Effekte & Testkriterien

| Kriterium | ROI-Modus (Default) | Full-Image-Modus (System-Kamera) |
|---|---|---|
| Bildgröße vor/nach OCR | _afterW/_afterH < _beforeW/_beforeH | _afterW == _beforeW (identisch) |
| An ML Kit übergebenes Bild | 80 % × 29 % Zentralausschnitt | Vollbild (≤ 1920 × 1080) |
| Erkennungsergebnis | nur Text im Zentrum | gesamter Bildinhalt (mehr Text, inkl. Ränder) |
| Erkennungszeit | kürzer | deutlich länger (größerer Input) |
| Vorschau | zugeschnittener Ausschnitt | vollständiges Foto |

**Qualitätssicherung:**
- OCR-Ergebnis bei Full Frame darf **nicht** durch blindes Crop abgeschnitten werden; Testbild mit Text am oberen/unteren Rand muss vollständig erkannt werden.
- Erkennungszeit dokumentieren (ms) — bei Full Frame typischerweise 2–4× länger; kein Timeout-Einbruch unter 5 s.
- EXIF-Drehung (90°) auch im Full-Image-Modus korrigiert → Bild aufrechter Anzeige, keine Quer-OCR.
- UI-Toggle schaltet sofort: ROI → Full Frame → ROI, OCR-Resultate aktualisieren sich ohne Neustart der Seite.

## 6. Risiken & Randbedingungen

- **Performance:** Vollbild-OCR ist rechenintensiver; bei großen Bildern kann Erkennungszeit und Akkuverbrauch steigen. Ggf. `maxWidth/maxHeight` auf 1920×1080 belassen (wie `image_picker` bereits setzt), kein Uncropped-HighRes.
- **ML Kit Genauigkeit:** Mehr Bildinhalt ≠ bessere Erkennung; Randbereiche (Hintergrund, Verpackungsränder) können Rauschen erhöhen. Resultate im Testlabor separat protokollieren.
- **ScanPage/ScanService:** Diese Spezifikation betrifft **nur** die isolierte Testumgebung `OcrTestbenchPage` (`ocr_testbench_page.dart`). Der produktive Pfad `lib/ui/scan_page.dart` (`_showOcrDebug`, ROI-Crop in der Scan-Pipeline) wird **nicht** berührt — hier müsste ein separater Task die Full-Image-Option ggf. später auf den Produktivpfad übertragen.
- **MhdOcrPage:** Nutzt bisher `ScanService.scanImage` + Mock-Text; wenn dort später dieselbe Pixel-OCR-Pipeline eingebunden wird, muss dort ebenfalls `fullImageMode` unterstützt werden.

## 7. Ablage

- Spezifikationsdatei: `spec_t_full_image_ocr.md`
- Betroffene Quelldatei (nur lesehaft): `lib/ui/ocr_testbench_page.dart`
- Keine Produktivcode-Änderung in dieser Task — Implementierung folgt in eigenem Task mit Freigabe.
