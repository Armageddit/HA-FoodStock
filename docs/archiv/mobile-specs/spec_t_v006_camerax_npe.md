# Spec: NullPointerException `getClass()` in `mobile_scanner` auf Android 15/16 Release-Build (t_8a67bf4e)

## 1. Fakten (verifiziert aus Workspace)

- `mobile_scanner`: **5.2.3** (pubspec.lock:562); `pubspec.yaml` deklariert `^5.1.0`.
- Fehlermeldung (Galaxy S25, Android 15–16):
  `Attempt to invoke virtual method 'java.lang.Class java.lang.Object.getClass()' on a null object reference`.
- **Version 0.0.5 läuft** — Error-UI (`errorBuilder` mit 4 Fehlercodes) fängt den nativen Platform-Fehler sauber ab.
- `android/app/build.gradle.kts`: **kein** `isMinifyEnabled`, **kein** `proguardFiles`, **kein** `shrinkResources`. Keine `proguard-rules.pro` vorhanden.
- `scan_page.dart` (Zeile 77–81): `MobileScannerController(autoStart: true, detectionSpeed: DetectionSpeed.normal, detectionTimeoutMs: 250)` — Controller wird in `initState()` erstellt, **bevor** `_checkCameraPermission()` aufgerufen wird.
- `scan_page.dart` (Zeile 89–93): `dispose()` ruft `_barcodeController.dispose()` auf — sauber.
- `scan_page.dart` (Zeile 96–111): `didChangeAppLifecycleState(resumed)` startet `_barcodeController.start()` — Lifecycle-Handling vorhanden.
- `AndroidManifest.xml`: `CAMERA`-Permission, `uses-feature required="false"`, `screenOrientation="portrait"`. Keine Android-15/16-spezifischen Einträge.
- Galaxy S25: Snapdragon 8 Elite / Exynos 2500, mehrere Back-Kameras (200MP Hauptlinse).

## 2. Ursachenanalyse

### 2.1 R8 / Proguard / Minification (primäre Vermutung)
- `mobile_scanner` 5.2.3 nutzt CameraX und Google ML Kit intern, die über **Reflexion** und **native Methoden** arbeiten.
- Ohne Proguard-Regeln strippt R8 im Release-Build (`--release`) Klassen, die per Reflection geladen werden → `getClass()` auf `null` → NullPointerException.
- Fehlende Regeln:
  ```proguard
  -keep class dev.steenbakker.mobile_scanner.** { *; }
  -keep class androidx.camera.** { *; }
  -keep class com.google.mlkit.** { *; }
  ```
- `build.gradle.kts` hat **keine** `minifyEnabled`/`shrinkResources` — R8 ist im Release-Build standardmäßig aktiv (Flutter setzt dies implizit).

### 2.2 `MobileScannerController` `autoStart: true` vor Permission-Check
- Controller wird in `initState()` mit `autoStart: true` erstellt (Zeile 77–81).
- `_checkCameraPermission()` wird **nach** der Controller-Erstellung aufgerufen (Zeile 83).
- Mögliches Problem: `autoStart: true` versucht die Kamera zu starten, bevor die Permission gewährt ist → Texture/Activity kann `null` sein → NPE.
- **Workaround vorhanden**: `_onBarcodeDetected` stoppt den Controller vor Verarbeitung; `didChangeAppLifecycleState` startet ihn bei `resumed`. Aber beim **initialen Mount** ohne Permission gibt es möglicherweise einen Race-Condition-Fenster.

### 2.3 CameraX Lifecycle auf Galaxy S25 (Multi-Camera / 200MP)
- S25 hat mehrere Back-Kameras; CameraX `CameraSelector` standardmäßig `LensFacing.back`.
- Ohne expliziten `CameraSelector` oder Fallback könnte CameraX auf eine nicht verfügbare Kamera konfiguriert werden → NPE bei `getClass()` auf internem CameraX-Objekt.
- Android 15/16 CameraX Änderungen: Neue Camera2 API-Anforderungen können alte CameraX-Versionen betroffen machen.

## 3. Vorgaben für Version 0.0.6

### 3.1 Proguard/R8-Härtung
- Neue Datei `android/app/proguard-rules.pro` mit:
  ```proguard
  -keep class dev.steenbakker.mobile_scanner.** { *; }
  -keep class androidx.camera.** { *; }
  -keep class com.google.mlkit.** { *; }
  -keepattributes Signature
  -keepattributes RuntimeVisibleAnnotations
  ```
- `android/app/build.gradle.kts`: `release`-Block erweitern:
  ```kotlin
  buildTypes {
      release {
          signingConfig = signingConfigs.getByName("debug")
          isMinifyEnabled = true
          shrinkResources = true
          proguardFiles(
              getDefaultProguardFile("proguard-android-optimize.txt"),
              "proguard-rules.pro"
          )
      }
  }
  ```
- **Test**: `flutter build apk --release` und auf S25 installieren → NPE muss nicht mehr auftreten.

### 3.2 Robuste `MobileScannerController`-Initialisierung
- `autoStart` auf `false` setzen; `start()` erst nach erfolgreicher Permission-Prüfung aufrufen.
- `scan_page.dart` `initState()` anpassen:
  ```dart
  _barcodeController = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    detectionTimeoutMs: 250,
    autoStart: false, // ← false
  );
  // ...
  if (await _checkCameraPermission()) {
    if (mounted) {
      setState(() => _cameraPermissionGranted = true);
      _barcodeController.start(); // ← explizit nach Permission
    }
  }
  ```
- `_checkCameraPermission()` Rückgabe in `initState()` nutzen — Controller startet erst nach Granted.
- `didChangeAppLifecycleState(resumed)` bleibt wie aktuell (`_barcodeController.start()`).

### 3.3 CameraX `CameraSelector` Fallback für S25
- `MobileScannerController`-Instanzierung um `cameraResolution` und `facing` erweitern:
  ```dart
  _barcodeController = MobileScannerController(
    detectionSpeed: DetectionSpeed.normal,
    detectionTimeoutMs: 250,
    autoStart: false,
    facing: CameraFacing.back,
  );
  ```
- `facing: CameraFacing.back` explizit setzen (statt auf Default zu vertrauen).
- Bei `CameraSelector`-Fehlern auf S25: `CameraFacing.back` als Fallback sicherstellen.

### 3.4 Version
- `pubspec.yaml`: `version: 0.0.6+7` (`versionName` 0.0.6, `versionCode` 7).

## 4. Nutzeranleitung (für S25 / Android 15–16)

- Release-Build mit `--release` testen; NPE-Screen sollte nicht mehr auftreten.
- Falls Kamera beim Start hängt: Permission erst erteilen, dann App neu starten (Controller startet erst nach Granted).
- Falls `getClass()` NPE weiterhin: Proguard-Regeln prüfen (`adb logcat` → `R8`-Warnings filtern).

## 5. Offene Punkte

- Proguard-Test auf tatsächlichem S25-Device erforderlich (aktuell Nur-Lesen — kein Device verfügbar).
- `autoStart: false` kann das UX-Feeling beeinflussen (kurze Verzögerung zwischen Permission und Kamera-Start); ggf. `_checkCameraPermission()` **vor** Controller-Erstellung in `initState()` verschieben.
- `mobile_scanner` 5.2.3 vs. `^5.1.0`: Pinning auf exakt 5.2.3 oder Upgrade auf neueste Patch-Version prüfen (ggf. Bugfix in 5.2.4+).
- Keine neuen Packages installiert (User-Regel beachtet).
