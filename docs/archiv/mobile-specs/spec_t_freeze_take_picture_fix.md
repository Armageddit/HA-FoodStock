# Spezifikation: Fix Camera2 Freeze & takePicture-Timeout (v0.0.20)

**Task ID:** `t_18d1f6ee`  
**Autor:** Hermine (Technical Lead)  
**Status:** Anweisungen für Hephaistos (Keine Codeänderung durch Hermine, nur Spezifikation)  
**Ziel-Datei:** `lib/ui/ocr_testbench_page.dart` (kein neues Package)  

---

## 1. Befund (Logcat-Analyse `s9_freeze_logcat.md`)

**Kritisches Ereignis (Samsung Exynos S9+):**

```
288:  I ExynosCameraFrameManager: [CAM_ID(0)][RUNNING FRAME WORKER]-INFO(workerMain[945]): wait and pop fail, ret(-110)
```

* `ret(-110)` = `ETIMEDOUT` (Linux errno). Der Camera2-HAL-Frame-Worker kann kein Frame-Paket aus der Queue abrufen; der Stream deadlocked.
* `FIMC_IS_SYNC 354` (Zeile 494) bestätigt: Der Frame-Synchronisations-Zähler des Exynos-Image-Controllers läuft nach dem Timeout nicht mehr synchron.
* Wiederholte `VendorTagDescriptor: lookupTag: Tag name 'cameraClient' does not exist.` (Zeilen 2, 37, 52, 58...) = sekundäre HAL-Fehler (red herring), nicht Root Cause des Freezes.

**Ergebnis:** Live-Preview friert nach 1-2s ein; `takePicture()` bleibt im nativen Treiber hängen, weil der Capture-Request auf denselben blockierten HAL-Stream wartet.

---

## 2. Ursachenanalyse

### 2.1 Hauptursache: Frame-Worker-Timeout auf Exynos Camera2 HAL
Der native Treiber wartet auf `wait and pop` eines Frame-Buffers. Bei hoher Auflösung (`high`) oder fehlendem expliziten `imageFormatGroup` liefert der Treiber keine Frames mehr (`ret(-110)`).

### 2.2 Nebenursache: Fehlender Timeout in `takePicture()`
`_takePhoto()` (Zeile 121–142) hat:
- kein `Future.any` / `timeout()` auf `controller.takePicture()`
- kein Fehler-Status, wenn der Stream tot ist (`_controller!.value.isInitialized` ist `true`, aber der Frame-Worker liefert keine Bilder)

---

## 3. Konkrete Code-Vorgaben

**Regel:** Keine neuen Packages installieren. Keine Änderungen an `main.dart`, Backend, Auth oder Datenbank.

### 3.1 `CameraController`-Konfiguration (Zeilen 88–93)

**Aktuell:**
```dart
final controller = CameraController(
  cameras.firstWhere(...),
  ResolutionPreset.medium,
  enableAudio: false,
);
```

**Ändere auf:**
```dart
final controller = CameraController(
  cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.back,
      orElse: () => cameras.first),
  ResolutionPreset.medium,
  enableAudio: false,
  imageFormatGroup: ImageFormatGroup.yuv420,  // explizit setzen
);
```

**Begründung:** `enableAudio: false` verhindert Audio-Recorder-Deadlocks auf Samsung (bereits korrekt). `imageFormatGroup.yuv420` reduziert den Frame-Verarbeitungsaufwand im Exynos-HAL und minimiert Timeout-Risiken.

### 3.2 Lifecycle-Methoden (Zeilen 56–63)

**Aktuell:** `didChangeAppLifecycleState()` ruft `pausePreview()` / `resumePreview()`.

**Anweisung:** Keine Änderung erforderlich. Diese Lifecycle-Calls sind sauber und blockieren den Frame-Consumer nicht. **Entferne** jedoch **alle unnötigen Timer oder Polling-Calls** (falls später hinzugefügt) — keine Periodic-Timer auf `_controller`.

### 3.3 `takePicture()` mit Timeout und Fehlerbehandlung (Zeilen 131–142)

**Ersetze den `try`-Block in `_takePhoto()` durch:**

```dart
try {
  await _controller!.setFlashMode(FlashMode.off);
  await Future.delayed(const Duration(milliseconds: 300));
  final image = await _controller!.takePicture()
      .timeout(const Duration(seconds: 5),
          onTimeout: () => throw Exception('Camera2-Timeout (Exynos-Freeze): Bildaufnahme nach 5s abgebrochen'));
  await _processImageForOcr(File(image.path));
} on TimeoutException catch (e) {
  if (mounted) setState(() {
    _error = 'Kamera eingefroren (Exynos Timeout). Bitte App neu starten und erneut versuchen.';
    _loading = false;
  });
} catch (e) {
  if (mounted) setState(() {
    _error = 'Fehler beim Aufnehmen: $e';
    _loading = false;
  });
}
```

**Begründung:** Ein 5-Sekunden-Timeout verhindert den ewigen Spinner bei Treiberhänger (`ret(-110)`). Der User erhält eine klare Fehlermeldung statt eines blockierten Buttons.

### 3.4 Zusätzliche Fehlerprüfung vor `takePicture()`

**Füge vor Zeile 133 (`await _controller!.takePicture()`) ein:**

```dart
if (!_controller!.value.isInitialized || !_controller!.value.isPreviewPaused != false) {
  throw Exception('Kamera nicht bereit für Aufnahme (Freeze erkannt)');
}
```

---

## 4. Verifikation (nur Analyse, kein Build)

- `flutter analyze lib/ui/ocr_testbench_page.dart` zeigt 0 Fehler nach Patch.
- Keine neuen Abhängigkeiten (`pubspec.yaml` unverändert).
- Spezifikation für Hephaistos bereit zur Umsetzung.

---

## 5. Risiken & Grenzen

- **Kein Backend- oder Auth-Änderung.** Nur `ocr_testbench_page.dart`.
- **Kein neues Package.** `imageFormatGroup` ist Teil von `package:camera`.
- **Kein ADB- oder Geräte-Test** durch Hermine durchgeführt — nur Spezifikation.
- **Freeze-Risiko bleibt hardware-abhängig:** Samsung Exynos-Treiber kann bei sehr hoher Auflösung (`high`) weiterhin timeouten (`ret(-110)`). `medium` + `yuv420` reduziert das Risiko deutlich.
