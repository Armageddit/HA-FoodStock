# Spezifikation: Fix Live-CameraPreview Rendering (ocr_testbench_page.dart)

**Task ID:** `t_b6f185a4`  
**Autor:** Hermine (Technical Lead)  
**Ziel-Datei:** `lib/ui/ocr_testbench_page.dart` (Workspace: `/home/arma/HA-FoodStock/worktrees/hep3/mobile`)  
**Status:** Anweisungen für Hephaistos (Keine Codeänderung durch Hermine, nur Spezifikation)  

---

## 1. Problemstellung & Befund (Samsung S9+ / Android)

* **Symptom:** Beim Öffnen des OCR-Testlabors (`ocr_testbench_page.dart`) bleibt der Sucher-Kasten schwarz/grau/leer. Das Auslösen per Button (`takePicture()`) erzeugt jedoch ein echtes Foto, schneidet den ROI-Bereich zu und führt erfolgreich die OCR-Erkennung per ML Kit durch.
* **Diagnose:** Das Problem betrifft ausschließlich das **UI-Rendering des Live-Suchers (`CameraPreview`)** in Flutter, nicht die native Kamera-Hardware oder den OCR-Pipeline-Ablauf.

---

## 2. Ursachenanalyse (Root Cause Analysis)

### 2.1 Hauptursache: Unbeschränkte Layout-Messung & 0x0 Pixel Collapse
In `ocr_testbench_page.dart` (Zeilen 250–257) ist die Preview wie folgt verschachtelt:
```dart
AspectRatio(
  aspectRatio: 1 / _controller!.value.aspectRatio,
  child: ClipRect(
    child: FittedBox(
      fit: BoxFit.cover,
      child: CameraPreview(_controller!, key: ValueKey('preview_${_controller!.cameraId}')),
    ),
  ),
)
```
1. **Layout-Mechanik von `FittedBox`:** `FittedBox` misst sein direktes Child (`CameraPreview`) mit **unbeschränkten Layout-Constraints** (`maxWidth: double.infinity`, `maxHeight: double.infinity`).
2. **Layout-Mechanik von `CameraPreview`:** `CameraPreview` (aus `package:camera`) liefert intern ein `AspectRatio`-Widget zurück.
3. **Flutter Framework-Verhalten (`RenderAspectRatio`):** Erhält ein `AspectRatio`-Widget unbeschränkte Constraints in Höhe und Breite, kann es keine Dimension berechnen und kollabiert laut Flutter-Framework-Spezifikation (`_applyAspectRatio`) auf **`Size.zero` (0x0 Pixel)**.
4. **Ergebnis:** `FittedBox` skaliert ein 0x0 Pixel großes Child. Die `CameraPreview` belegt auf dem Bildschirm exakt **0x0 Pixel** und ist vollständig unsichtbar.
5. **Sekundäreffekt auf Android Logcat:** Da die Grafik-Surface mit 0x0 Dimensionen registriert wird, wirft der Android Camera2-Treiber `BufferQueue has been abandoned` und `errorCode=5`. `takePicture()` funktioniert dennoch, da es über eine separate native `ImageReader`-CaptureSession läuft.

### 2.2 Nebenursache: Fehlerhafter ROI-Overlay Painter
In `_RoiOverlayPainter` (Zeilen 462–468):
```dart
// Vollständige abgedunkelte Fläche
canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), darkPaint); // Alpha 170

// ROI-Transparentbereich
canvas.drawRect(rect, lightPaint); // Alpha 20 ZUSÄTZLICH darüber!
```
* `_RoiOverlayPainter` zeichnet zuerst das gesamte Canvas dunkel (Alpha 170) und malt danach auf das ROI-Fenster eine **weitere** dunkle Schicht (Alpha 20).
* Anstatt die ROI-Zone transparent auszusparen, wird das Zielfenster dunkler als die Umgebung (Alpha 190). Da darunter das Vorschaubild wegen 0x0 Collapse fehlt, sieht der Nutzer nur ein durchgehend schwarzes Rechteck.

---

## 3. Architektur & Lösungsansatz

1. **Konkrete Dimensionen für `FittedBox` bereitstellen:** `CameraPreview` wird in ein `SizedBox` mit den konkreten nativen Sensordimensionen (`previewSize.height` x `previewSize.width` im Hochformat) gewickelt. Dadurch erhält `FittedBox` ein Child mit eindeutiger, endlicher `Size` (z. B. 720 x 1280 Pixel), skaliert diese sauber via `BoxFit.cover` über die Card-Fläche und schneidet Überstände mit `ClipRect` ab.
2. **`Positioned.fill` im Stack:** Die Preview nimmt den gesamten Platz der Kamera-Card (Höhe: 320) ein.
3. **Echte ROI-Aussparung via `Path.combine`:** Das ROI-Overlay dunkelt nur den Bereich außerhalb der Zielzone ab (`PathOperation.difference`) und lässt die ROI-Zone zu 100 % transparent für das Live-Bild.

---

## 4. Konkrete Code-Änderungsanweisungen für Hephaistos

### Änderung 1: Kamera-Vorschau Layout in `lib/ui/ocr_testbench_page.dart` (Zeilen 243–260)

**Ersetze den bisherigen `Card`-Inhalt der Live-Kamera durch folgenden Widget-Aufbau:**

```dart
          // Live-Kamera mit ROI-Overlay
          Card(
            clipBehavior: Clip.antiAlias,
            child: SizedBox(
              height: 320,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  if (_isCameraReady && _controller != null)
                    Positioned.fill(
                      child: ClipRect(
                        child: FittedBox(
                          fit: BoxFit.cover,
                          child: SizedBox(
                            width: _controller!.value.previewSize?.height ?? 720.0,
                            height: _controller!.value.previewSize?.width ?? 1280.0,
                            child: CameraPreview(
                              _controller!,
                              key: ValueKey('preview_${_controller!.cameraId}'),
                            ),
                          ),
                        ),
                      ),
                    )
                  else
                    Container(
                      color: Colors.black,
                      child: Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (_error != null) ...[
                              Text(
                                _error!,
                                style: const TextStyle(
                                  color: Colors.red,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 12),
                            ],
                            if (_isCameraInitializing) ...[
                              const CircularProgressIndicator(),
                              const SizedBox(height: 8),
                              const Text('Kamera wird gestartet...'),
                            ] else ...[
                              const Icon(
                                Icons.error,
                                size: 48,
                                color: Colors.grey,
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Kamera nicht verfügbar',
                                style: TextStyle(color: Colors.grey),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  // ROI-Overlay
                  if (_isCameraReady) _buildOverlay(cs),
                ],
              ),
            ),
          ),
```

---

### Änderung 2: Korrektur `_RoiOverlayPainter` in `lib/ui/ocr_testbench_page.dart` (Zeilen 446–480)

**Ersetze die Klasse `_RoiOverlayPainter` durch:**

```dart
class _RoiOverlayPainter extends CustomPainter {
  final ColorScheme cs;
  _RoiOverlayPainter(this.cs);

  @override
  void paint(Canvas canvas, Size size) {
    final roiWidth = size.width * 0.80;
    final roiHeight = size.height * 0.29;
    final roiLeft = (size.width - roiWidth) / 2;
    final roiTop = (size.height - roiHeight) / 2;
    final rect = Rect.fromLTWH(roiLeft, roiTop, roiWidth, roiHeight);

    // Außenbereich abdunkeln, ROI-Fenster transparent aussparen
    final outerPath = Path()..addRect(Rect.fromLTWH(0, 0, size.width, size.height));
    final innerPath = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, const Radius.circular(8)));
    final overlayPath = Path.combine(PathOperation.difference, outerPath, innerPath);

    final darkPaint = Paint()
      ..color = Colors.black.withAlpha(160)
      ..style = PaintingStyle.fill;
    canvas.drawPath(overlayPath, darkPaint);

    // Grüner Rahmen um die ROI-Zone
    final borderPaint = Paint()
      ..color = Colors.green
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke;
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(8)),
      borderPaint,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
```

---

## 5. Verifikation & Testkriterien

1. **Analyse der Widget-Trees:** Keine unbeschränkte Layout-Messung mehr bei `CameraPreview`.
2. **Kompilierbarkeit:** `flutter analyze` zeigt 0 Fehler/Warnings in `lib/ui/ocr_testbench_page.dart`.
3. **Visueller Test auf Samsung S9+:**
   - Beim Öffnen von „OCR-Testlabor“ erscheint sofort ein flüssiges, helles Live-Kamerabild.
   - Der mittlere ROI-Kasten ist transparent, der Außenbereich abgedunkelt mit grünem abgerundeten Rahmen.
   - Das Auslösen (`MHD fotografieren`) funktioniert weiterhin zuverlässig.
   - Keine `BufferQueue abandoned` Fehler mehr in Logcat.

---

## 6. Risiken, Annahmen & Grenzen

* **Annahme:** `_controller!.value.previewSize` liefert auf Android Werte im Sensor-Querformat (z.B. 1280x720). Die Vertauschung `width: height`, `height: width` stellt das Korrekte Hochformat sicher. Falls `previewSize` null ist, greift der Fallback `720.0 x 1280.0`.
* **Regel-Einhaltung:** Es werden keine neuen Packages hinzugefügt, keine Backend-Verbindungen geändert und keine Dateien außerhalb von `lib/ui/ocr_testbench_page.dart` angepasst.
