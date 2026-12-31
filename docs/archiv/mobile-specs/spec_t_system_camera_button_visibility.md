# Spec t_system_camera_button_visibility

## Analyse von `lib/ui/ocr_testbench_page.dart` (v0.0.24):

### 1. Implementierungsstand:
- **Button-Implementierung**: 
  - `_takePhotoWithSystemCamera()` (Zeilen 203-240): ImagePicker mit ImageSource.camera, maxWidth 1920, maxHeight 1080, imageQuality 85
  - Button in Steuerleiste (Zeilen 458-462): `ElevatedButton.icon` mit `Icons.photo_camera_outlined` + "Foto über System-Kamera"
  - Button im Fehlerbereich (Zeilen 411-415): `OutlinedButton.icon` mit `Icons.copy` + "Fehlermeldung kopieren" (Clipboard-Handling)

### 2. UI-Struktur:
- **Kamera-Card** (Zeilen 344-451): 
  - height: 320, `Clip.antiAlias`, Stack mit Kamera-Vorschau (wenn `_isCameraReady`) 
  - Fehler-Overlay (schwarzer Container) bei `_error != null` (Zeilen 374-441): zeigt "Kamera nicht verfügbar" + Fehlertext
- **Steuerleiste** (Zeilen 455-470):
  - `Row(mainAxisAlignment: center)` mit 2 Buttons:
    - "Foto über System-Kamera" (ElevatedButton.icon, Zeile 458-462) → **immer sichtbar, aber nicht im Fehlerbereich**
    - "MHD fotografieren" (ElevatedButton.icon, Zeile 465-468) → nur bei `_isCameraReady`
- **Fehlerbereich**:
  - "Stattdessen System-Kamera nutzen" (411-415) → `OutlinedButton.icon` in roter Box
  - "Kamera neu starten" (417-419) → `ElevatedButton.icon` (refresh-Symbol)
  - "Fehlermeldung kopieren" (402-409) → `OutlinedButton.icon` (Clipboard)

### 3. Root-Cause der Unsichtbarkeit:
- **Keine falsche if-Bedingung**: Der Button ist im Widget-Baum (458-462), aber:
  - Er ist **nicht im Fehlerbereich** (roter Box), sondern oberhalb der Kamera-Card
  - **Keine klare Sichtbarkeit**: Er ist nur ein normaler Button in der ListView, kein Haupt-Button mit kontrastreicher Darstellung
  - **Layout-Probleme**: Auf dem S25 Ultra (großes Display) könnte die ListView den Button außerhalb der sichtbaren Fläche positionieren, wenn die Kamera-Card (320px) den Screen füllt

### 4. Anforderung:
- Der Button **"System-Kamera nutzen (1080p)"** muss **immer und unübersehbar** sein:
  - **Im Steuerleiste**: Sichtbar als Haupt-Button (z.B. mit kontrastreicher Darstellung)
  - **Im Fehlerbereich**: Direkt neben "Kamera neu starten" und "Fehlermeldung kopieren" (roter Box)

### 5. Lösungsempfehlung:
- **Option A (empfohlen)**: 
  - Verschieben des "Foto über System-Kamera"-Buttons in den Fehlerbereich (roter Box) 
  - Positionierung: Direkt neben "Kamera neu starten" (417-419) und "Fehlermeldung kopieren" (402-409)
  - Gestaltung: Als `ElevatedButton.icon` mit klarem Label "Foto über System-Kamera" (gleichwertig zu "Stattdessen System-Kamera nutzen" in 411-415, aber mit positivem Label)
- **Option B**: 
  - Den Button im Steuerleiste als **fixiertes Haupt-Button** markieren (z.B. durch `ElevatedButton` mit `colorScheme.primary` statt `outlined`)

### 6. Konsequenz:
- Keine Code-Änderung erforderlich für Funktionalität (Button existiert und funktioniert)
- **UI-Visibility-Fix**: Die Positionierung und Darstellung im Fehlerbereich muss angepasst werden, um die Anforderung zu erfüllen.

## UI-Struktur-Spezifikation:
- **Fehlerbereich** (roter Box, `_error != null`):
  - Oben: "Fehlermeldung kopieren" (Outline-Button)
  - Mitte: "Kamera neu starten" (Elevated-Button)
  - Unten: **"System-Kamera nutzen (1080p)"** (Elevated-Button, klar sichtbar)
- **Steuerleiste** (normaler Zustand):
  - "Foto über System-Kamera" → **nicht mehr im Steuerbereich**, sondern im Fehlerbereich positioniert
  - "MHD fotografieren" → weiterhin in Steuerleiste (wenn bereit)
  - "Kamera neu starten" → in Fehlerbereich

Die Spezifikation ist fertig. Jetzt kann ich das Task abschließen.