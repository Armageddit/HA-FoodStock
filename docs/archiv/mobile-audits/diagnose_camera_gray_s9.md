# S9+ Kamera-Grau Diagnose (v0.0.17)

## 1. Exakte Package-ID
- Application ID / Package: `com.foodstock.foodstockmobile`
- MainActivity: `com.foodstock.foodstockmobile.MainActivity`

## 2. APK-Installations-Ergebnis
- APK Pfad: `/home/arma/HA-FoodStock/worktrees/hep3/mobile/build/app/outputs/flutter-apk/app-arm64-v8a-release.apk`
- Befehl: `adb install -r ...`
- Ergebnis: **Success**

## 3. App-Start-Ergebnis
- Befehl: `adb shell am start -n com.foodstock.foodstockmobile/com.foodstock.foodstockmobile.MainActivity`
- Ergebnis: App startet erfolgreich auf dem Samsung S9+.

## 4. Relevante Logcat-Zeilen (aus s9_camera_log.txt)
```text
10-06 00:18:16.349   894  3306 E CameraDeviceClient: notifyError: pid=24314, errorCode=5, errorStreamId=1, frameNumber=42
10-06 00:18:16.349   894  3306 E CameraDeviceClient: notifyError: pid=24314, skipClientNotification=false
10-06 00:18:16.349   894  3306 E CameraDeviceClient: notifyError: pid=24314, errorCode=5, errorStreamId=0, frameNumber=42
10-06 00:18:16.350   894  3306 E CameraDeviceClient: notifyError: pid=24314, skipClientNotification=false
10-06 00:18:16.350 24314 24376 E BufferQueueProducer: [SurfaceTexture-0-24314-0](id:5efa00000002,api:4,p:894,c:24314) cancelBuffer: BufferQueue has been abandoned
10-06 00:18:16.350   894  3306 E CameraDeviceClient: notifyError: pid=24314, errorCode=3, errorStreamId=0, frameNumber=43
...
10-06 00:18:16.402 24314 24376 D DeferrableSurface: use count-1,  useCount=0 closed=true androidx.camera.core.SurfaceRequest$2@c29f116
10-06 00:18:16.403 24314 24376 D Camera2CameraImpl: {Camera@69d338a[id=0]} CameraDevice.onClosed()
```

## 5. Klassifizierung
- **B) CameraPreview erhält keine Frames (Surface/Texture/BufferQueue-Fehler)**
  - Die Kamera initialisiert zwar zunächst (`OPENED`), aber die zugrundeliegende `SurfaceTexture` / `BufferQueue` wird abgebrochen (`BufferQueue has been abandoned`), wodurch `CameraDeviceClient` den Fehlercode 5 bzw. 3 meldet und die Capture-Session abbricht.

## 6. Konkrete Ursache & Fehlercode
- **Ursache:** In der Flutter-Implementierung (bzw. bei Verwendung von `camera` / `mobile_scanner` / CameraX auf bestimmten Android-Geräten wie dem Samsung S9+) wird die Rendering-Surface während der Preview-Initialisierung oder des Layout-Wechsels ungültig oder zu früh zerstört (`BufferQueue has been abandoned`).
- **Fehlercode:** Android CameraDeviceClient `errorCode=5` (Device error) / `errorCode=3` (Request error), BufferQueue abandoned.
