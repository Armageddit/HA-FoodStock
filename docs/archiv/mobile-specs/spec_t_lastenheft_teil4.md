# Lastenheft Teil 4 — Benutzerinteraktion & UI-Abläufe (v0.0.14 / 2026-09-24)

**Status:** Spezifikation (nur Beschreibung, keine Implementierung)  
**Scope:** Tab-Navigation, Popover, Dialoge (QRCode-Scanner, QR-Crop, Datepicker), Debug-Toggle UI, Toast/Fehleranzeigen, Fokusierung & Validierung, haptisches Feedback, Umgang mit Transitionen/Moduswechseln.  
**Workspace:** `/home/arma/HA-FoodStock/worktrees/hep3/mobile`  
**Autor:** Hermine (Technische Leitung)  
**Prüfbar:** Ja — jede Untersektion enthält Akzeptanzkriterien und Verifikation.

---

## 1. Ziel und Abgrenzung

Dokumentiert die UI-Interaktion und Interaktionsflüsse für die Mobile-App (Flutter 3.47.2), ohne neue Packages und ohne Backend-Änderungen. Bezug zu bestehenden Spezifikationen: v0.0.8 (In/Out-Stock), v0.0.11 (ROI-Overlay/Camera-Entzerrung), v0.0.13 (10 UX-Fixes inkl. Debug-Toggle, Produktbild, FIFO-Kontrast).

**In Scope:**
- Tab-Navigation (`IndexedStack` + `NavigationBar` in `main.dart`).
- Scan-Page UI-Abläufe (Einlagern/Auslagern), MHD-Kamera, QR-Scanner.
- Popover (PopupMenuButton für Lagerorte in `settings_page.dart`).
- Dialoge (Datepicker, QR-Code-Crop-Vorschau, Produktbild-Auswahl `showDialog`, Löschen-Bestätigung, Fehler-Dialog).
- Debug-Toggle UI (`show_ocr_debug` in `SharedPreferences`, ROI-Overlay, OCR-Rohtext, Crop-Debug-Bild).
- Toast / Fehleranzeigen (`ScaffoldMessenger.showSnackBar`, Inline-Fehlerbanner, Copy-on-Tap).
- Fokusierung (`TextEditingController`, Auto-Fokus bei Moduswechsel, Validierung per `Form`-Key in `settings_page.dart`).
- Haptisches Feedback (`HapticFeedback`-Aufrufe für Scan, Speichern, Löschen, Moduswechsel).
- Transitionen/Moduswechsel (Einlagern ↔ Auslagern in `_ScanPageState`, Lifecycle-Resume in `didChangeAppLifecycleState`, Navigation mit `IndexedStack`).

**Out of Scope:**
- Backend-APIs (bleiben unter `192.168.66.10:8000`).
- Auth-Fluss-Änderung (nur UI-Feedback, keine Token-Logik).
- Neue Packages (Regel: KEINE neuen Abhängigkeiten hinzufügen).

---

## 2. Fakten aus aktuellem Stand

- `main.dart` definiert `MainNavigation` mit `IndexedStack` und 7 Tabs (`Start`, `Scannen`, `Bestand`, `Bald ablaufend`, `Einkaufsliste`, `Produkte`, `Einstellungen`).
- `ScanPage` (`scan_page.dart`) verwendet `ScanPhase` (`barcode`, `mhd`, `done`) und `ScanMode` (`einlagern`, `auslagern`). Mode-Umschaltung via `_toggleMode()` (Stoppt Scanner, setzt `_mode`, startet Scanner neu).
- MHD-Overlay (`_MhdOverlayPainter`) zeigt ROI-Zone (80 % Breite, 70 dp Höhe, zentriert) und grüne Umrandung mit Eck-Kreuzen.
- `showDialog`-Nutzung im Code: Produktbild-Auswahl (`camera` / `gallery`), Löschen-Bestätigung (Lagerort), Fehler-Dialog (nur Text, kein Bild).
- `SharedPreferences` speichert `show_ocr_debug`; UI zeigt `_ocrRawText` und `_croppedImageFile` als Thumbnail (`_CropDebugThumbnail`).
- Fehleranzeige als Inline-Container mit `ColorScheme.errorContainer` und Kopieren-Button (`_copyToClipboard`).
- Toast via `ScaffoldMessenger.showSnackBar` bei Erfolg (`'Eintrag erfolgreich gespeichert.'`) und Fehler (`'Fehler: ...'`).
- Fokus: EAN-Feld bleibt editierbar in `ScanPhase.barcode`; `_productNameController` und `_eanCodeController` persistent.
- Keine `HapticFeedback`-Aufrufe im aktuellen Code sichtbar; diese sind als neue UI-Interaktion zu ergänzen.

---

## 3. Tab-Navigation (Bottom Navigation)

### 3.1 Struktur und Verhalten
1. Navigation erfolgt über `NavigationBar` mit `labelBehavior: alwaysShow`.
2. `IndexedStack` behält den Zustand aller Seiten; der aktuelle Index wird durch `selectedIndex` gesteuert.
3. Tab-Wechsel aktualisiert `_currentIndex`; die Seite bleibt im Stack erhalten (kein Neu-Rendern des gesamten Baums, außer bei `rebuild` der `IndexedStack`-Kinder).

### 3.2 Anforderungen
|| Anforderung | Prüfkriterium |
||---|---|
| T1 | NavigationBar zeigt alle 7 Tabs korrekt an | Sichtbare Labels und Icons stimmen mit `_NavItem` überein |
| T2 | `IndexedStack` behält Zustand bei Tab-Wechsel | Rückkehr zur vorherigen Seite zeigt unveränderten Zustand |
| T3 | `ScanPage` bleibt im Stack, wenn zwischen Tabs gewechselt wird | `_phase` und `_mode` bleiben erhalten (außer bei explizitem Reset) |
| T4 | `Einstellungen`-Tab zeigt `Debug-Toggle` und `Show OCR Debug` korrekt | Zustand `show_ocr_debug` wird aus `SharedPreferences` gelesen |

---

## 4. Popover und Dialoge

### 4.1 Popover (PopupMenuButton)
- `PopupMenuButton<String>` in `settings_page.dart` für Lagerorte (`edit` / `delete`).
- Auswahl triggert `setState` und ggf. `showDialog` (Löschen-Bestätigung).

**Anforderungen:**
- Menu-Items müssen mindestens 48×48 dp Touch-Target haben (`constraints` prüfen).
- `PopupMenuButton` zeigt `value` korrekt (Edit → Bearbeiten-Dialog; Delete → Löschen-Dialog).

### 4.2 Dialoge
| Dialog-Typ | Ort | Trigger | Verhalten |
|---|---|---|---|
| **QRCode-Scanner** | `scan_page.dart` (MHD-Phase) | `_buildMhdCamera` zeigt `MobileScanner` mit `overlayBuilder` und `errorBuilder` | Nach erfolgreichem Scan (`_onBarcodeDetected`) wechselt Phase zu `mhd` (`barcode` → `mhd`) |
| **QR-Code-Crop** | `_CropDebugThumbnail` (`scan_page.dart`) | `InkWell` auf Thumbnail zeigt `ScaffoldMessenger.showSnackBar` (`'Crop-Debug-Bild: siehe Vorschau'`) | Keine eigene Dialog-Ansicht; nur SnackBar-Feedback |
| **Datepicker** | `scan_page.dart` (Einlagern/Auslagern) | `DropdownButtonFormField` (Tag, Monat, Jahr) als manueller Datepicker; Kalender-Picker nicht als `showDatePicker` implementiert | Manuelle Auswahl überschreibt OCR-Wert vollständig; Dropdown bleibt editierbar, wenn `_phase != barcode` |
| **Produktbild-Auswahl** | `scan_page.dart` | `showDialog` mit `AlertDialog` (`camera` / `gallery`) | Auswahl führt zu `_imagePicker.pickImage`; Ergebnis in `_productImagePath` und `_hasProductImage` |
| **Löschen-Bestätigung** | `settings_page.dart` | `_showDeleteConfirmation` (Dialog) | `AlertDialog` mit `TextButton` (`Ja`/`Nein`); bei `Ja` wird `_deleteLocation` aufgerufen |
| **Fehler-Dialog** | `scan_page.dart` (nur als Inline-Banner, kein `AlertDialog`) | `_error != null` zeigt Inline-Container | Keine separate Dialog-Ansicht; Fehler als Banner unter Formular |

### 4.3 Anforderungen
|| Anforderung | Prüfkriterium |
||---|---|
| D1 | `showDialog` für Produktbild zeigt `camera` und `gallery` korrekt | Auswahl führt zu Bild-Pick mit `ImagePicker` |
| D2 | Löschen-Dialog zeigt Bestätigungstext (`'Möchtest du "..." wirklich löschen?'`) | Text enthält den Lagerortnamen |
| D3 | Datepicker-Dropdowns (`DropdownButtonFormField`) sind editierbar, wenn nicht in Barcode-Phase | `_phase != ScanPhase.barcode` aktiviert `onChanged` |
| D4 | `PopupMenuButton` zeigt `edit` und `delete` korrekt | `value` stimmt mit Aktion überein |

---

## 5. Debug-Toggle UI

### 5.1 Debug-Toggle (Einstellungen)
- `SwitchListTile` (`secondary: Icon(Icons.bug_report)`), gebunden an `_showOcrDebug` und `_toggleOcrDebug`.
- Speichert Zustand in `SharedPreferences` (`key: 'show_ocr_debug'`).

### 5.2 Debug-Anzeige (Scan-Page)
Wenn `_showOcrDebug == true` und MHD-Phase aktiv:
- `_ocrRawText` als monospaced Text unter dem MHD-Feld (`OCR Debug` Label + `Kopieren` Button).
- `_croppedImageFile` als Thumbnail (`_CropDebugThumbnail`, 96×72 dp, `Icon(Icons.crop)` unten rechts) im oberen Bereich des MHD-Overlays.

**Anforderungen:**
|| Anforderung | Prüfkriterium |
||---|---|
| DT1 | Toggle speichert Zustand dauerhaft (`SharedPreferences`) | App-Neustart lädt gleichen Zustand |
| DT2 | Debug-Anzeige zeigt `_ocrRawText` korrekt (inkl. `(Noch kein Text erkannt)` als Fallback) | Text sichtbar und kopierbar |
| DT3 | Crop-Debug-Bild (`_croppedImageFile`) wird als Thumbnail angezeigt | `Image.file` lädt Datei ohne Fehler |
| DT4 | `Copy-to-Clipboard` kopiert Text (`Clipboard.setData`) und zeigt Toast (`SnackBar`) | Toast mit `duration: Duration(seconds: 1)` |

---

## 6. Toast / Fehleranzeigen

### 6.1 Erfolg-Toast
- `ScaffoldMessenger.showSnackBar` mit `backgroundColor: Theme.of(context).colorScheme.error` bei Fehlern; Standardfarbe (`primary`) bei Erfolg.
- Dauer: Fehler 4 s, Erfolg 2 s.

### 6.2 Fehleranzeigen
- Inline-Container (`Container` mit `cs.errorContainer`, `BorderRadius.circular(8)`, `border` mit `cs.onErrorContainer.withAlpha(60)`) unter dem Formular.
- Enthält `Icon(Icons.error_outline)`, Fehlertext (`Text`), und Kopieren-Button (`Icon(Icons.copy)`).
- Text kopierbar (`_copyToClipboard`) → Toast (`SnackBar`) mit `Text('Kopiert')`.

**Anforderungen:**
|| Anforderung | Prüfkriterium |
||---|---|
| F1 | Fehlerbanner zeigt alle notwendigen Informationen (`_error`-String) | Keine Credentials oder Token-Informationen sichtbar (nur Fehlermeldung) |
| F2 | Fehlerbanner hat hohe Kontrast-Ratio (`cs.errorContainer` vs. `cs.onErrorContainer`) | Sichtbar auf hellem und dunklem Hintergrund |
| F3 | Toast-Dauer entspricht Vorgabe (Fehler: 4 s, Erfolg: 2 s) | `duration` korrekt gesetzt |
| F4 | `Copy-on-Tap` funktioniert für Fehlertext und OCR-Rohtext | Clipboard enthält kopierten Text |

---

## 7. Fokusierung & Validierung

### 7.1 Fokus-Fluss
- `TextEditingController` (`_eanCodeController`, `_productNameController`) persistent (nicht bei jedem Rebuild neu erzeugt).
- Nach erfolgreichem Barcode-Scan (`_onBarcodeDetected`): `_loading = true`, `_phase` wechselt zu `mhd` (Einlagern) oder `done` (Auslagern).
- Fokus wird nicht explizit verschoben; der Benutzer kann manuell ins nächste Feld tippen. (Hinweis: Keine explizite `FocusNode`-Steuerung im aktuellen Code; als Erweiterung vorgesehen.)
- Validierung erfolgt über `Form` (`GlobalKey<FormState>`) in `settings_page.dart` (`_validateUrl`) und manuell (`_isSaveEnabled`) in `scan_page.dart`.

### 7.2 Validierungsregeln
|| Feld | Regel | Fehleranzeige |
||---|---|---|
| EAN | Nicht leer; 8/13-stellig (EAN-8/EAN-13) | Inline-Banner: `'Ungültige EAN'` (nur wenn manuell eingegeben und leer) |
| Produktname | Nicht leer (`trim().isNotEmpty`) | Inline-Banner: `'Produkt nicht gefunden — bitte Name manuell eingeben.'` |
| Menge | Ganze Zahl >= 1 | Speichern-Button deaktiviert (`_isSaveEnabled == false`) |
| MHD | Gültiges ISO-Datum (`YYYY-MM-DD`) | Inline-Banner: `'OCR nicht erfolgreich — Datum manuell eingeben.'` |
| Lagerort | Gültige ID aus `_locations` | Speichern-Button deaktiviert (`_selectedLocationId == null`) |

### 7.3 Anforderungen
|| Anforderung | Prüfkriterium |
||---|---|
| V1 | Validierung verhindert Speichern bei ungültigen Pflichtfeldern | `_isSaveEnabled == false` deaktiviert Button |
| V2 | Fehlerbanner zeigt spezifische Meldung (nicht nur `'Fehler'`) | Text enthält konkrete Ursache (`_error`) |
| V3 | `Form`-Validierung in `settings_page.dart` (`_formKey`) funktioniert korrekt | `_validateUrl` liefert Fehler bei ungültiger URL |

---

## 8. Haptisches Feedback

**Aktueller Stand:** Keine `HapticFeedback`-Aufrufe im Code (`search_files` zeigt 0 Treffer).  
**Ziel:** Ergänzung als UI-Interaktion (ohne neue Packages; `flutter/services.dart` bereits importiert).

### 8.1 Vorgeschlagene Einsatzpunkte
|| Aktion | Haptisches Feedback | Ort im Code |
||---|---|---|
| Barcode erkannt | `HapticFeedback.lightImpact()` | `_onBarcodeDetected` (nach `_loading = false`) |
| MHD-Foto aufgenommen | `HapticFeedback.mediumImpact()` | `_saveFrameImage` (nach erfolgreichem `_scanService.scanImage`) |
| Produkt gespeichert | `HapticFeedback.heavyImpact()` | `_showSaveResultDialog` (nach `SnackBar`) |
| Lagerort gelöscht | `HapticFeedback.selectionClick()` | `_deleteLocation` (nach `showSnackBar`) |
| Moduswechsel (Einlagern ↔ Auslagern) | `HapticFeedback.lightImpact()` | `_toggleMode` (nach `_resetForNewMode`) |

### 8.2 Anforderungen
|| Anforderung | Prüfkriterium |
||---|---|
| H1 | `HapticFeedback` wird bei jedem kritischen Benutzer-Event ausgelöst | Keine fehlenden Aufrufe an den definierten Punkten |
| H2 | Keine übermäßigen Vibrationen (max. 1 pro Sekunde pro Aktion) | Keine doppelten Aufrufe bei schnellem Tippen |

---

## 9. Umgang mit Transitionen / Moduswechseln

### 9.1 Moduswechsel (Einlagern ↔ Auslagern)
- `_toggleMode()` in `_ScanPageState`:
  1. `_stopScannerSafely()` (Scanner stoppen).
  2. `setState` (`_mode`, `_resetForNewMode()`).
  3. `_startScannerSafely()` (Scanner neu starten).
- `_resetForNewMode()` setzt alle Formularfelder zurück (`_barcode`, `_productName`, `_quantity`, `_selectedLocationId`, `_mhdDay` etc.).
- `ScanPhase` wird auf `barcode` zurückgesetzt.

### 9.2 Lifecycle-Transitionen
- `initState()` startet Scanner (`_startScannerSafely()`), wenn Berechtigung erteilt (`_checkCameraPermission`).
- `didChangeAppLifecycleState()` (AppLifecycleState.resumed): Wenn `_phase == barcode` und kein Fehler (`_error == null`) und Scanner nicht aktiv (`!_scannerRunning`), wird Scanner neu gestartet.
- `dispose()` entfernt Observer, stoppt und entsorgt Controller.

### 9.3 Navigation/IndexedStack
- `IndexedStack` behält alle Seiten; `currentIndex` steuert Sichtbarkeit.
- `ScanPage` bleibt im Stack; `onNavigateToHome` (`_goToHome`) setzt `_currentIndex = 0` (Start-Tab) nach erfolgreicher Speicherung.

### 9.4 Anforderungen
|| Anforderung | Prüfkriterium |
||---|---|
| T1 | Moduswechsel stoppt und startet Scanner korrekt | Keine doppelte Controller-Instanz, kein graues Bild |
| T2 | Formular-Reset (`_resetForNewMode`) löscht alle Felder und setzt `_phase = barcode` | Keine verbleibenden Werte aus vorherigem Modus |
| T3 | Lifecycle-Resume startet Scanner nur bei `barcode`-Phase und fehlender Berechtigung/Fehler | Keine unerwünschten Re-Initialisierungen |
| T4 | Navigation zu Home (`_goToHome`) funktioniert nach Speichern und Auslagern | `_currentIndex` auf 0 gesetzt |

---

## 10. Fehlerfälle und erwartetes UI-Verhalten

|| Fall | UI-Reaktion | Verifikation |
||---|---|---|
| F1 | Barcode nicht gefunden (`_scannedProduct` = null) | Inline-Banner: `'Produkt nicht gefunden — bitte Name manuell eingeben.'`; Speichern bleibt deaktiviert, bis Produktname manuell eingegeben wird | `_error` gesetzt, `_isSaveEnabled` = false |
| F2 | Netzwerkfehler / Timeout (`_saveInProgress`) | Inline-Banner mit `cs.errorContainer`; Toast zeigt Fehler; Speichern-Button bleibt deaktiviert während `_loading = true` | Keine doppelten Speicherversuche |
| F3 | MHD nicht erkannt (`_ocrRawText` leer oder ungültig) | Inline-Banner: `'OCR nicht erfolgreich — Datum manuell eingeben.'`; Benutzer kann Datum manuell wählen (Drop-Down) oder neu aufnehmen (`_reopenMhdCamera`) | `_phase` bleibt `done` oder wechselt zurück zu `mhd` |
| F4 | Bild ungültig (PNG-Signatur falsch, zu klein, ROI außerhalb) | Inline-Banner mit spezifischem Fehlertext (`Exception`-Message); Benutzer kann neu aufnehmen (`_captureMhdPhotoIntegrated`) | Keine leeren Dateien im `/tmp/`-Pfad |
| F5 | Lagerort nicht ausgewählt (`_selectedLocationId == null`) | Speichern-Button deaktiviert (`_isSaveEnabled` = false); kein Fehlerbanner (nur Deaktivierung) | Keine Fehlermeldung nötig |
| F6 | Auth-Token abgelaufen (`401`) | Kein expliziter UI-Dialog; Fehler wird als Inline-Banner oder Toast angezeigt (`'Speichern fehlgeschlagen: 401'`) | Keine Token-Informationen in UI oder Logs |

---

## 11. Akzeptanzkriterien (prüfbar)

- [ ] **Tab-Navigation:** Wechsel zwischen allen 7 Tabs funktioniert; Zustand bleibt erhalten.
- [ ] **Scan-Flow (Einlagern):** Barcode → MHD-Kamera → Produktform → Speichern (mit Haptik), ohne Crash.
- [ ] **Scan-Flow (Auslagern):** Barcode → Produkt gefunden / nicht gefunden → MHD-Auswahl → Menge → Speichern.
- [ ] **MHD-ROI-Overlay:** Overlay sichtbar, nicht verzerrt, grüne Umrandung und Eck-Kreuze sichtbar (`_MhdOverlayPainter`).
- [ ] **Crop-Debug:** Thumbnail (`_CropDebugThumbnail`) zeigt zugeschnittenes Bild; `Copy-to-Clipboard` funktioniert.
- [ ] **Debug-Toggle:** Toggle in Einstellungen speichert Zustand; UI reagiert sofort (`_showOcrDebug` aktualisiert in `ScanPage`).
- [ ] **Fehler-UI:** Inline-Banner zeigt Fehlertext korrekt; Toast-Dauer stimmt (`Fehler: 4 s`, `Erfolg: 2 s`).
- [ ] **Fokus/Validierung:** Pflichtfelder (`_isSaveEnabled`) verhindern Speichern bei ungültigen Werten.
- [ ] **Moduswechsel:** `_toggleMode()` stoppt/scannt neu; `_resetForNewMode()` löscht alle Felder.
- [ ] **Haptik:** Jede kritische Aktion (Scan, Speichern, Löschen, Moduswechsel) erzeugt `HapticFeedback` ohne Fehler.
- [ ] **Lebenszyklus:** `didChangeAppLifecycleState` startet Scanner nur bei `barcode`-Phase und fehlendem Fehler.
- [ ] **Sicherheit:** Keine Token-/Passwort-Informationen in Fehlerbannern, Logs (`developer.log`) oder Toast-Texten.

---

## 12. Annahmen und Risiken

- **Annahme:** Keine neuen Packages; `flutter/services.dart` (für `HapticFeedback`) und `shared_preferences` sind bereits verfügbar.
- **Annahme:** Backend bleibt unter `192.168.66.10:8000` erreichbar; API-Antworten bleiben konsistent (`GET /scan/{barcode}` liefert `found`, `product`, `suggestion`).
- **Risiko:** `MobileScannerController` kann nach `dispose` nicht wiederverwendet werden; `_startScannerSafely()` muss sicherstellen, dass der Controller nicht doppelt gestartet wird.
- **Risiko:** `/tmp/`-Pfad unter Android führt zu `PathAccessException`; alle temporären Bilder müssen über `getTemporaryDirectory()` gespeichert werden (`path_provider`).
- **Risiko:** `IndexedStack` behält alle Seiten; bei vielen Tabs kann Speicherbedarf steigen; aktuell 7 Tabs unkritisch.
- **Offene Frage:** Soll `showDatePicker` als Kalender-Dialog (`showDatePicker`) implementiert werden (anstelle von Dropdowns)? Aktuell nur Dropdowns; Erweiterung als Dialog vorgesehen, wenn Benutzer das wünscht.

---

*Ende Lastenheft Teil 4 (UI-Abläufe & Interaktion) — nur Spezifikation, keine Implementierung enthalten.*