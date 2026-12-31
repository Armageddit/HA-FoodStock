# Spezifikation: Neugestaltung scan_page.dart (t_7663c39a, Hermine)
Nur Analyse / Spezifikation — keine Produktivcode-Änderung.

## 1. Inspektion scan_page.dart (2689 Zeilen)
- Architektur: `_ScanPageState` mit `ScanPhase {barcode, mhd, done}` und `ScanMode {einlagern, auslagern}`.
- Kameraintegration: `MobileScannerController` (barcode) + `ImagePicker` (Systemkamera-Fallback für MHD-OCR) + `CustomPainter` ROI-Overlay (`_MhdOverlayPainter`).
- Altlasten/Workarounds: Systemkamera-Fallback-Button (`_scanMhdWithSystemCamera` Z.445), ausgeblendeter Debug-Overlay (`_showOcrDebug` Z.144 / `_CropDebugThumbnail` Z.1143), provisorische `_reopenMhdCamera`-Re-Init-Logik (Controller dispose/recreate Z.414), überladene MHD-Zeile mit 3 Dropdowns + 2 Buttons (Z.1545-1642).
- Fehlerbehandlung: Kopierbare Fehleranzeige (`_copyToClipboard`) vorhanden, aber Text in Container nicht vollständig lesbar (Ellipsis bei langen API-Fehlern).

## 2. Architektur-Plan (CameraX / MobileScanner sauber)
- EAN-Scan: `MobileScanner` mit `onDetect` bleibt als Standard (v0.0.31 OK).
- MHD-OCR: Statt Systemkamera-Fallback (`ImagePicker`) auf `MobileScannerController.buildCameraView()` + ROI-Overlay (`_MhdOverlayPainter`) umstellen — einheitlicher Controller, kein Re-Init.
- Workflow: EAN → Produktdaten laden → MHD-Zone (Live-Preview mit Overlay) → Foto/Frame → OCR (`_saveFrameImage`) → Datum füllen → Formulardaten → Speichern.

## 3. UI/UX-Spezifikation (an Hephaistos)
- Layout: Kamera oben (flex 2), Formular unten (flex 1, `SingleChildScrollView`). Keine Überlappung.
- MHD-Zeile: Dropdowns (Tag/Monat/Jahr) in kompakter Reihe, Kamera-Button und Neu-Aufnahme-Button UNTER den Dropdowns, nicht darüber.
- Fehlermeldungen: Vollständige lesbare Texte, nicht nur `TextOverflow.ellipsis` — ggf. auf zweizeilig oder Dialog auslagern.
- Lagerort-Dialog (`_showQuickLocationAddDialog`): Admin-Fehler explizit melden (403 bei nicht-Admin), sonst einfach hinzufügen.
- Keine neuen Packages (User-Regel Phase 4 / kein Barcode-Service/Camera-Package); nur Refactoring innerhalb bestehender Imports.

## 4. Offen / Risiken
- `mobile_scanner` Upgrade-Pfad zu CameraX-Bridge (v0.0.31 bestätigt, keine weitere Änderung nötig).
- OCR-Text-Parsing (`_datePattern`) bleibt als Fallback; keine ML-Kit-Änderung erforderlich.
- Keine Backend-/DB-Änderung; `scan_service.dart` (Z.91 `scanImage` Mock) muss später echt implementiert werden — außerhalb dieses Tasks.
