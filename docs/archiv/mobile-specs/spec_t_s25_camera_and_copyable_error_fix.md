# Spezifikation: S25 Kamera-Schwarz-Fix & Kopierbare Fehlermeldung (v0.0.21)

**Task ID:** `t_1d655f44`  
**Autor:** Hermine (Technical Lead)  
**Status:** Spezifikation für Hephaistos (Keine Codeänderung durch Hermine)  
**Ziel-Datei:** `lib/ui/ocr_testbench_page.dart` (Workspace: `/home/arma/HA-FoodStock/worktrees/hep3/mobile`)  

---

## 1. Problemstellung & Befund (Samsung Galaxy S25 / Android 15)

### 1.1 Benutzerbefund
1. **Live-Vorschau wird nach kurzer Zeit (1–2 Sekunden) schwarz.**
2. **Schnelles Auslösen (während Vorschau noch läuft):** Führt zu einer Fehlermeldung; diese ist nicht kopierbar/auswählbar und es wird kein Bild gerendert.
3. **Auslösen nach Schwarzwerden der Vorschau:** Führt zu einem **dauerhaften Lade-Spinner** (App hängt in `_loading = true`), ohne dass eine Fehlermeldung oder ein Timeout greift.

---

## 2. Technische Ursachenanalyse (Root Cause Analysis)

### 2.1 Ursache für das Schwarzwerden der Vorschau auf S25 (Android 15 / Snapdragon 8 Elite / Camera HAL3+)
In Version `v0.0.20` wurde `imageFormatGroup: ImageFormatGroup.yuv420` in `_initCamera()` eingeführt (Zeile 93 in `lib/ui/ocr_testbench_page.dart`).

* **Buffer Starvation / Stream-Konflikt:**  
  Auf Android 15 mit modernem HAL3+ richtet `ImageFormatGroup.yuv420` einen dedizierten YUV-ImageReader ein. Wenn die App diesen Stream nicht aktiv via `startImageStream()` leert (da die Testbench reine Vorschau + Einzelbildaufnahme nutzt), füllt sich die interne Queue des HAL-Buffer-Producers innerhalb von Sekundenbruchteilen. Der Treiber verhungert an freien Puffern (*Buffer Queue Starvation*) und bricht die Übertragung zum `SurfaceTexture` ab -> **Die Vorschau wird schwarz.**
* **Format-Inkompatibilität bei `takePicture()`:**  
  `takePicture()` verlangt eine JPEG-Still-Capture-Pipeline. Wurde die Camera-Session mit erzwungenem YUV420 konfiguriert, schlägt der Capture-Request auf dem modernen Android 15 HAL fehl oder rekonfiguriert die Session fehlerhaft, was während laufender Vorschau zum sofortigen Abbruch führt.
* **Lösung:** Umstellung auf `imageFormatGroup: ImageFormatGroup.jpeg` (bzw. Standard/Plattform-Default für Still-Captures) und `ResolutionPreset.high` (1080p nativ passend für moderne Kamerasensoren und OCR).

### 2.2 Ursache für den ewigen Lade-Spinner
In `_takePhoto()` (Zeilen 122–157) treten zwei fatale Schwachstellen auf:
1. **Ungeschütztes `setFlashMode` vor `takePicture()`:**  
   In Zeile 133 wird `await _controller!.setFlashMode(FlashMode.off);` aufgerufen. Wenn der HAL durch die zuvor blockierte Vorschau bereits eingefroren ist, blockiert der native Platform-Channel-Aufruf für `setFlashMode` unbegrenzt, bevor `takePicture()` mit seinem Timeout überhaupt erreicht wird.
2. **Fehlendes globales `finally`-Handling in `_takePhoto()`:**  
   `_loading` wird in Zeile 125 auf `true` gesetzt. Fehler in asynchronen Ketten oder hängende Aufrufe vor `_processImageForOcr` erreichen den dortigen `finally`-Block niemals. Wenn `_takePhoto()` bei `setFlashMode` oder unvorhergesehenen Fehlern abbricht, bleibt `_loading` dauerhaft `true`.
* **Lösung:**
  - Redundantes `setFlashMode` vor `takePicture()` entfernen (Blitzmodus ist bereits in `_initCamera()` gesetzt).
  - Umhüllendes `try / catch / finally` um die gesamte `_takePhoto()`-Methode mit garantiertem `_loading = false` im `finally`-Block.
  - Timeout auf alle nativen Kamera-Aufrufe anwenden.

### 2.3 Ursache für nicht kopierbare Fehlermeldungen & fehlenden Stacktrace
* `_error` wird bisher als einfacher `Text(_error!)` gerendert (Zeilen 288–296 und 450–455), der weder markierbar noch kopierbar ist.
* In den `catch (e)`-Blöcken wird nur `e.toString()` gespeichert; der `StackTrace` geht verloren.
* **Lösung:**
  - Catch-Blöcke auf `catch (e, st)` erweitern und `_error = 'Fehler: $e\n\nStacktrace:\n$st'` ablegen.
  - `Text(_error!)` durch `SelectableText` ersetzen.
  - Dedizierten Button `"Fehlermeldung kopieren"` (`Clipboard.setData(...)`) mit Snackbar-Bestätigung einbauen.

---

## 3. Konkrete Implementierungsvorgaben für Hephaistos

**Dateipfad:** `lib/ui/ocr_testbench_page.dart`  
**Restriktionen:** Keine neuen Packages in `pubspec.yaml`, keine Änderungen an Backend, Auth oder DB.

### 3.1 Anpassung `_initCamera()`
* `imageFormatGroup: ImageFormatGroup.jpeg` setzen (oder weglassen/Standard für JPEG-Still-Capture).
* `ResolutionPreset.high` verwenden für stabile Stream-Dimensionen auf Android 15.
* Vollständigen Stacktrace bei Init-Fehlern abfangen.

```dart
      final controller = CameraController(
        cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.back,
            orElse: () => cameras.first),
        ResolutionPreset.high,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.jpeg,
      );
      await controller.initialize();
      if (!mounted) {
        await controller.dispose();
        return;
      }
      await controller.setFlashMode(FlashMode.off);
      _controller = controller;
      if (mounted) {
        setState(() {
          _isCameraReady = true;
          _error = null;
        });
      }
    } catch (e, st) {
      if (mounted) {
        setState(() {
          _error = 'Kamera-Init-Fehler: $e\n\nStacktrace:\n$st';
        });
      }
    } finally {
      if (mounted) setState(() => _isCameraInitializing = false);
    }
```

### 3.2 Bereinigung & Absicherung von `_takePhoto()`
* Entfernung von `_controller!.setFlashMode(FlashMode.off)` und dem künstlichen `Future.delayed(300ms)` direkt im Aufnahmepfad.
* Globales `try / catch (e, st) / finally` mit garantiertem `_loading = false`.
* Timeout von 5 Sekunden auf `takePicture()`.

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
      final image = await _controller!.takePicture().timeout(
        const Duration(seconds: 5),
        onTimeout: () => throw TimeoutException(
            'Kamera-Timeout: Bildaufnahme nach 5s abgebrochen (HAL blockiert)'),
      );
      await _processImageForOcr(File(image.path));
    } on TimeoutException catch (e, st) {
      if (mounted) {
        setState(() {
          _error = 'Timeout bei Aufnahme: $e\n\nStacktrace:\n$st';
        });
      }
    } catch (e, st) {
      if (mounted) {
        setState(() {
          _error = 'Fehler beim Aufnehmen: $e\n\nStacktrace:\n$st';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }
```

### 3.3 Stacktrace in `_processImageForOcr()`
In `_processImageForOcr()` den catch-Block ebenfalls mit Stacktrace ausstatten:
```dart
    } catch (e, st) {
      if (mounted) {
        setState(() {
          _error = 'Verarbeitung fehlgeschlagen: $e\n\nStacktrace:\n$st';
        });
      }
    }
```

### 3.4 Kopierbare Fehlermeldungen in der UI

#### A. Im Kamera-Vorschau-Fallback-Container (Zeile ~287):
Wenn die Kamera nicht gestartet werden kann oder einen Fehler meldet:
```dart
if (_error != null) ...[
  Container(
    padding: const EdgeInsets.all(8),
    margin: const EdgeInsets.symmetric(horizontal: 16),
    decoration: BoxDecoration(
      color: Colors.red.withAlpha(40),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Colors.redAccent.withAlpha(120)),
    ),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SelectableText(
          _error!,
          style: const TextStyle(
            color: Colors.redAccent,
            fontSize: 12,
            fontFamily: 'monospace',
          ),
          textAlign: TextAlign.left,
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.redAccent,
            side: const BorderSide(color: Colors.redAccent),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          ),
          icon: const Icon(Icons.copy, size: 16),
          label: const Text('Fehlermeldung kopieren', style: TextStyle(fontSize: 12)),
          onPressed: () {
            Clipboard.setData(ClipboardData(text: _error!));
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Fehlermeldung in Zwischenablage kopiert')),
            );
          },
        ),
      ],
    ),
  ),
  const SizedBox(height: 12),
],
```

#### B. Im OCR-Ergebniskarten-Bereich (Zeile ~450):
```dart
if (_error != null)
  Container(
    margin: const EdgeInsets.only(top: 12.0),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: Colors.red.withAlpha(30),
      borderRadius: BorderRadius.circular(8),
      border: Border.all(color: Colors.redAccent.withAlpha(100)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            const Row(
              children: [
                Icon(Icons.error_outline, color: Colors.redAccent, size: 18),
                SizedBox(width: 6),
                Text(
                  'Fehlerdetails',
                  style: TextStyle(
                    color: Colors.redAccent,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
            IconButton(
              icon: const Icon(Icons.copy, size: 18, color: Colors.redAccent),
              tooltip: 'Fehlermeldung kopieren',
              onPressed: () {
                Clipboard.setData(ClipboardData(text: _error!));
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Fehlermeldung in Zwischenablage kopiert')),
                );
              },
            ),
          ],
        ),
        const Divider(height: 12),
        SelectableText(
          _error!,
          style: const TextStyle(
            color: Colors.redAccent,
            fontSize: 12,
            fontFamily: 'monospace',
          ),
        ),
      ],
    ),
  ),
```

---

## 4. Übersicht der Änderungen (Delta-Tabelle)

| Aspekt | Bisher (v0.0.20) | Neu (Spezifikation v0.0.21) | Zweck |
| :--- | :--- | :--- | :--- |
| **ImageFormatGroup** | `ImageFormatGroup.yuv420` | `ImageFormatGroup.jpeg` | Verhindert Buffer-Starvation & Preview-Blackout auf Android 15 HAL3+ |
| **ResolutionPreset** | `ResolutionPreset.medium` | `ResolutionPreset.high` | Bessere OCR-Erkennungsrate und native Sensor-Auflösung (1080p) |
| **Aufnahme-Vorbereitung** | `setFlashMode(off)` + 300ms Delay | Entfernt | Verhindert HAL-Deadlock vor `takePicture()` |
| **Loading-Status** | Fragmentiert in Unterfunktionen | Zentraler `finally`-Block in `_takePhoto()` | Garantiert `_loading = false` auch bei Timeout/Fehlern |
| **Stacktrace** | Nicht erfasst (`catch (e)`) | `catch (e, st)` mit vollem Stacktrace | Ermöglicht präzise Diagnose im Feld |
| **Fehler-Anzeige** | Nicht kopierbarer `Text(_error!)` | `SelectableText` + Copy-Button mit SnackBar | Komfortable Fehlerübermittlung für Benutzer |

---

## 5. Verifikation & Qualitätskriterien

1. `flutter analyze lib/ui/ocr_testbench_page.dart` muss 0 Fehler und 0 Warnings aufweisen.
2. Keine neuen Packages in `pubspec.yaml`.
3. Reine UI- & Controller-Änderung in `ocr_testbench_page.dart`. Keine Seiteneffekte auf Auth, Navigation oder Backend.
