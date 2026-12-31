# Spec v0.0.16 — Kamera-Freeze (2s), Schwarzes Bild & ROI-Ausrichtung (ocr_testbench_page.dart)

## Diagnose — Befund (faktenbasiert)

**Datei:** `lib/ui/ocr_testbench_page.dart` (441 Zeilen, nur diese Datei). **Keine Änderungen an Backend/DB/Package-Install.**

### 1) Kamerafreeze nach ~2 s (Samsung S25 / Android 15)
- **Zeile 82:** `ResolutionPreset.high` — 50 MP-Sensor überlastet Hardware-Buffer.
- **Zeile 79:** `CameraController(...)` ohne `enableAudio: false` — auf Android Lockup-Treiber.
- **Zeilen 239-240:** `SizedBox(width: previewSize?.height ?? 640, height: previewSize?.width ?? 480)` — **Breite/Höhe vertaucht**, führt zu falsch gerendertem Preview und zur Puffer-Blockade.

### 2) Graue Ränder / ROI extends over image
- **Zeilen 239-240:** Vertauschte Dimensionen verzerren Aspect-Ratio; `FittedBox` mit `BoxFit.cover` erzeugt Letterboxing (graue Balken).
- **Zeilen 407-416:** `_RoiOverlayPainter(70.0)` nutzt `size.width/height` des `CustomPaint`-Widgets, nicht die tatsächliche Renderbox der Kamera (wegen Vertauschung oben). ROI zeichnet über volle Stack-Breite hinweg, nicht über die tatsächliche Kamera-Fläche.
- **Fehlend:** Keine `AspectRatio`-Berechnung (`1 / controller.value.aspectRatio`) wie in `scan_page.dart` (`_cameraAspectRatio`).

### 3) Schwarzes Bild beim Fotografieren (innerhalb 2 s)
- **Zeile 122:** `_controller!.takePicture()` — kein Fokus/Belichtung-Einrasten vor Auslösen (kein `setFlashMode` + `setFocusMode` warten).
- **Zeilen 145-157:** `_processImageForOcr` berechnet ROI korrekt, aber **ohne EXIF-Rotation** (`img.bakeOrientation` fehlt) — auf Android liefert `camera`-Plugin Bilder mit `orientation: 90°` (Hochformat-Sensor); ohne Bake wird `copyCrop` auf falsch orientiertes Bild angewendet → schwarzes/leerers Crop.
- **Fehlend:** `decoded = img.bakeOrientation(decoded)` vor `copyCrop`; danach `img.decodeImage(bytes)` prüft PNG-Signatur nur (Zeile 136), nicht Bildinhalt.

## Korrekturen für Hephaistos (exakt, keine Spekulation)

| # | Datei / Zeile | Fehler | Korrektur (exakt) |
|---|---|---|---|
| 1 | `ocr_testbench_page.dart:79` | `enableAudio` nicht gesetzt | `CameraController(..., enableAudio: false)` hinzufügen |
| 2 | `ocr_testbench_page.dart:82` | `ResolutionPreset.high` zu hoch | Auf `ResolutionPreset.medium` oder explizit `Size(1280, 720)` setzen |
| 3 | `ocr_testbench_page.dart:239-240` | `width/height` vertaucht | `width: previewSize?.width ?? 640, height: previewSize?.height ?? 480` |
| 4 | `ocr_testbench_page.dart:234-244` | Keine `AspectRatio`-Berechnung | Wie `scan_page.dart:1130`: `AspectRatio(aspectRatio: 1 / _controller!.value.aspectRatio, child: ClipRect(child: FittedBox(fit: BoxFit.cover, child: CameraPreview(_controller!))))`; ROI-Overlay auf tatsächliche Renderbox begrenzen (oder `SizedBox.expand` nur über Kamera-Container) |
| 5 | `ocr_testbench_page.dart:407-416` | ROI-Overlay auf volle Stack-Größe | `_RoiOverlayPainter` muss auf `CameraPreview`-Größe durch `LayoutBuilder` oder `GlobalKey` ausgerichtet sein; Höhe proportional zu `min(size.width, size.height) * 0.29` statt `70.0` |
| 6 | `ocr_testbench_page.dart:132-188` | Keine EXIF-Rotation | Vor `img.copyCrop`: `final fixed = img.bakeOrientation(decoded);` und `final cropped = img.copyCrop(fixed, ...)`; danach `cropped` als PNG schreiben |
| 7 | `ocr_testbench_page.dart:111-130` | Keine Fokus-/Belichtungs-Verzögerung | Vor `_controller!.takePicture()`: `await _controller!.setFlashMode(FlashMode.off); await Future.delayed(const Duration(milliseconds: 300));` (oder `await _controller!.setFocusMode(FocusMode.auto);`) |

## Annahmen / Risiken / Offene Fragen

- **Annahme:** `img.bakeOrientation` (package `image: ^4.1.3`) ist verfügbar und funktioniert für `decodeImage`-Ausgabe. **Risiko:** Falls `image`-Package 4.x `bakeOrientation` nicht unterstützt, Alternative: `img.decodeImage(bytes)` → `img.copyCrop()` auf rotierte Koordinaten (`x`/`y` tauschen bei 90°/270°).
- **Annahme:** `camera`-Plugin 0.10.x auf Samsung S25 akzeptiert `enableAudio: false`. **Wenn nicht:** Fallback auf `ResolutionPreset.medium` allein.
- **Offen:** Ob `ocr_testbench_page.dart` bewusst von `scan_page.dart` abweicht (isolierte Testumgebung) — Spezifikation geht davon aus, dass Hephaistos die Korrekturen übernimmt, ohne `MobileScannerController` einzuführen (Task: "keine Produktivcode-Änderungen", nur Spezifikation). **Risiko:** Wenn Hephaistos stattdessen `scan_page.dart`-Patterns übernimmt, entfällt Punkt 4 (AspectRatio) als separater Fix, da dort schon implementiert.

## Verifikation (nach Hephaistos-Implementierung)

1. `adb logcat | grep -i camera` während 30 s Preview — kein "Camera:2" Freeze, kein Buffer-Overflow.
2. Screenshot `ocr_testbench_page.dart` bei Start — Bild füllt Card vollständig (kein grauer Balken links/rechts), ROI-Zentralscheibe liegt exakt über Kamera-Fläche.
3. Foto-Auslösung nach >3 s Wartezeit — `cropped` nicht schwarz (`sum pixel > 0`), `_afterW/_afterH` > 0, `_ocrRawText` nicht leer bei gut beleuchtetem MHD.

---
*Spec v0.0.16 — Hermine, Diagnose & Spezifikation. Keine Produktivcode-Änderungen in diesem Run; nur `lib/ui/ocr_testbench_page.dart` untersucht und `spec_t_ocr_freeze_black_roi_fix.md` erzeugt. Keine neuen Packages, kein Commit, kein Backend-Touch.*
