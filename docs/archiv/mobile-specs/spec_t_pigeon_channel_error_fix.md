# Spezifikation: Pigeon CameraApi takePicture Channel-Error Fix

**Task ID:** `t_bc572926`  
**Autor:** Hermine (Technical Lead)  
**Status:** Spezifikation für Implementierung  
**Ziel-Datei:** `lib/ui/ocr_testbench_page.dart` (Workspace: `/home/arma/HA-FoodStock/worktrees/hep3/mobile`)  
**Abhängige Spec:** `spec_t_s25_camera_and_copyable_error_fix.md` (bereits reviewed/approved)

---

## 1. Fehleranalyse: `CameraException(channel-error, ...)`

### 1.1 Exception-Bedeutung
```
CameraException(channel-error, Unable to establish connection on channel: "dev.flutter.pigeon.camera_android.CameraApi.takePicture")
```

**Ursache:** Der native Android-Hintergrund-Thread bzw. die Pigeon-Platform-Channel-Verbindung ist abgestürzt oder `CameraDevice` wurde nativ disconnected.

**Konkret auf Samsung Galaxy S25 Ultra (Android 16):**
- `camera` package: **0.10.6** (aus pubspec.lock)
- `camera_android` package: **0.10.12** (aus pubspec.lock)
- Bekannte Inkompatibilität: Ältere `camera_android`-Versionen (< 0.10.14) haben Probleme mit Android 15/16:
  - Pigeon-Kanal-Timeouts bei `takePicture()`
  - 16KB Page Size Support (Android 15+)
  - Background Thread Crash bei `takePicture()` wenn HAL blockiert

### 1.2 Trigger in `lib/ui/ocr_testbench_page.dart`

**Zeile 143:** `_controller!.takePicture().timeout(Duration(seconds: 5))`

**Vorherige Problempunkte (aus Spec `spec_t_s25_camera_and_copyable_error_fix.md`):**
1. **Schwarze Vorschau** durch `imageFormatGroup: ImageFormatGroup.yuv420` (Buffer Starvation auf HAL3+)
2. **`setFlashMode(FlashMode.off)` vor `takePicture()`** blockiert den Channel wenn HAL eingefroren
3. **Fehlendes globales `finally`** → `_loading` bleibt `true` bei Fehlern

---

## 2. Abhängigkeiten & Versionen

| Package | Version (pubspec.lock) | Status |
|---------|------------------------|--------|
| `camera` | 0.10.6 | ✅ Current |
| `camera_android` | 0.10.12 | ⚠️ Known issues on Android 15/16 |
| `camera_platform_interface` | 2.14.0 | ✅ Current |

**Empfehlung:** Upgrade auf `camera_android` ≥ 0.10.14 (enthält Android 16/16KB Page Size Fixes) — **aber**: User-Regel "KEINE neuen Packages/Versionen ohne Freigabe".

---

## 3. Lösungsstrategie (Code-Änderungen in `lib/ui/ocr_testbench_page.dart`)

### 3.1 `_initCamera()` — Fix Preview Blackout (Root Cause für Channel-Error)

```dart
// AKTUELL (Zeile 93):
imageFormatGroup: ImageFormatGroup.jpeg,  // Bereits in v0.0.21 gefixt

// ZUSÄTZLICH: ResolutionPreset.high beibehalten (stabil auf Android 15+)
ResolutionPreset.high,
enableAudio: false,
imageFormatGroup: ImageFormatGroup.jpeg,  // NICHT yuv420!
```

### 3.2 `_takePhoto()` — Robuste Channel-Nutzung

```dart
Future<void> _takePhoto() async {
  if (_controller == null || !_controller!.value.isInitialized) return;
  
  setState(() {
    _loading = true;
    _error = null;
    _ocrRawText = null;
    _parsedDate = null;
    _croppedImagePath = null;
    _beforeW = _beforeH = _afterW = _afterH = _recognitionMs = null;
  });

  try {
    // KEIN setFlashMode hier! (Bereits in _initCamera gesetzt)
    final image = await _controller!.takePicture().timeout(
      const Duration(seconds: 5),
      onTimeout: () => TimeoutException(
        'Kamera-Timeout: Bildaufnahme nach 5s abgebrochen (HAL blockiert)'),
    );
    await _processImageForOcr(File(image.path));
  } on TimeoutException catch (e, st) {
    if (mounted) {
      setState(() => _error = 'Timeout bei Aufnahme: $e\n\nStacktrace:\n$st');
    }
  } catch (e, st) {
    if (mounted) {
      setState(() => _error = 'Fehler beim Aufnehmen: $e\n\nStacktrace:\n$st');
    }
  } finally {
    if (mounted) setState(() => _loading = false);  // GARANTIERT
  }
}
```

### 3.3 Channel-Error Recovery (Neu)

Nach `channel-error` ist der `CameraController` **tot** — Re-Initialisierung nötig:

```dart
// In catch-Block für channel-error:
if (e is CameraException && e.code == 'channel-error') {
  // Controller.dispose() + _initCamera() erneut aufrufen
  await _controller?.dispose();
  _controller = null;
  await _initCamera();  // Neu initialisieren
  if (mounted) setState(() => _error = 'Kamera neu gestartet. Bitte erneut versuchen.');
  return;
}
```

---

## 4. Checkliste für Implementierung

| # | Änderung | Datei | Zeile | Status |
|---|----------|-------|-------|--------|
| 1 | `imageFormatGroup: ImageFormatGroup.jpeg` bestätigen | `ocr_testbench_page.dart` | ~93 | ✅ Done (v0.0.21) |
| 2 | `setFlashMode` vor `takePicture()` entfernen | `ocr_testbench_page.dart` | ~133 | 🔴 Todo |
| 3 | Globales `try/catch/finally` mit `_loading=false` | `ocr_testbench_page.dart` | 131-167 | 🔴 Todo |
| 4 | Stacktrace in `_error` speichern (`catch (e, st)`) | `ocr_testbench_page.dart` | 149-160 | 🔴 Todo |
| 5 | `channel-error` Recovery: dispose + re-init | `ocr_testbench_page.dart` | catch block | 🔴 Todo |
| 6 | `SelectableText` + Copy-Button für Fehler (bereits in Spec) | `ocr_testbench_page.dart` | ~314 | ✅ Partial |

---

## 5. Testing & Verifikation

1. **App starten** → OCR-Testlabor öffnen
2. **2-3 Sekunden warten** (Vorschau darf nicht schwarz werden)
3. **Foto aufnehmen** → Kein Channel-Error, kein ewiger Spinner
4. **Fehlerfall simulieren** (z.B. Kamera Berechtigung entziehen) → Kopierbare Fehlermeldung mit Stacktrace

---

## 6. Risiken & Offene Fragen

| Risiko | Bewertung | Mitigation |
|--------|-----------|------------|
| `camera_android` 0.10.12 hat Bug auf Android 16 | Hoch | Workaround via Code (Spec 3.2/3.3); Upgrade nach Freigabe |
| `takePicture()` timeout 5s zu kurz auf S25 | Mittel | Erhöhen auf 8-10s falls reproduzierbar |
| Re-Init nach `channel-error` schlägt fehl | Niedrig | Fallback: "App neu starten" Hinweis |

---

**Hinweis:** Diese Spec ergänzt `spec_t_s25_camera_and_copyable_error_fix.md` um den spezifischen `channel-error` Recovery-Pfad. Die Basis-Fixes (yuv420→jpeg, setFlashMode entfernen, finally-Block) sind dort bereits spezifiziert.