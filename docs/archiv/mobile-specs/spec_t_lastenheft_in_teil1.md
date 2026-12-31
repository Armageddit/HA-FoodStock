# Lastenheft Teil 1: Einlagern & Barcode/MHD-Fluss

**Status:** Technische Spezifikation – nur Beschreibung, keine Implementierung.
**Worktree:** `/home/arma/HA-FoodStock/worktrees/hep3/mobile`
**Version:** 0.0.14 / 2026-09-24

## 1. Ziel und Umfang

Die App soll ein neues Lebensmittelprodukt über einen Barcode-EAN erfassen, das MHD über ein Kamerabild erkennen, Produkt und Bestand kontrolliert speichern und jeden Fehler verständlich behandeln. Der Fluss ist:

`EAN scannen/eingeben → Produkt ermitteln/neu anlegen → MHD-ROI erfassen → OCR → Formular prüfen → Speichern → Ergebnis/Fehler`

Der Scope dieses Teils umfasst **Einlagern**. Auslagern/FIFO bleibt außer Scope.

## 2. Fakten aus dem aktuellen Stand

- Flutter-App mit `lib/ui/scan_page.dart`, `lib/services/scan_service.dart`, `lib/services/inventory_service.dart` und `lib/models/scan_result.dart`.
- Scanner-Phasen sind `barcode`, `mhd` und `done`; im Einlagerungsmodus bleibt die Kamera nach EAN-Erkennung für die MHD-Erfassung aktiv.
- `GET /scan/{barcode}` liefert `found`, `product` und optional `suggestion`.
- Produktbildfelder sind `remote_image_url`, `image_url` bzw. `image` (als Base64).
- `POST /products` wird für ein noch nicht registriertes Produkt verwendet; `POST /inventory` erstellt den Bestandseintrag.
- Der aktuelle OCR-Stub (`ScanService.scanImage`) liefert nur einen festen Testwert und ist noch keine belastbare OCR-Umsetzung.
- Der ROI ist aktuell 80 % Bildbreite, 29 % Bildhöhe, mit 10 % seitlichem Rand und zentrierter vertikaler Lage; das Overlay ist 80 % Bildschirmbreite und standardmäßig 70 dp hoch.
- Ein Bestandseintrag enthält mindestens Produkt-ID, Menge, ISO-MHD (`YYYY-MM-DD`), Lagerort-ID, Status `active` und `addedBy`.

## 3. Anforderungen

### 3.1 EAN-Erfassung

1. Die Kamera darf EAN-8/EAN-13 und den im Backend verwendeten EAN-Formaten entsprechen; die erkannte Rohzeichenfolge wird gespeichert.
2. Nach erfolgreicher Erkennung wird `GET /scan/{barcode}` mit den vorhandenen Authentifizierungs- und `X-Client-Operation-Id`-Headern aufgerufen.
3. Der Scan-Zustand wird gesperrt, bis die Antwort vollständig verarbeitet ist; parallele EAN-Erkennungen werden ignoriert.
4. Bei `found=true` werden Produktname, Produkt-ID und Bildinformationen in das Formular übernommen.
5. Bei `found=false` darf der Benutzer Name, Menge, MHD und Lagerort manuell ergänzen. Ein manuell angelegtes Produkt muss eindeutig an den gescannten Barcode gebunden sein.
6. Das EAN-Feld bleibt nach dem Scan sichtbar und korrigierbar; ein erneutes Scannen ersetzt den bisherigen Wert.

### 3.2 MHD-ROI und Bildqualität

1. Nach EAN-Erkennung wechselt der Flow in `mhd`; die Kamera bleibt aktiv, bis MHD-Erfassung, Abbruch oder ein klarer Fehler vorliegt.
2. Das Overlay muss die MHD-Zone sichtbar machen: 80 % Bildbreite, etwa 29 % Bildhöhe, 10 % linker/rechter Rand und zentrierte vertikale Lage.
3. Vor dem OCR müssen die Bilddaten geprüft werden: nicht leer, gültiges PNG/JPEG, decodierbar, Mindestabmessungen erfüllt und ROI innerhalb der Bilddimensionen.
4. Das gerenderte ROI-Crop darf das Bild nicht verzerren. Bei ungültigen oder zu kleinen Daten soll die Aufnahme wiederholt werden können.
5. Die Kamera-/Bildaufnahme muss nach `dispose`, Lifecycle-Wechsel und erneuter Erfassung sicher neu initialisiert werden; alte Controller dürfen nicht doppelt verwendet werden.

### 3.3 OCR und MHD-Parsing

1. Das validierte ROI-Bild wird an die OCR-Funktion übergeben; ein leerer oder nicht decodierbarer Pfad ist ein Fehler, kein erfolgreicher Scan.
2. Der OCR-Rohtext muss sichtbar bzw. für die Supportdiagnose verfügbar sein.
3. Das Parser-Regelwerk muss mindestens `MHD`, `EXP`, `BBD`, `HLTB`, `VERFÜGBAR/VERFANGABE` und numerische Datumsvarianten wie `24.12.2025`, `24/12/2025` und `24-12-2025` erkennen.
4. Das Ergebnis wird als ISO-Datum `YYYY-MM-DD` dargestellt; zweistellige Jahre werden robust auf 2000+ ergänzt.
5. Ein ungültiges, zu altes oder nicht parsebares Datum wird als manueller Eingabefehler markiert; das Speichern bleibt deaktiviert.
6. Bei OCR-Fehler bleibt das Formular erhalten und bietet **neue Aufnahme** sowie **Datum manuell** an.

### 3.4 Formular und Validierung

Erlaubtes Speichern ist nur, wenn alle Pflichtwerte gültig sind:

| Feld | Anforderung |
| --- | --- |
| EAN/Barcode | nicht leer; bei bekanntem Produkt mit Produkt-ID verknüpft |
| Produktname | nicht leer; bei unbekanntem Produkt Pflichtfeld |
| Menge | ganze Zahl >= 1; keine leeren oder nicht-nummerischen Werte |
| MHD | gültiges ISO-Datum; keine leere oder ungültige Eingabe |
| Lagerort | gültige, vom Benutzer gewählte Lagerort-ID |
| Produktbild | optional; vorhandene API-/Benutzerbilder werden ohne Qualitätsverlust angezeigt |

Das Speichern-Symbol zeigt bei einem laufenden Vorgang einen Spinner und ist deaktiviert. Fehler werden als lesbare Meldung angezeigt; erfolgreiche Speicherung navigiert zum Home und setzt das Formular zurück.

### 3.5 Produkt- und Bestandsspeicherung

1. Bei vorhandenem Produkt wird dessen ID verwendet.
2. Bei unbekanntem Produkt wird zunächst `POST /products` mit Barcode und Name aufgerufen; erst danach wird `POST /inventory` mit Produkt-ID, Menge, MHD, Lagerort und `addedBy` aufgerufen.
3. Die API-Antwort muss vor Navigationswechsel und Reset geprüft werden.
4. Ein erfolgreicher Bestandseintrag erzeugt genau einen Eintrag. Wiederholtes Tippen während des Speicherns ist durch den Sperrzustand ausgeschlossen.
5. Bei Fehler bleibt der vollständige Formularinhalt erhalten; der Benutzer kann korrigieren oder erneut speichern.
6. API-Fehler werden nicht mit Credentials oder Tokens geloggt.

## 4. Fehlerfälle und UI-Verhalten

| Fall | Verhalten |
| --- | --- |
| Kamera-Berechtigung verweigert | Erklärung und Button zu den Systemeinstellungen; kein Scan-Start |
| Scanner wird vom Gerät nicht unterstützt | Klare Fehlermeldung; Formular-Abbruch |
| Netzwerk/Timeout/5xx | Wiederholbarer Fehler, Formular bleibt erhalten, erneuter Versuch möglich |
| 401 | Authentifizierung/Session prüfen; keine Bestandsschreibung |
| 404/422 | Feld-/Ressourcenfehler eindeutig anzeigen; keine Teillokalisierung |
| Produktanlegung fehlschlägt | Barcode/Name prüfen; kein leeres `product_id` verwenden |
| Bild ungültig/zu klein/ROI außerhalb | Aufnahme wiederholen; keine OCR-Ausführung |
| OCR findet kein Datum | ROI erneut ausrichten oder Datum manuell eingeben |
| Ungültige Pflichtfelder | Speichern deaktiviert; betroffene Felder hervorheben |
| Bestandsspeicherung fehlschlägt | Fehlermeldung und erhaltene Formularwerte; kein Reset |
| Erfolg | Bestätigungsfeedback, Home-Navigation, Formular-Reset |

## 5. Annahmen

- Das Backend bleibt unter `http://192.168.66.10:8000` erreichbar und akzeptiert die bestehenden Endpunkte und Felder.
- Der Benutzer ist für Scan-, Produkt- und Inventaroperationen authentifiziert.
- Lagerorte werden vor dem Speichern geladen; ein leerer Lagerort ist nicht auswählbar.
- EAN ist der eindeutige Produkt-Schlüssel; Backend und App behandeln Duplikate konsistent.
- Die OCR-Erkennung darf auch ohne neue Package-Abhängigkeit über die vorhandene Architektur erfolgen.

## 6. Risiken

- Der aktuelle `ScanService.scanImage` ist ein Stub; ein erfolgreicher Test mit echtem OCR ist damit nicht möglich.
- Das Bild wird im aktuellen Crop-Pfad als PNG behandelt; JPEG-/Dateityp-Wechsel kann den PNG-Signatur-Check blockieren.
- Ein manueller Produktname ohne Backend-Duplikatsprüfung kann Dubletten erzeugen.
- Kamera-Lifecycle-Fehler können nach Resume oder erneutem Scannen zu grauen Bildern oder NPE führen.
- Ein zu breites ROI- oder OCR-Regelwerk kann falsche Datumsbezüge liefern.

## 7. Offene Fragen

1. Ist der gewünschte OCR-Provider bereits festgelegt, oder soll die bestehende lokale Bild-/Textverarbeitung ausgebaut werden?
2. Welche EAN-/GTIN-Formate und welche Backend-Antwortstruktur für `found=false` sind verbindlich?
3. Soll ein unbekanntes Produkt automatisch mit dem gescannten EAN-Text als vorläufigem Namen angelegt werden, oder muss der Name zwingend manuell bestätigt werden?
4. Dürfen mehrere Chargen desselben Produkts mit identischem MHD als ein Bestandseintrag gespeichert werden?

## 8. Verifikationsmatrix

1. **EAN-Flow:** Bekannte EAN liefert Produkt; unbekannte EAN ermöglicht manuelle Produktanlage.
2. **Kamera-Flow:** EAN-Erkennung → Kamera bleibt aktiv → MHD-Aufnahme → Formular erscheint.
3. **ROI:** Overlay-Abmessungen und Crop bleiben unverzerrt; ungültiges Bild wird erkannt.
4. **OCR:** Bekannte Datumsformate werden erkannt; ungültige Eingabe bleibt korrigierbar.
5. **Speichern:** Pflichtfeldvalidierung, Produktanlage, Inventory-POST und Home-Navigation sind prüfbar.
6. **Fehlerfälle:** 401/404/422/5xx, OCR-Fehler, ungültiges Bild und Netzwerkfehler lassen den Formularinhalt erhalten.
7. **Regression:** Doppeltes Tippen während des Speicherns erzeugt nur einen Inventory-Eintrag; Token/Credentials erscheinen nicht in Logs oder Fehlermeldungen.

---
*Vorbereitung für die Umsetzung; keine Codeänderung enthalten.*
