# Spec v0.0.7: 5 UX-Features & Zentrale Versionierung

Status: Spezifikation (nur schreiben) — KEINE Implementierung, KEINE Packages, KEINE Patches.
Zielversion: 0.0.7 (+8)

## 1. Zentrale Versionskonstante
- Neue Datei: `lib/core/app_version.dart` → `const String appVersion = '0.0.7';`
- `pubspec.yaml`: `version: 0.0.7+8`
- Ersetze alle hardcodierten Strings in `login_page.dart`, `settings_page.dart`, Drawer, etc. durch Bezug auf `appVersion`.
- Keine verteilten Strings mehr.

## 2. UX-Features

### 2.1 Lagerort-Dropdown Live-Reload
- Nach Dialog/Schnellanlage: Dropdown-Liste sofort aktualisieren; neu erstellter Lagerort als aktiver Wert setzen.

### 2.2 Kamera nach Barcode-Erfassung minimieren
- Nach erfolgreichem Scan: Kamera-Bereich als schmale Leiste (EAN + "Erneut scannen").
- Ziel: Formular vollständig ohne Scroll sichtbar.

### 2.3 MHD-OCR-Härtung
- Regex/Textparsing erweitern: `TT.MM.JJJJ`, `TT.MM.JJ`, `TT/MM/JJJJ`, `TT-MM-JJJJ`.
- Schlüsselwörter: MHD, EXP, BBD. OCR-Ergebnis robust parsen.

### 2.4 Integrierte Kamera für MHD
- Statt `image_picker` (externe System-App): integrierter Kamera-Viewfinder (bestehender Controller / eingebettet). Keine neue native App.

### 2.5 Produktfoto Galerie + Zuschnitt
- Zusätzlich zur Kamera: `ImageSource.gallery` anbieten.
- Einfacher Zuschnitt / Formatierung vor Speichern.

## 3. Constraints / Risiken
- Keine neuen Packages (User-Regel).
- `mobile_scanner` 5.2.3 bleibt; CameraX-Fallback für S25 beibehalten.
- Auth-Hygiene: Keine Token/Passwort-Logs.
