# Spec v0.0.11 – Kamera-Entzerrung, sichtbares ROI-Overlay, Crop-Debug-Bild & Wording

## Übersicht
Spezifikation v0.0.11 (Build 12) reagiert auf Nutzer-Feedback zu v0.0.10 (Build 11):

1. EAN-Scan: Einwandfrei (bestätigt).
2. Live-Kamera-Vorschau verzerrt (S25) → `AspectRatio` + `BoxFit.cover`.
3. MHD-ROI-Overlay nicht sichtbar → hochkontrastiges Rechteck 80 % Breite / ~70 dp Höhe, zentriert.
4. Button-Wording: "Foto aufnehmen (Datum anpeilen)"; Fehlertext: "Kein Mindesthaltbarkeitsdatum erkannt..."
5. Debug: `_croppedImageFile` als Vorschau unter OCR-Rohtext.
6. Copy-on-Tap für Fehlermeldungen / OCR-Debug (`Clipboard.setData` + Toast).
7. Grüner Re-Take-Button (MHD erneut): Controller reaktivieren, MHD-Ansicht öffnen.

## Technische Details
- `scan_page.dart`: `_buildMhdCamera`, `_RoiOverlayPainter`, `_cropToRoi`, `_buildFormArea`
- `lib/core/app_version.dart`: 0.0.11 / 12; `pubspec.yaml`: 0.0.11+12
- Keine neuen Packages; nur UI/State-Fixes im bestehenden `scan_page.dart`

## Constraints
- Workspace: `/home/arma/HA-FoodStock/worktrees/hep3/mobile`
- Keine Backend-Änderungen, kein Commit notwendig (Spezifikation)
