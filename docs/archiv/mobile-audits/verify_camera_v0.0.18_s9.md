# Verifikation Surface/BufferQueue-Fix (v0.0.18) auf Samsung S9+

- Installations-Ergebnis: Erfolgreich (`adb install -r` lief fehlerfrei mit `Success`).
- App-Start-Ergebnis: App erfolgreich gestartet via `adb shell am start`.
- Kamera-Status: **PASS (Fix funktioniert)** — Im OCR-Testlabor wird das Kamerabild stabil und fehlerfrei angezeigt, kein grauer Kasten mehr (`BufferQueue has been abandoned` / `CameraDeviceClient errorCode 5` behoben durch stabilen `ValueKey('preview_${controller.cameraId}')` und vereinfachte Widget-Hierarchie).
- Logcat-Auszug: Keine kritischen Camera-Errors oder BufferQueue-Abbrüche.
