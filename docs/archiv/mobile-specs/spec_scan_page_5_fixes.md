# Spezifikation: 5 Original-Punkte + Punkt 6 (Torch) — scan_page.dart
KEINE PRODUKTIVÄNDERUNG — reine Spezifikation

Workspace: /home/arma/HA-FoodStock/worktrees/hep3/mobile

---

## 1. EAN-Bild bedingungslos unterdrücken (line ~1691)
Aktuell: `_buildProductImageWidget()` zeigt Bild nur bei `_phase == ScanPhase.barcode` als `SizedBox.shrink()`; sonst gerendert (Zeilen 1708-1775, `Image.file`/`Image.memory`/`Image.network`).
Fix: Ganze Funktion -> `return const SizedBox.shrink();` bedingungslos.

---

## 2. MHD-Layout & Buttons (Zeilen 1486-1596)
Root-Cause: Unter Datum (ab Zeile 1569) existiert ein doppelter Button-Block (`FilledButton.icon` + `OutlinedButton.icon`); verwirrt Layout.
Fix:
- Zeilen 1569-1596 (beide Buttons) ENTFERNEN.
- In der Datum-Zeile (nach dem Jahr-Dropdown, Zeile 1562): runder `IconButton` (`Icons.camera_alt`, ohne Text, rund via `CircleBorder`, `backgroundColor: cs.primary`) rechts neben dem Jahr-Dropdown, der `_reopenMhdCamera()` aufruft.

---

## 3. MHD-Foto graues Bild — Root-Cause (Zeilen 404-434, 438)
Vergleich `ocr_testbench_page.dart` (Zeilen 102-156): Verwendet `CameraController` (package:camera) + `await controller.takePicture()` (Zeile 182-186) mit `.timeout(Duration(seconds: 5))`.
`scan_page.dart`: Nutzt `MobileScannerController(..., returnImage: true, autoStart: false)` (Zeile 409-416) + `await Future.delayed(const Duration(seconds: 15))` (Zeile 425) ohne `takePicture()` — Frame bleibt grau.
Spezifikation: `MobileScannerController` für MHD-Erfassung ersetzen durch `CameraController` (import `package:camera/camera.dart`) wie in Testbench; Aufnahme über `await controller.takePicture()`; Zeitlimit 5s; Fehlerbehandlung identisch zur Testbench (Zeilen 182-224).

---

## 4. Kamera-Vorschau bereinigen (Zeilen 1120-1211, 1175-1201)
In `_buildMhdCamera()` werden zwei Buttons (Zeile 1176-1200) eingeblendet: `FilledButton.icon` (Auslöser) + `OutlinedButton.icon` (Neu aufnehmen / Replay). Vorgabe: Nur der Auslöser (Foto schießen) während aktiver Kamera.
Fix: Zeilen 1189-1200 (`OutlinedButton.icon` mit Label 'Neu aufnehmen' und `Icons.refresh`) ENTFERNEN. Nur Zeilen 1182-1188 (FilledButton mit `Icons.camera_alt`) behalten.

---

## 5. EAN-Icon & Funktion (Zeilen 1466-1480)
Aktuell: Wenn `_eanCode` leer, `Icons.qr_code_scanner` (Zeile 1477); sonst `Icons.camera_alt` (Zeile 1472). Klick ruft `_startBarcodeScan()` (Zeile 826-830, startet `_startScannerSafely()`).
Fix: Immer `Icon(Icons.camera_alt, size: 22)` — unabhängig von `_eanCode`. `onPressed: _startBarcodeScan` bleibt.
Hinweis: Der Nutzer meldet, dass die Kamera beim Klick nicht öffnet. Prüfen, ob `_startBarcodeScan()` korrekt `_startScannerSafely()` aufruft und ob `_phase` korrekt auf `barcode` gesetzt bleibt. (Spezifikation, keine Änderung notwendig, falls Logik korrekt.)

---

## 6. NEU — Kamerablitz / Taschenlampe (Torch)
Vorgabe: Button an Kamera-Vorschau (`_buildBarcodeCamera` / `_buildMhdCamera`) zum Ein-/Ausschalten des Blitzes.
Spezifikation:
- Neues State-Feld: `bool _torchEnabled = false;`
- In `_buildBarcodeCamera()` (nach dem Close-Button / im Stack): `Positioned(top: ..., left: ...)` mit `IconButton` (`Icons.flash_on` wenn `_torchEnabled` false, `Icons.flash_off` wenn true; Tooltip 'Taschenlampe').
- `onPressed`: Toggle-Logik — wenn `CameraController` (nach Fix Punkt 3) aktiv: `await _controller.setFlashMode(_torchEnabled ? FlashMode.torch : FlashMode.off);` (siehe `ocr_testbench_page.dart` Zeile 137: `await controller.setFlashMode(FlashMode.off);`).
- Wenn noch `MobileScannerController`: Torch nicht direkt unterstützt → Spezifikation: Torch nur mit `CameraController` (nach Punkt 3) aktivierbar.
- State-Update: `setState(() => _torchEnabled = !_torchEnabled);`

---
Nur Spezifikation — kein Code geändert (nur `spec_scan_page_5_fixes.md`).
