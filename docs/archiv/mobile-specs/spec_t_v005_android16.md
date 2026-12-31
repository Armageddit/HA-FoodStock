# Spec: Android 16 / Version 0.1.1 → 0.0.5 & Kamera-Fix (t_e29f07ab)

## 1. Fakten (verifiziert aus Workspace)

- `pubspec.yaml`: `version: 0.0.4+5` → Android `versionName=0.0.4`, `versionCode=5`.
- Hardcodierte Versionen: `login_page.dart:259` und `settings_page.dart:268` → fest `0.1.1`.
- `android/app/src/main/AndroidManifest.xml`: `CAMERA`-Permission, `uses-feature required="false"`, `screenOrientation="portrait"`, `usesCleartextTraffic="true"`. Keine Android-15/16-spezifischen Einträge (`FOREGROUND_SERVICE`, `PHOTO_PICKER`, `android.permission.BIND_CAMERA_SERVICE`) — für reine Kamera-Vorschau nicht erforderlich.
- `mobile_scanner` 5.2.3 (transitiv); `permission_handler` 11.3.1; `compileSdk` / `targetSdk` folgen `flutter.compileSdkVersion` / `flutter.targetSdkVersion`.
- `scan_page.dart`: `errorBuilder` und `placeholderBuilder` bereits vorhanden; `MobileScannerController` wird explizit erstellt und in `dispose()` freigegeben; `_checkCameraPermission()` nutzt `Permission.camera.request()`; `didChangeAppLifecycleState` ruft `_barcodeController.start()` bei `resumed` auf.

## 2. Ursachenanalyse

### 2.1 Version "0.1.1" im UI
Ursache bestätigt: Hardcodierte Strings (`DEBUG 0.1.1` / `0.1.1`) in `login_page.dart` und `settings_page.dart`. Nicht dynamisch aus `PackageInfo`. Die Frischinstallation auf dem S25 bestätigt, dass kein Android-Downgrade oder Cache-Problem vorliegt. Empfohlene Sofortlösung: Ersetzen durch statischen String `0.0.5` bis `package_info_plus` eingeführt wird (aktuell nicht im `pubspec.yaml`; keine neue Abhängigkeit).

### 2.2 Android-Downgrade-Sperre (S25)
Der Nutzer hat die App vor der Installation von v0.0.4 bereits vollständig deinstalliert und frisch installiert. Trotzdem wurde `0.1.1` angezeigt → schließt Android-Downgrade-Sperre und APK-Auswahlfehler aus. Ursache ist ausschließlich der hardcodierte UI-String. Die Version `0.0.4+5` mit `versionCode=5` wäre gegenüber `0.1.1+2` (`versionCode=2`) ein gültiges Update; falls ein anderes Gerät tatsächlich einen höheren `versionCode` hat, ist Deinstallation der alten Version als Fallback dokumentiert.

### 2.3 Kamera (Android 15/16)
- Android 16 (Baklava) erfordert keine zusätzlichen Permissions für reine `CAMERA`-Vorschau.
- `mobile_scanner` 5.2.3 nutzt CameraX; bei schwarzem Fehlerbild mit Ausrufezeichen handelt es sich um `defaultError` bei fehlendem `errorBuilder` — bereits behoben (`scan_page.dart` hat `errorBuilder`).
- Lifecycle-Problem: Eigener Controller → automatischer `start()` bei `resumed` fehlt; Code kompensiert das explizit (`didChangeAppLifecycleState`).

## 3. Vorgaben für Version 0.0.5

- `pubspec.yaml`: `version: 0.0.5+6` (`versionName` 0.0.5, `versionCode` 6).
- `android/local.properties`: `flutter.versionName=0.0.5`, `flutter.versionCode=6` (nur als Referenz; Gradle übernimmt aus `pubspec.yaml`).
- `login_page.dart` und `settings_page.dart`: Hardcodierte `0.1.1` durch `0.0.5` ersetzen (oder dynamisch via `PackageInfo.fromPlatform()` wenn `package_info_plus` verfügbar — aktuell nicht im `pubspec.yaml`; daher statisch `0.0.5` als Sofortmaßnahme).
- `scan_page.dart`: Keine neuen Packages; `errorBuilder` und `permission_handler`-Flow bleiben wie spezifiziert.
- Android-16-Härtung: Keine Manifest-Änderung erforderlich (bereits `required="false"`, `portrait`, `CAMERA`-Permission). Bei zukünftigen Problemen: `permission_handler` explizit aufrufen und `openAppSettings()` als Rückfall anbieten (bereits implementiert).

## 4. Nutzeranleitung (für S25 / Android 16)

- Falls App nicht aktualisiert: Alte App deinstallieren, APK neu installieren (`versionCode` 6 > 2 → Android akzeptiert Update, aber Deinstallation als Fallback empfohlen).
- Kamera funktioniert nicht → Einstellungen → App-Berechtigungen → Kamera erlauben; `scan_page.dart` zeigt jetzt explizite Fehlermeldung statt schwarzem Ausrufezeichen.

## 5. Offene Punkte

- Dynamische Version (nicht hardcodiert) erfordert `package_info_plus` — nicht im aktuellen `pubspec.yaml`. Für 0.0.5 als statischer String ausreichend.
- Keine neuen Abhängigkeiten installieren (User-Regel beachtet).
