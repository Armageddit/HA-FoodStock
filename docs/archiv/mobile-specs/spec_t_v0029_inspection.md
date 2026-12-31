# Inspektion v0.0.29 — Befunde (Nur-Lesen, keine Änderungen)

**Version:** pubspec.yaml 0.0.29+29; core/app_version.dart 0.0.29 — stimmt mit Anzeige überein.
**Build:** letzter Commit ist 463858a (Referenz-Stand); lib/ uncommitted (ScanPage, OcrTestbench, Settings, API-Client) liegt im Arbeitsbaum, nicht im Release-Build.
**No flutter clean / --release nach Layout-Änderung nachweisbar; Build-Cache nicht geprüft (nur Lesen erlaubt).

## 1. ocr_testbench_page.dart (build-Ordnung, Zeilen 392–753)
Reihenfolge exakt: Info-Karte → Kamera-Card (Stack, ROI) → Modus-Toggle (fullImage, CameraX) → Buttons (System-Kamera, MHD) → Bildvorschau (_buildImagePreview) → Debug-Info → OCR/Fehler-Card.
- _buildActionButtons / _buildPreviewSection / _buildImagePreviewSection als separate Methoden nicht vorhanden; Buttons inline (Z585), Vorschau via _buildImagePreview() (Z601).
- CameraX-Switch (Z571, _useCameraX, default false) sichtbar; funktional unverändert, weil _takePhoto() immer _controller.takePicture() nutzt und _useCameraX nur Preview-Pfad steuert (Spek spec_t_testbench_layout_and_camerax_capture.md bestätigt).
- Keine Layout-Reihenfolge-Umstellung umgesetzt: Einstellungen bleiben oben, Buttons nicht direkt unter Vorschau.

## 2. scan_page.dart (MHD-Phase)
ScanPhase {barcode, mhd, done}; MHD-Eingabe als Textfelder (Day/Month/Year) + Dropdown/Picker für Lagerort; Buttons (Speichern) und Dropdowns vorhanden (Z~400+). Keine Code-Änderung nötig für diese Inspektion.

## 3. Schluss — Warum "nichts geändert":
- Layout-Spezifikation (testbench) liegt als Spek vor, wurde nicht in build() übernommen.
- Uncommitted lib/ enthält ScanPage-Integration, aber ocr_testbench build() unverändert.
- Version 0.0.29 korrekt; Build-Status: Arbeitsstand ≠ Release (kein Clean/Release nach Layout-Spez).

Keine Produktivcode-Änderungen vorgenommen. Nur-Recherche.
