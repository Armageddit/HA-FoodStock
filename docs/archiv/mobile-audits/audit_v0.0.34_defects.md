# Audit v0.0.34 — 4 Kernprobleme

## 1. Lagerort-Dialog (scan_page.dart:2637-2711)
- Button disabled wenn `nameCtrl.text.trim().isEmpty`; kein `setState` im Dialog -> kein Live-Update. Validierung: nur Name erforderlich, Beschreibung optional.

## 2. Produktfotos
- Backend (`backend/foodstock/app/`): keine `/products/{id}/image`-Endpunkte. Keine Upload/Abruf-API.
- Mobile: kein Upload im Einlagern; kein Fetch beim Auslagern -> Foto nie geladen.

## 3. MHD-Workflow / Graubild
- `_onBarcodeDetected`: springt direkt auf `ScanPhase.done` (Zeile 345/375) statt `ScanPhase.mhd` (Zeile 307/318). Testbench (`ocr_testbench_page.dart`) verwendet `CameraController` korrekt.
- Graues Bild: `_controller` nie initialisiert / leeres Dummy-Widget.

## 4. Kamera-Fenster
- Container bei `done` nicht minimiert: kein `if (_phase==done) SizedBox.shrink()` oder `Visibility`-Toggle im Layout.
