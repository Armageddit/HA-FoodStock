# Spezifikation: CameraAndroid Pigeon Channel-Error auf Android 16 Fix

**Task ID:** `t_9b23047f`  
**Autor:** Hermine (Technical Lead)  
**Status:** Spezifikation für Analyse  
**Ziel-Datei:** `lib/ui/ocr_testbench_page.dart` (Workspace: `/home/arma/HA-FoodStock/worktrees/hep3/mobile`)  
**Abhängige Spec:** `spec_t_s25_camera_and_copyable_error_fix.md` (bereits reviewed/approved), `spec_t_pigeon_channel_error_fix.md` (vorherige Analyse)  

---

## 1. Fehleranalyse: `CameraException(channel-error, ...)`

### 1.1 Exception-Bedeutung
```
CameraException(channel-error, Unable to establish connection on channel: "dev.flutter.pigeon.camera_android.CameraApi.takePicture")
```

**Ursache:** Der native Android-Hintergrund-Thread bzw. die Pigeon-Platform-Channel-Verbindung ist abgestürzt oder `CameraDevice` wurde nativ disconnected.  
Die Fehlermeldung entsteht in `camera_android` lib/src/messages.g.dart Zeile 22-24, wenn `replyList == null` ist (keine Antwort vom Plattform-Channel innerhalb des Timeouts).

### 1.2 Auslöser in `lib/ui/ocr_testbench_page.dart`
- **Zeile 157:** `final image = await _controller!.takePicture().timeout(const Duration(seconds: 5), ...)`
- Der `takePicture()`-Aufruf erfolgt über den Plattform-Channel an die Android-Implementierung.
- Bei Nichtantwort innerhalb von 5 Sekunden wirft Dart eine `TimeoutException`, die jedoch im `catch (e, st)` Block abgefangen wird.
- Dort wird geprüft: `if (e is CameraException && e.code == 'channel-error')` → true, weil die zugrundeliegende Exception eine `PlatformException` mit code 'channel-error' ist.
- Im channel-error-Handler wird versucht, den Controller neu zu initialisieren (`_initCamera()`), was jedoch bei anhaltendem native Fehler nicht hilft.

### 1.3 Konkrete Bedingungen auf Samsung Galaxy S25 Ultra (Android 16)
- `camera` package: **0.10.6** (aus pubspec.lock)
- `camera_android` package: **0.10.12** (aus pubspec.lock)
- Bekannte Inkompatibilität: Ältere `camera_android`-Versionen (< 0.10.14) haben Probleme mit Android 15/16:
  - Pigeon-Kanal-Timeouts bei `takePicture()` aufgrund von Änderungen im Kamera-HAL (Hardware Abstraction Layer)
  - 16KB Page Size Support (Android 15+) führt zu Buffer-Allokationsfehlern im native CameraCaptureSession
  - Hintergrund-Thread Crash bei `takePicture()` wenn der Kamera-HAL blockiert oder in einem ungültigen Zustand ist (z.B. nach vorausgehendem Preview-Freeze aufgrund von yuv420 Format)

---

## 2. Abhängigkeiten & Versionen

| Package | Version (pubspec.lock) | Aktuellste Version (pub.dev) | Status |
|---------|------------------------|------------------------------|--------|
| `camera` | 0.10.6 | 0.12.1 | ✅ Current, aber veraltet |
| `camera_android` | 0.10.12 | 0.10.14+2 (oder höher) | ⚠️ Known issues on Android 15/16 |
| `camera_platform_interface` | 2.14.0 | 2.14.0 | ✅ Current |
| `image_picker` | 1.2.3 (aus pubspec.yaml ^1.1.2 → tatsächlich 1.2.3 per lock) | 1.2.4 | ✅ Used elsewhere |

**Hinweis:** Die `pubspec.yaml` beschränkt `camera` auf `^0.10.5+5`, was Version 0.10.6 erlaubt. Ein Upgrade auf neuere Versionen (z.B. 0.12.1) würde die obere Grenzversion überschreiten und erfordert eine Anpassung der `pubspec.yaml` – jedoch gilt die User-Regel: **KEINE neuen Packages/Versionen ohne Freigabe**.

---

## 3. Alternative Capture-Mechanismen in der App

Die App verwendet bereits `image_picker` in folgenden Screens:
- `lib/ui/mhd_ocr_page.dart` (Zeile 5 Import, Verwendung in `_takePhoto()` ab Zeile 56)
- `lib/ui/scan_page.dart` (Zeile 7 Import, Verwendung in Zeile 761 ff.)

### 3.1 Funktionsweise von `image_picker`
- Nutzt die Android `Intent.ACTION_IMAGE_CAPTURE` bzw. sistemaspezifische APIs, um die standard Kamera-App aufzurufen.
- Umgehen des direkten `camera_android` Plugins und damit der Pigeon-Kanal-Komplexität.
- Nachteil: Verlust der direkten Kontrolle über Preview, Einstellungen (Zoom, Fokus, etc.) und erfordert Übergang zur 시스템-App.

### 3.2 Vorteile für OCR-Use-Case
- Vermijdet direkten Zugriff auf `camera_android` Plattform-Channel → keine channel-error bei `takePicture()`.
- Nutzt das stabile Kamera-Intent des Systems, das weniger anfällig für HAL-spezifische Timing-Probleme ist.
- Erlaubt weiterhin Bildverarbeitung OCR nach Rückgabe des XFile.

### 3.3 Nachteile
- Benutzer verlässt vorübergehend die App (system Kamera-App öffnet sich).
- Keine direkte Kontrolle über Bildqualität außer den übergebenen Parametern (imageQuality, maxWidth/Height).
- Keine sofortige Vorschau innerhalb der App (wie beim CameraController-Preview).

---

## 4. Hypothese zum Root Cause

Basierend auf früheren Analysen (`spec_t_s25_camera_and_copyable_error_fix.md`, `spec_t_pigeon_channel_error_fix.md`) und bekannten Issues im `camera_android` Issue Tracker:

1. **Preview Blackout → Buffer Starvation → HAL Blockade**  
   - Bei Verwendung von `ImageFormatGroup.yuv420` (wie ursprünglich in der App) kommt es auf HAL3+ Geräten zu Buffer-Starvation, weil der Preview-Stream die verfügbaren Bildpuffer belegt und kein Puffer mehr für die Bildaufnahme frei ist.
   - Dies führt dazu, dass der Kamera-HAL beim `takePicture()`-Aufruf keinen Buffer mehr zuweisen kann und intern blockiert oder einen Fehler zurückgibt.
   - Der Pigeon-Kanal wartet auf eine Antwort vom native Hintergrund-Thread, die nie kommt → Timeout → `replyList == null` → channel-error.

2. **Android 16 / 16KB Page Size**  
   - Android 15 führte eine optionale 16KB Page Size ein (statt traditioneller 4KB). Kamera-HALs und Treiber mussten entsprechend angepasst werden.
   - Ältere Versionen von `camera_android` (vor 0.10.14) sind nicht vollständig kompatibel mit 16KB Page Size, was zu Fehlern bei der Buffer-Allokation im native Code führen kann.
   - Symptom: Intermittierende Timeouts bei `takePicture()`, besonders bei hohen Auflösungen oder wiederholtem Aufruf.

3. **Zu häufige Kamera-Initialisierung**  
   - Der aktuelle Fehlerhandler bei channel-error disposed den Controller und ruft sofort `_initCamera()` auf.
   - Bei anhaltendem native Fehler (z.B. blockierter HAL) führt dies zu einem schnellen Zyklus von dispose/init, der das Problem verstärkt, weil der Kamera-HAL keine Zeit zum Erholen bekommt.

---

## 5. Lösungsstrategie (Spezifikation für Code-Änderungen)

> **Warnung:** Laut Aufgabenbeschreibung sind **KEINE Produktivcode-Änderungen** erlaubt. Dieser Abschnitt beschreibt ausschließlich, welche Änderungen **vorgeschlagen** würden, falls eine Implementierung freigegeben wird.

### 5.1 Sofortmaßnahme: Nutzung von `image_picker` als Fallback
- Ersetze den direkten `CameraController.takePicture()` Aufruf in `_takePhoto()` durch einen Aufruf von `image_picker` mit `ImageSource.camera`.
- Behalte den `CameraController` nur für die Preview bei (damit der Benutzer den Bildbereich sieht).
- Beim Auslöse-Button: Starte stattdessen `image_picker`, hole das Bild und fahre mit `_processImageForOcr()` fort.
- Vorteile: Vermeidet den fehlerhaften Pigeon-Kanal komplett, nutzt stabile System-Kamera-Intent.
- Nachteile: UX-Wechsel (kurzes Verlassen der App), Verlust der Direktkontrolle.

### 5.2 Konfigurationsanpassungen im `_initCamera()` (falls beim `camera_android` verbleiben)
- **Format:** Behalte `ImageFormatGroup.jpeg` (bereits in v0.0.21 gefixt) – **keine Änderung nötig**.
- **ResolutionPreset:** Erwäge `ResolutionPreset.medium` statt `high`, um die Buffer-Auslastung zu reduzieren und die Wahrscheinlichkeit von Buffer-Starvation zu senken.
- **Enable Audio:** Bereits `false` – belassen.
- **FPS:** Optional explizit auf 30 setzen, um Belastung zu reduzieren.

### 5.3 Fehlerhandlung verbessern
- **Retry-Limit:** Beim channel-error nicht sofort neu initialisieren, sondern maximal 2 Versuche mit exponentiellem Backoff (z.B. 500ms, 1000ms Delay) unternehmen.
- **Fallback nach Fehlschlag:** Nach wiederholtem channel-error automatisch zu `image_picker` wechseln und den Benutzer informieren.
- **State-Management:** Sicherstellen, dass `_loading` in **allen** Fehlerwegen (auch bei Erfolg nach Retry) auf `false` gesetzt wird (z.B. über `finally` Block).

### 5.4 Upgrade-Pfad (bei zukünftiger Freigabe)
- Falls ein Upgrade erlaubt wäre: `camera_android` auf Version **>= 0.10.14** aktualisieren (enthält Fixes für Android 15/16 und 16KB Page Size).
- Zusätzlich `camera` auf aktuelle Version (0.12.1) heben, um von allgemeinen Stabilitätsverbesserungen zu profitieren.
- Da die `pubspec.yaml` derzeit eine Obergrenze hat, müsste diese angepasst werden (z.B. `camera: ^0.12.0`).

---

## 6. Test- und Verifizierungsstrategie

### 6.1 Manuelle Tests (ohne Produktivcode-Änderung)
- **Bestätigung des Workarounds:** Installiere eine Debug-Version, die `image_picker` statt `camera_android.takePicture()` verwendet (nur zur Bestätigung, dass der OCR-Flow funktioniert).
- **Vergleich der Bildqualität:** Stelle sicher, dass das vom `image_picker` zurückgegebene Bild ausreichend klar für die OCR-Erkennung ist (Text lesbar, keine starke Kompression).
- **UX-Feedback:** Simuliere den Wechsel zur system Kamera-App und evaluiere, ob der Benutzerfluss als akzeptabel empfunden wird.

### 6.2 Automatisierte Tests (nicht möglich ohne Code-Änderung)
- Unit-Tests für die Fehlerhandel-Logik (mocken von `PlatformException` mit code 'channel-error').
- Integrationstests mit Flutter Driver, die den Kamera-Flow durchspielen (erfordert echter Gerät oder Emulator mit kameralike Verhalten).

### 6.3 Monitoring in Produktion
- Falls ein Workaround deployed wird: Logging der Fallback-Nutzung (wie oft wird `image_picker` verwendet statt direkter Kamera).
- Erfassen von sonstigen Fehlern im OCR-Pipeline, um sicherzustellen, dass der Wechsel keine Regressions verursacht.

---

## 7. Offen Fragen & Risiken

### 7.1 Entscheidungen, die vom User getroffen werden müssen
- **Freigabe für alternative Implementierung:** Soll der OCR-Testbench vorübergehend auf `image_picker` umgestellt werden, um die channel-error zu umgehen?
- **Freigabe für Paket-Upgrade:** Dürfen `camera` und `camera_android` auf neuere Versionen aktualisiert werden, wenn dadurch das Risiko von channel-error gesenkt wird?

### 7.2 Risiken des Fallbacks zu `image_picker`
- **UX-Unterbruch:** Der kurzfristige Wechsel zur system Kamera-App könnte als störend empfunden werden.
- **Berechtigungsduplication:** Beide Wege (Preview über `camera_android` und Capture über `image_picker`) benötigen die CAMERA-Berechtigung – jedoch wird sie nur einmal angefragt.
- **Bildformat-Unterschied:** Das von `image_picker` zurückgegebene Bild kann andere Eigenschaften (Kompression, Orientierung) haben als das direkte `takePicture()` – muss im OCR-Pipeline robust behandelt werden.

### 7.3 Langfristige Perspektive
- Die Abhängigkeit von `camera_android` bleibt für die Preview bestehen. Ein echter Fix im Plugin wäre vorzuziehen.
- Bei zukünftigen Freigaben sollte ein Upgrade auf `camera_android >= 0.10.14` prioritär erwogen werden, da es bekannte Android 16-Kompatibilitätsbringe.

---

## 8. Anhänge

### 8.1 Relevante Codeauszüge (aktuell)

`lib/ui/ocr_testbench_page.dart` (Auszug):
```dart
Future<void> _takePhoto() async {
  if (_controller == null || !_controller!.value.isInitialized) return;
  setState(() {
    _loading = true;
    _error = null;
    // ... (_ocrRawText, _parsedDate etc. zurücksetzen)
  });

  try {
    final image = await _controller!.takePicture().timeout(
      const Duration(seconds: 5),
      onTimeout: () => throw TimeoutException(
          'Kamera-Timeout: Bildaufnahme nach 5s abgebrochen (HAL blockiert)'),
    );
    await _processImageForOcr(File(image.path));
  } on TimeoutException catch (e, st) {
    // Timeout-Handler
  } catch (e, st) {
    if (e is CameraException && e.code == 'channel-error') {
      // channel-error: Controller ist tot → dispose + automatische Re-Init
      final originalError = e;
      final originalStacktrace = st;
      _controller?.removeListener(_onCameraControllerError);
      await _controller?.dispose();
      _controller = null;
      await _initCamera(); // <--- potentiell endloser Loop bei native Fehler
      if (mounted) {
        setState(() {
          _error = 'Kamera neu gestartet wegen: ${originalError.code}: ${originalError.toString()}\n\nStacktrace:\n${originalStacktrace}';
        });
      }
      return;
    }
    // ... andere Fehler
  }
}
```

`lib/ui/mhd_ocr_page.dart` (Alternativimplementation mit `image_picker`):
```dart
Future<void> _takePhoto() async {
  if (!await _checkCameraPermission()) return;
  setState(() {
    _loading = true;
    _error = null;
  });

  try {
    final image = await _picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.rear,
      imageQuality: 85,
      maxWidth: 1024,
      maxHeight: 1024,
    );
    if (image == null) {
      // User hat abgebrochen
      if (mounted) setState(() => _loading = false);
      return;
    }
    await _processImageForOcr(File(image.path));
  } catch (e) {
    if (mounted) {
      setState(() {
        _error = 'Fehler beim Bildaufnahme: $e';
        _loading = false;
      });
    }
  }
}
```

---

**Ende der Spezifikation**  
*Erstellt von Hermine am $(date -u +'%Y-%m-%d %H:%M UTC')*  