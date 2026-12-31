# Spec: Scan-Page Fixes, Kamera-Vergleich & Lagerort-Fehler (t_845336a1)

Nur Analyse — keine Code-Änderung.

## 1. Unnötiges EAN-Bild
- `MobileScannerController` init: `returnImage: true` (Z.176), `mobile_scanner`-Lib.
- `_productImagePath` (Z.116) wird durch `_takeProductImage()` (Z.841) gesetzt und als `File(_productImagePath!)` in `_buildProductImageWidget` (Z.1755) angezeigt.
- Spezifikation: Bild-Widget ausblenden / auf `SizedBox.shrink()` setzen; Zustand `_productImagePath` nicht löschen (für später evtl. behalten).

## 2. Kamera-Architektur (EAN vs MHD)
- EAN verwendet `mobile_scanner` (Package `mobile_scanner`, Z.5), Controller mit `returnImage: true`; Live-Vorschau stabil wegen integrierter CameraX-Bridge.
- MHD verwendet `_takePhoto` / `_takePhotoWithSystemCamera` (ImagePicker / System-Kamera), kein `mobile_scanner`; deswegen instabiler, kein Live-Preview.
- Empfehlung: MHD künftig auf denselben `MobileScannerController`-Pfad umstellen (ROI-Overlay `_MhdOverlayPainter` Z.35-90 bereits vorhanden).

## 3. UI-Überdeckung (Buttons über Jahr-Dropdown)
- `_buildStorageLocationField` / MHD-Buttons liegen oberhalb der Datum-Dropdowns.
- Fix: Buttons und Kamera-Trigger nach unten (unterhalb Tag/Monat/Jahr) verschieben.

## 4. Lagerort-Erstellung fehlgeschlagen
- `_showQuickLocationAddDialog` (Z.2618) ruft `_storageService.createLocation` (Z.2661) → `POST /storage-locations`.
- Backend (`main.py` Z.252): `create_location` benötigt `_: Admin` (Admin-Rolle).
- Fehlerursache: Normaler User hat nicht Admin-Rechte → 403; Service wirft Exception → SnackBar zeigt Fehler.
- Fix-Optionen: (a) Backend-Endpunkt auf `CurrentUser` ändern, (b) Dialog nur für Admin erlauben mit expliziter Fehlermeldung, (c) Service-Validierung vor Call.

## Risiken / offen
- `mobile_scanner`-Upgrade-Pfad (siehe t_9b23047f, Camera Android 16) nicht geprüft.
- Keine Produktivcode-Änderung durchgeführt; Spezifikation zur Freigabe.
