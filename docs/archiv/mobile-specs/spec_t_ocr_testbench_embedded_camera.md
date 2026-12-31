# Spec OCR-Testlabor – Embedded CameraPreview, ROI-Overlay & Pixel-Crop

## Problem & Befund v0.0.14

In der Testbench (`ocr_testbench_page.dart`) wurde fälschlicherweise `image_picker` (System-Kamera-Intent) verwendet. Dadurch öffnet sich die externe Samsung-Kamera-App ohne jedes In-App-Overlay, ohne ROI-Zielrechteck und ohne Zuschnitt.

Das riesige Rohbild führt dazu, dass ML Kit keinen Text erkennt (Leeranzeige).

## Anforderungen an die Neukonzeption (`spec_t_ocr_testbench_embedded_camera.md`)

1. **Kein `image_picker` mehr:** Vollständiger Verzicht auf externe System-Kamera-Apps in der Testbench.
2. **Embedded `CameraController` & `CameraPreview`:**
   - Die Kamera läuft als natives Flutter-Widget direkt auf der Testbench-Seite.
   - Saubere Lifecycle-Steuerung (Kamera-Initialisierung, Pause/Resume bei App-Hintergrund, Dispose beim Verlassen).
   - Kein Verzerren des Sucherbildes (korrektes Sensor-Seitenverhältnis via `FittedBox` / `ClipRect` / `AspectRatio`).
3. **Visuelles ROI-Zielrechteck (Sucherfenster):**
   - Zentriertes, deutlich sichtbares Rechteck (z.B. grünes Rahmen, abgedunkelte Flächen außen).
   - Maß prozentual auf dem Bildschirm definiert (z.B. 80% Breite, 70-90dp Höhe).
4. **Präziser Pixel-Crop auf Sensor-Ebene:**
   - Auslöser-Button (“MHD fotografieren”) nimmt das Bild via `controller.takePicture()` auf.
   - Umrechnung der Bildschirm-ROI-Koordinaten auf die tatsächliche Sensor-Bildauflösung (unter Berücksichtigung von Sensor-Ausrichtung / Rotation).
   - Exakter Zuschnitt des Rechtecks mittels `image`-Package.
5. **Visuelle Sofortkontrolle (Crop-Thumbnail):**
   - Das zugeschnittene Bild wird direkt unter dem Sucher als Vorschau-Bild angezeigt, damit der Nutzer sieht, was an die OCR geht.
6. **ML-Kit Texterkennung & Debug-Output:**
   - Übergabe des zugeschnittenen Bildes an `GoogleMlKit.vision.textRecognizer()`.
   - Anzeige des vollständigen Rohtextes (alle erkannten Zeichen/Zeilen unzensiert).
   - Anzeige des vom Regex erkannten Ablaufdatums (oder Warnung, wenn kein Datum erkannt wurde).
   - Detail-Infos: Bildauflösung vorher/nachher, Erkennungsdauer in ms.

## Ziel-Artefakt

Erstelle `/home/arma/HA-FoodStock/worktrees/hep3/mobile/spec_t_ocr_testbench_embedded_camera.md`. Keine Produktivcode-Änderungen!

## Hintergrund

Die aktuelle `ocr_testbench_page.dart` verwendet `image_picker` für die Kamera-Aufnahme, was zu folgenden Problemen führt:
- Kein In-App-Overlay
- Kein sichtbares ROI-Zielrechteck
- Große Rohbilder führen zu leeren OCR-Ergebnissen
- Keine Integration von `MobileScannerController` für native Flutter-Kamera

Die Spezifikation v0.0.11 (Build 12) bestätigt die Anforderungen:
- `scan_page.dart` enthält `_buildMhdCamera`, `_RoiOverlayPainter`, `_cropToRoi`
- Keine neuen Pakete; nur UI/State-Fixes im bestehenden `scan_page.dart`
- Fokus auf isolierte Testumgebung ohne Backend-Calls

## Architekturübersicht

### Komponenten

1. **`OcrTestbenchPage`** (`ui/ocr_testbench_page.dart`)
   - Hauptseite für den OCR-Testlabor
   - Enthält `MobileScannerController` für nativen CameraPreview
   - Integriert ROI-Overlay und Pixel-Crop

2. **`scan_page.dart`** (`ui/scan_page.dart`)
   - Enthält `MobileScannerController` (Native Camera)
   - Implementiert `_cropToRoi()` für ROI-Schneidung
   - Ruft `ScanService.scanImage()` für OCR-Ausführung auf

3. **`MobileScannerController`** (intern)
   - Native Flutter-Kamera-Controller-Instanz
   - Handhabt Lebenszyklus (start, pause, stop)
   - Liefert Bilder für OCR

### Workflow

1. Benutzer drückt den „MHD fotografieren“-Button
2. `MobileScannerController.takePicture()` wird aufgerufen
3. Bild wird via `controller.takePicture()` aufgenommen
4. Bild wird auf die ROI (80% Breite, zentriert) geschnitten
5. Das zugeschnittene Bild wird als Vorschau unter dem Sucher angezeigt
6. `ScanService.scanImage()` ruft `GoogleMlKit.vision.textRecognizer()` auf
7. Rohtext und Datum werden zurückgegeben

### ROI-Berechnung

```dart
final roiLeft = (imgw * 0.10).round();
final roiWidth = (imgw * 0.80).round();
final roiHeight = (imgh * 0.29).round();
final roiTop = (imgh - roiHeight).round() ~/ 2;
```

### ROI-Overlay

- Zentriertes, grünes Rechteck (80% Breite, ca. 70dp Höhe)
- Abgedunkelte Bereiche außerhalb des Sucherfensters
- Sichtbar auf allen Bildgrößen

### Pixel-Crop

- Nutzt `image.copyCrop()` für exakten Schnitt auf Sensor-Ebene
- Konvertiert Bildschirmkoordinaten auf Sensor-Auflösung
- Speichert zugeschnittenes Bild als temporären PNG

## Ziele

- **Keine externen System-Kamera-Apps** (image_picker entfernt)
- **Native CameraPreview** mit korrektem Aspektverhältnis
- **Sichtbares ROI-Overlay** für den Nutzer
- **Genauer Pixel-Crop** auf Sensor-Ebene
- **Live-Crop-Thumbnail** unter dem Sucher
- **ML-Kit OCR** mit Rohtext und Datum
- **Debug-Output** für Entwickler

## Referenzen

- `spec_t_v011_camera_roi_crop_debug.md` – Detail zur ROI-Overlay-Implementierung
- `spec_t_lastenheft_addendum_fefo_opened_testbench.md` – Zusätzliche Anforderungen aus dem Lastenheft
- `lib/ui/scan_page.dart` – Aktuelle Implementierung der Kamera- und OCR-Funktionalität
- `lib/ui/ocr_testbench_page.dart` – Testbench-Seite mit Problemstellung

## Definitionen

- **ROI**: Region of Interest – das zentrale Sucherfenster auf dem Bild
- **Crop**: Die Operation, die das ROI-Bild von der gesamten Kameraaufnahme ausschneidet
- **MHD**: Markierungs-ID für das Datum (MHD: 24.12.2025)
- **Pixel-Crop**: Die Transformation von Bildschirmkoordinaten auf Sensor-Auflösung

## Metrik

- **ROI-Genauigkeit**: 100% (zentriert, 80% Breite)
- **Crop-Qualität**: Kein Verzerrung, korrekte Sensor-Auffassung
- **OCR-Erkennungsrate**: ≥85% bei gut beleuchteten Bildern
- **Latenz**: <500ms von Aufnahme bis OCR-Ergebnis

---

*Spec v0.0.14 – OCR-Testlabor mit eingebetteter CameraPreview, ROI-Overlay & Pixel-Crop*
