# Lastenheft Teil 3 — Datenmodell & Validierung
Version 0.0.1 / Status: Lastenheft (kein Code)

---

## 1. Fakten
- Scope: Datenmodell + Validierungsregeln. KEINE Implementierung, KEIN Backend-Änderung, KEIN neues Package.
- Arbeitsverzeichnis: `/home/arma/HA-FoodStock/worktrees/hep3/mobile`.
- Referenzmodelle: `lib/models/product.dart`, `lib/models/storage_location.dart`, `lib/services/inventory_service.dart`.

---

## 2. Datenmodell (Client-Objekte)

| Entität | Felder (Typ) | Pflicht | Beschreibung |
|---|---|---|---|
| **Produkt** | `id` (int), `barcode` (String?, EAN-8/13), `name` (String), `manufacturer` (String?), `category` (String?), `unit` (String), `imagePath` (String?), `defaultStorageLocationId` (int?), `stock` (int) | Ja (für Buchung) | Stammprodukt; Barcode als EAN-Schlüssel |
| **Lagerort** | `id` (int), `name` (String), `parentId` (int?), `description` (String?), `active` (bool) | Ja | Ziel- / Quellort für Ein- und Auslagerung |
| **Inventar-Eintrag** | `product_id` (int), `quantity` (int > 0), `expiration_date` (String, YYYY-MM-DD), `storage_location_id` (int), `status` (String, z.B. active), `added_by` (int) | Ja | Bestandscharge; MHD als expiration_date |
| **Scan-Ergebnis** | `found` (bool), `source` (String?, local/openfoodfacts), `product` (ProductSuggestion), `suggestion` (ProductSuggestion) | — | Abfrage-Antwort von GET /scan/{barcode} |

---

## 3. Validierungsregeln (prüfbar)

### 3.1 EAN-Format
- Länge: 8 (EAN-8), 13 (EAN-13) oder 12 (UPC-A) Zeichen; leer unzulässig bei Buchung.
- Checkdigit-Prüfung: bei manueller Eingabe / Blur prüfen (EAN-8/13-Algorithmus).
- Fehlerreaktion: roter Rahmen + Hinweis "Ungültige EAN"; Bestätigungs-Button disabled.

### 3.2 Datum-Format (MHD / expiration_date)
- Format: YYYY-MM-DD (ISO-String), kein anderer Separator.
- Kalender-Validierung: kein 31.04, kein 30.02; kein ungültiges Jahr.
- Warnung (kein Block): MHD < heute oder MHD = heute -> Hinweis "MHD abgelaufen / läuft heute ab".
- Pflichtfeld für Einlagerung (POST /inventory); Auslagerung nutzt vorhandene Charge-MHDs (FIFO).

### 3.3 Bild-Validierung (MHD-Crop / Produktbild)
- Datei-Integrität: nicht leer, PNG-Signatur (PNG-Header) oder gültiges JPEG.
- Inhalt: nach Decode mindestens ein nicht-schwarzer Pixel (Summe > 0); grau/degenerate Bilder ablehnen.
- ROI-Sicherheit: roiHeight > 0, roiTop >= 0; bei zu kleinem Bild Fallback auf Vollbild oder Fehler.
- Fehlerreaktion: Toast/Log + Aufforderung zur Neuaufnahme / manuellen Korrektur.

---

## 4. Fehlerfälle

| Fall | Ursache | Erwartetes Verhalten |
|---|---|---|
| **F1: Produkt nicht gefunden** | EAN unbekannt (GET /scan/{ean} -> 404 / found: false) | UI zeigt "Produkt nicht gefunden"; bei Einlagerung Umschalt auf Ersterfassung (Name, Kategorie); kein Crash |
| **F2: Bild ungültig / grau** | Korruptes PNG, leerer Frame, ROI = 0, völlig grau | Log-Warnung; UI zeigt "Bild nicht verfügbar / ungültig"; Retry-Button oder Fallback auf manuelle Eingabe |
| **F3: FIFO-Konflikt** | Manuelle Auswahl kollidiert mit FIFO-Reihenfolge (z.B. Charge B vor A gewählt, während A noch Bestand hat) | Auto-Korrektur der nachfolgenden Einheiten (i+1..N neu berechnen); Toast "Angepasst"; kein Fehler-Block |

---

## 5. Akzeptanzkriterien (prüfbar, je Funktion)

- **AC-1 EAN-Format**: Gültige EAN-8 (8 Ziffern) und EAN-13 (13 Ziffern) mit Checkdigit akzeptiert; ungültige/zu kurze abgelehnt (roter Rahmen, Button disabled).
- **AC-2 Datum**: 2026-12-31 akzeptiert; 2026-02-30 abgelehnt; MHD < heute zeigt Warnung (kein Block); YYYY-MM-DD Pflichtformat.
- **AC-3 Bild**: Gültiges PNG wird akzeptiert und zeigt nicht-graues Crop; leeres/korruptes PNG wird abgelehnt mit Fehlerhinweis; ROI > 0 geprüft.
- **AC-4 Produkt nicht gefunden**: Unbekannte EAN führt zu 404-Handling ohne Crash; Ersterfassungsformular aktivierbar; Button nur bei vollständigen Pflichtfeldern aktiv.
- **AC-5 FIFO-Konflikt**: Manuelle Änderung an Einheit i führt zu automatischer Anpassung von i+1..N (nächste freie MHDs rücken auf); Konflikt nicht blockierend.

---

## 6. Abgrenzung & Annahmen
- Keine Änderung am Backend-Schema; Mobile-Client nutzt dokumentierte REST-Verträge (GET /scan/{ean}, POST /inventory, POST /inventory/consume).
- InventoryEntry und Product bleiben separate Modelle; Verknüpfung über product_id.
- Bild-Validierung erfolgt clientseitig vor Upload / Anzeige; kein neuer Package erforderlich.

---

*Ende Teil 3 — Datenmodell & Validierung / Hermine*