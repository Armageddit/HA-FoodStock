# Spezifikation v0.0.9 – 5 kritische Fixes (Cursor, MHD-Button, Kamera-ROI/Verzerrung, /tmp-Bug & Speichern)

## Fehlerberichte des Nutzers (S25 / v0.0.8):

### 1. Produktname Textfeld-Bug (Cursor springt)
- **Symptom**: Der Cursor springt wieder an den Anfang / tippt rückwärts.
- **Ursache**: `TextEditingController` wird beim Rebuild neu erzeugt oder sein `text` in `setState()` überschrieben. Controller muss strikt persistent im State deklariert und initialisiert werden.

### 2. Fehlender Kamera-Button beim MHD
- **Symptom**: Neben/im MHD-Feld fehlt der Auslöse-Button für die Datumsaufnahme.
- **Erwartetes Verhalten**: Button sollte sichtbar und funktionsfähig sein, um ein Foto für MHD-OCR auszulösen.

### 3. Kamera verzerrt + Ziel-Rechteck (ROI Overlay & Crop)
- **Symptom**: Die Vorschau ist verzerrt (AspectRatio / BoxFit).
- **Vorgabe**: Vorschau muss unverzerrt sein (`BoxFit.cover`).
- **Visuelles Rechteck**: Überlagertes rechteckiges Overlay (Zielrahmen) für das MHD.
- **Crop vor OCR**: Das aufgenommene Bild muss vor der OCR-Übergabe genau auf diese Bounding Box zugeschnitten werden (Crop), damit ML-Kit nur das Datum auswertet.

### 4. Schwere Crash: `/tmp` Pfad unter Android
- **Fehlermeldung**: `PathAccessException: Cannot open file, path = '/tmp/mhd_capture_...' (OS Error: Permission denied, errno = 13)`
- **Ursache**: Hardcodierter Linux-Pfad `/tmp/`! Auf Android verboten!
- **Vorgabe**: Zwingend `path_provider` nutzen (`await getTemporaryDirectory()`), um temporäre Bilder im App-Cache-Ordner zu speichern!

### 5. Speichern fehlgeschlagen
- **Ursache analysieren**: Schlägt der API-Aufruf fehl wegen des fehlerhaften `/tmp`-Bildpfads, ungültigem Datumsformat oder Backend-Error?
- **Vorgabe**: Genauen Fehler (HTTP-Status / Message) im Snackbar/Dialog anzeigen, nicht nur "Speichern fehlgeschlagen".

## Versionierung
- In `lib/core/app_version.dart`: `0.0.9`, Build `10`.
- In `pubspec.yaml`: `0.0.9+10`.

## Constraints
- Worktree: `/home/arma/HA-FoodStock/worktrees/hep3/mobile`
- Nutzung von `path_provider` für temporäre Dateien auf Android (kein `/tmp/`).
- Controller-Persistenz sicherstellen (kein Neu-Erzeugen bei Rebuild).
- Kamera-Vorschau mit `BoxFit.cover` und ROI-Overlay implementieren.
- Crop-Bounding-Box vor OCR-Übergabe sicherstellen.
- Fehlerbehebung bei Speichern: HTTP-Status und Message im UI anzeigen.