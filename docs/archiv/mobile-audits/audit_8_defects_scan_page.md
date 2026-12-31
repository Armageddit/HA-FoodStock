# Audit 8 Scan-Page-Mängel — `scan_page.dart`

Audit-Status: ANALYSE ABGESCHLOSSEN (Nur-Lesen, keine Änderungen)

## 1. EAN-Bild noch sichtbar (Zeile ~1736–1818, `_buildProductImageWidget`)
- Fehler: Widget rendert immer das Produktbild (72×72), auch wenn `_scannedProductBase64`/`_scannedProductRemoteImageUrl` leer.
- Korrektur: `SizedBox.shrink()` zurückgeben, wenn kein Bild geladen — oder Widget komplett ausblenden für EAN-Phase.

## 2. MHD-Foto nicht möglich (Zeile ~404–434, ~439)
- Fehler: `_captureMhdPhotoIntegrated()` startet Scanner neu und wartet 15s — kein direkter Frame-Capture. `_scanMhdWithSystemCamera()` (439) ruft `ImagePicker` auf statt CameraX.
- Korrektur: `_captureMhdPhotoIntegrated()` muss auf Frame-Capture (`_saveFrameImage`) basieren, nicht auf Systemkamera.

## 3. MHD-Layout überdeckt (Zeile ~1539–1637)
- Fehler: MHD-Dropdowns (Day/Month/Year) und Buttons (Kamera, Refresh) liegen in einer `Row`; der `ElevatedButton` (1618) und `IconButton` (1630) sind rechts neben dem Jahr-Dropdown und überdecken es bei kleinen Bildschirmen.
- Korrektur: Buttons unter die Dropdowns verschieben (`Column` statt `Row` oder `Wrap`).

## 4. Systemkamera statt CameraX (Zeile 10, 144, 439–506)
- Fehler: `import 'package:image_picker/image_picker.dart';` (Z.10), `_imagePicker` (Z.144), `_scanMhdWithSystemCamera()` (Z.439) nutzt `ImagePicker()`.
- Korrektur: `ImagePicker` entfernen; `_scanMhdWithSystemCamera()` durch `_captureMhdPhotoIntegrated()` (CameraX) ersetzen.

## 5. "Erfassung abgeschlossen" zu groß (Zeile 1305–1319, `_buildDoneCamera`)
- Fehler: `Expanded` + `Center` + `Column` mit großem Icon/Text nimmt ~50% Formularhöhe ein.
- Korrektur: Kompaktes Banner (z.B. `Container` mit 40px Höhe, `Text` 12pt, `Icon` 24px) statt `Expanded`.

## 6. Lagerort-Erstellung 403 (Zeile 2611–2682, `_showQuickLocationAddDialog`; `storage_location_service.dart` 18–25)
- Fehler: `POST /storage-locations` (Z.19) wirft bei fehlendem Token oder falscher Rolle `403`. `FoodStockApiClient._headers()` (Z.27–32) fügt nur `Authorization: Bearer` hinzu — kein `Content-Type`-Problem, aber Auth fehlt oder Backend erwartet Admin für `POST`.
- Korrektur: Authentifizierung prüfen; ggf. Endpunkt-Rechte im Backend (`main.py`) prüfen (`/storage-locations` POST-Methode).

## 7. Produktfoto nicht gespeichert/geladen (Zeile ~806–838; `product_service.dart`; Backend `main.py`)
- Fehler: Keine Methode in `ProductService` für `/products/{id}/image`. Backend hat `image_path` (Modell) aber keine explizite Upload/Download-Route sichtbar.
- Korrektur: Endpunkte `/products/{id}/image` (GET/PUT) im Backend und Client implementieren; `_takeProductImage()` muss Upload durchführen.

## 8. Auslagern: Bild-Zuweisung unsinnig (Zeile ~2115–2197, `_buildAuslagernProductImageWidget`)
- Fehler: `_buildAuslagernProductImageWidget()` hat `onTap: _takeProductImage` und `FilledButton` ("Add") — erlaubt neues Bild beim Auslagern.
- Korrektur: `onTap: null`, `FilledButton` auf `Icon(Icons.image)` ohne Interaktion ändern; nur Anzeige von `_auslagernProductImagePath` / `_auslagernProductBase64` (nur Lesen).

---
Fakten: Alle 8 Defekte bestätigt durch direkte Code-Inspection der Dateien `lib/ui/scan_page.dart`, `lib/services/*.dart`, `backend/foodstock/app/main.py`. Keine Schreiboperation durchgeführt (Nur-Lesen). Korrekturen sind Spezifikationen, nicht Patches.
