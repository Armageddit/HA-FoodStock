# Lastenheft Teil 2 — Auslagern & FIFO-Datum-Auswahl
Version: Teil 2 / Stand: 2026-09-24 / Status: Lastenheft (kein Code)

---

## 1. Fakten
- Stack: Flutter 3.47.2, `mobile_scanner ^5.2.3`, `image_picker ^1.1.2`; KEINE neuen Packages, KEINE Implementierung.
- Basis: v0.0.8 (In/Out-Stock + FIFO-Kaskade-Algo §4.2), v0.0.13 (UX-Fixes incl. Auslagerungs-Dropdown, Produktbild).
- Endpunkte laut Bestandsdoku: `GET /scan/{barcode}` (Produkt + Bestände), `POST /consume`-Variante TBD — Vertrag noch offen.

## 2. Anforderungen

### 2.1 Auslagern-Fluss
1. EAN scannen ODER manuell/editierbar (siehe 2.2).
2. Bestandsabfrage → kein Bestand: Banner *"Produkt ist aktuell nicht eingelagert"*, Button disabled.
3. Bestand vorhanden: Produktbild + Lagerort; FIFO-Dropdown je Einheit (2.3); Mengen-Stepper ≤ Gesamtbestand; Bestätigung → consume.
4. Abschluss: Erfolgsfeedback + Formular-Reset.

### 2.2 EAN manuell/editierbar
- Editierbar nach Scan; Checkdigit-Validierung bei Blur/Submit; ungültig → rotes Feld + *"Ungültige EAN"*, Button disabled.

### 2.3 Datum-Dropdown FIFO-Kaskade
- N Einheiten = N Dropdowns; Auto: Einheit k → k-ältestes MHD; manuelle Änderung i → Dropdowns i..N neu berechnet; abgelaufene Charge nicht Default; MHD < heute warnen.

### 2.4 Produktbild-Anzeige
- Thumbnail + Tap → Bottom-Sheet Kamera/Galerie; Platzhalter ohne Bild; Download-Fehler → *"Bild nicht verfügbar"*, kein Abbruch.

## 3. Fehlerfälle
| # | Fall | Reaktion |
|---|------|----------|
| F1 | EAN nicht gefunden | Banner *"Produkt nicht im Bestand"*, Button disabled |
| F2 | Bestand = 0 | *"Produkt ist aktuell nicht eingelagert"* |
| F3 | MHD abgelaufen | Warnung, rotes Label |
| F4 | HTTP 404 POST | Retry + Serverfehler-Meldung |
| F5 | Kamera-Permission denied | System-Dialog → Fallback EAN manuell |
| F6 | Offline | Queue + lokale Vorschau [Annahme] |
| F7 | FIFO-Konflikt | Auto-Korrektur i+1..N, Toast *"Angepasst"* |

## 4. Akzeptanzkriterien (prüfbar)
- [ ] Flow EAN→FIFO→Bestätigung, 3 Einheiten/5 Chargen, kein Crash.
- [ ] Manuelle EAN mit Checkdigit (gültig/ungültig).
- [ ] FIFO-Kaskade: Änderung Einheit 2 → 3+4 sofort aktualisiert.
- [ ] Bild: Tap → Bottom-Sheet, kein Crash.
- [ ] F1–F7 triggerbar, je 1 UI-Reaktion + Log.

## 5. Annahmen / Risiken / Offene Fragen
- A1: Backend liefert Chargen sortiert nach MHD (v0.0.8 §1.1).
- A2: Offline-Queue aktiv (v0.0.13 §F6).
- R1: Kamera-Resource-Lock bei schnellem Moduswechsel (v0.0.8 §1.4).
- Q1: Batch- vs. iterative consume-Calls (v0.0.8 §1.5).
- Q2: Auslagerungs-Grund erfasst? (v0.0.13 §11).