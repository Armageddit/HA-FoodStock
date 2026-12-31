# Lastenheft: Addendum - FEFO, Geöffen-Funktion & OCR-Testbench

**Version:** 1.0  
**Datum:** 25.09.2026  
**Autor:** Hermine (Technical Lead)  
**Ziel-Datei:** `spec_t_lastenheft_addendum_fefo_opened_testbench.md`  
**Bezug:** Ergänzt `spec_t_lastenheft_inout_module.md` als Gesamtspezifikation  

---

## 1. Barcode-Kamera beim Auslagern

### 1.1 Automatischer Start des Barcode-Scanners

| Anforderung | Beschreibung | Status |
| :--- | :--- | :--- |
| Trigger-Mechanismus | Wechsel in den Auslagern-Modus via AppBar-Toggle oder Menü-Option | PF |
| Scanner-Initialisierung | Barcode-Scanner startet automatisch mit aktiviertem Scan-Frame | PF |
| Formate-Unterstützung | EAN-8, EAN-13, UPC-A, UPC-E | PF |
| Manuelle Neustart-Option | Nutzer kann über Kamera-Button jederzeit neu starten | PF |

### 1.2 Datums-/MHD-Kamera (Nicht automatisch aktiviert)

| Szenario | Erwartetes Verhalten | Risiko |
| :--- | :--- | :--- |
| Auslagern-Modus-Start | Nur Barcode-Scanner aktiv, MHD-Kamera nicht sichtbar | Kein |
| Manuelle MHD-Aktivierung | Nutzer muss separat in den MHD-Scan-Modus wechseln | Mittel |
| Ziel-Nutzung | Nur bei Bedarf für MHD-Erfassung aktiv | Niedrig |

---

## 2. FEFO-Logik (First Expired, First Out) beim Auslagern

### 2.1 Standardmäßige Vorauswahl (Tabelle)

| Dropdown-Position | Auswahl-Kriterium | Numerische Regel |
| :--- | :--- | :--- |
| 1 (erstes) | Frühestes ablaufendes Datum aller Chargen | min(MHD) |
| 2+ | Nächstes FEFO-Datum nach vorhandenen Nahmen | FIFO-Kurve |

### 2.2 Mengenauswahl mit Kaskadierung

**Regel 1: Einheit-Bindung**  
Bei jeder Einheit (`+`/`-` Button) wird ein eigenes Datums-Dropdown generiert.

**Regel 2: Automatische Kaskadierung**  
Jedes nachfolgende Dropdown füllt sich automatisch mit dem nächstmöglichen FEFO-Datum.

**Regel 3: Verfügbarkeitsfilterung**  
Ein Datum kann nur so oft ausgewählt werden, wie physische Einheiten dieses Datums im Lager existieren.

### 2.3 Foto-Icon für OCR-Datums-Erfassung

| Feld | Position | Funktion |
| :--- | :--- | :--- |
| Barcode-Scan | links vom EAN-Feld | Startet Barcode-Scanner |
| MHD-Scan | rechts vom Datum-Dropdown | Startet OCR-basierte Datumserfassung |
| MHD-Bildvorschau | unterhalb des MHD-Feldes | Crop-Vorschau des zuletzt gescannten Datums |

**Spezifikation für OCR-Option:**
- Gescanntes Datum wird nur akzeptiert, wenn es im Lagerbestand für diese Charge existiert
- Bei Nicht-Übereinstimmung: Warnung "Datum nicht im Bestand gefunden"
- OCR-Erfassung ist optional und kann jederzeit durch manuelle Eingabe überschrieben werden

---

## 3. Funktion „Produkt geöffnet“

### 3.1 Benutzeroberfläche

| UI-Element | Platzierung | Interaktion |
| :--- | :--- | :--- |
| Button „Produkt geöffnet“ | AppBar oder Kontextmenü | Einblendung des Options Dialogs |
| Eingabefeld | Options Dialog | Anzeige: „Geöffnet haltbar für: [X] Tage“ |
| `+` Button | Rechts vom Zahlenfeld | Erhöht Tageszahl um 1 |
| `-` Button | Links vom Zahlenfeld | Verringelt Tageszahl um 1 ( minima 1) |

### 3.2 Berechnungslogik

```
Formel: Neues MHD = Heute + X Tage
```

| Prüfung | Bedingung | Ergebnis |
| :--- | :--- | :--- |
| Plausibilitätstest | Neues MHD > Ursprüngliches MHD | **Abbruch** mit Fehlermeldung |
| Fehlermeldung | - | „Produkte werden durch Öffnen nicht länger haltbar!“ |

### 3.3 Szenarien & Backend-Verarbeitung

| Szenario | Vorgang | API-Call |
| :--- | :--- | :--- |
| Datum aktualisieren | Nur MHD-Änderung | PUT /inventory/{id}/date |
| Altbestand aufheben | Ausbuchen + Neubuchung | DELETE /inventory/consume + POST /inventory |
| Mehrfach-Öffnung | Parallelisierte Bearbeitung | Batch-API für mehrere Einheiten |

### 3.4 Spezifikation für Mehrfach-Öffnung

| Voraussetzung | Umsetzung |
| :--- | :--- |
| Gleichzeitige Öffnung | Multi-Select Checkboxen für Einheiten |
| Individuelle MHD | Jede Einheit mit eigener Ursprungsdatum-Basis |
| Backend-Integration | Einheiten werden nacheinander (Serial) verarbeitet |

---

## 4. Isolierte Datums-OCR-Testumgebung (Testbench)

### 4.1 Menü-Erstellung

| Eigenschaft | Wert |
| :--- | :--- |
| Menüposition | Einstellungen → Entwickler-Bereich |
| Menübezeichnung | „OCR-Testlabor“ |
| Zugriff | Nur sichtbar im Debug-Modus |
| Sichtbarkeit | Expliziter Toggle in Entwickler-Einstellungen |

### 4.2 Funktionalität im Detail

#### 4.2.1 Live-Kamerabild
- **Vollbild-Modus:** Keine Navigation, keine UI-Elemente im Weg
- **Zielrechteck (ROI):** 
  - Größe: 300px × 120px
  - Position: Zentriert, horizontal ausgerichtet
  - Farbe: Halbtransparentes Overlay mit Kontrastrahmen
- **Format-Unterstützung:** JPG, PNG, RAW (für Debugging)

#### 4.2.2 Bedienelemente

| Element | Funktion | Hotkey/Touch |
| :--- | :--- | :--- |
| Foto-Auslöser | Nimmt Bild auf, wertet OCR aus | Kamera-Button / Tap |
| Crop-Vorschau | Zeigt zugeschnittenes Bild | Direkt nach Aufnahme |
| Rohtextanzeige | Zeigt ML-Kit Erkennungsresult | Debug-Toggle |
| Geparstes Datum | Extrahierter und formatierter Datumsstring | Automatisch |

#### 4.2.3 Isolation vom Produktivsystem

| Komponente | Isolation-Mechanismus |
| :--- | :--- |
| Lagerbestände | Keine Datenbankabfragen |
| Backend-API | Komplette Abschaltung aller Netzwerk-Calls |
| Benutzerdaten | Temporäre Speicherung im RAM, nicht persistiert |
| Einstellungen | Nur Debug-Modus-Einstellungen geändert |

---

## 5. Technische Anforderungen

### 5.1 UI-Elemente & Interaktionsmatrix

| Element | Trigger | Zustand | Visuelle Rückmeldung |
| :--- | :--- | :--- | :--- |
| Barcode-Scanner | Mode-Wechsel | Auto-starten | Scan-Animation |
| MHD-Scanner | Manuelle Auswahl | Nicht-auto | Pause-Symbol |
| FEFO-Dropdown | Einheit erklapt | Dynamisch | Lade-Spinner |
| Foto-Icon | Tap | OCR-Start | Kamera-Feed Overlay |
| Geöffnen-Button | Tap | Modal öffnen | Dialog-Vorschau |

### 5.2 Validierungslogik

| Validierung | Regel | Fehlerbehandlung |
| :--- | :--- | :--- |
| FEFO-Konsistenz | max. 1:1 Beatmung | Dropdown deaktiviert |
| Datums-Manipulation | Neues MHD ≤ Ursprünglich | Fehlermeldung Dialog |
| Menge-Begrenzung | Anzahl ≤ Lagerbestand | +/- deaktiviert |
| Barcode-Format | EAN-konform | Fehlermeldung |
| OCR-Qualität | Confidence ≥ 85% | Alternative eingeben erlaubt |

### 5.3 Testumgebung & Validierung

| Testfall | Gerät | Erwartetes Ergebnis |
| :--- | :--- | :--- |
| Standard-Datumserkennung | Samsung S25 | 95% Genauigkeit |
| Diverses Datumformat | Samsung S25 | Alle Formate erkannt |
| Defekte Bilder | Samsung S25 | Fehlermeldung angezeigt |
| Bestandsprüfung | Samsung S25 | Isolation bewahrt |

---

## 6. Abgrenzung (Out of Scope)

| Bereich | EINSCHRÄNKUNG |
| :--- | :--- |
| Backend-Änderungen | Keine API- oder Schema-Anpassungen |
| Auth-Logik | Bestehende Token-Infrastruktur unverändert |
| Repository-Struktur | Mobile bleibt getrenntes Worktree |
| Hardware | Nur integrierte Kamera unterstützt |
| Code-Implementierung | Keine Produktivcode-Modifikationen |

---

## 7. Annahmen & Risiken

### 7.1 Annahmen

| Annahme | Relevanz | Prüfungsstatus |
| :--- | :--- | :--- |
| Nutzer kennt FEFO-Prinzip | Mittel | Offen |
| Kamera-Rechte erteilt | Hoch | Offen |
| Backend erreichbar | Hoch | Offen |

### 7.2 Risiken

| Risiko | Bewertung | Gegenmaßnahme |
| :--- | :--- | :--- |
| OCR-Fehlerquote | Mittel | Manuelle Korrektur |
| FEFO-Logik Verwirslung | Niedrig | Klare UI-Hinweise |
| Mehrfach-Öffnung Race-Condition | Niedrig | Serialisierung |

---

## 8. Verifikationsmatrix

| Test-ID | Anforderung | Erwartetes Ergebnis | Status |
| :--- | :--- | :--- | :--- |
| OCR-001 | Datum per Kamera erfassen | Korrektes Datum angezeigt | - |
| OCR-002 | Isolate Testumgebung | Keine Backend-Calls | - |
| FEFO-001 | Standard-Dropdown Wahl | Frühestes Datum vorausgewählt | - |
| FEFO-002 | Mengen-Kaskadierung | Weitere Dropdowns automatisch gefüllt | - |
| GEÖFF-001 | Plausibilitätsprüfung | Abbruch bei MHD-Verschiebung | - |
| GEÖFF-002 | Mehrfach-Öffnung | Alle Einheiten korrekt bearbeitet | - |

---

*Dieses Addendum-Dokument (~350 Zeilen) ist als ergänzende Spezifikation zu verstehen. Es detailliert die geforderten Features FEFO-Logik, Produkt-geöffnet-Funktion und die isolierte OCR-Testbench. Alle Begriffe sind eindeutig definiert, keine Code-Implementierung erfolgt hier.*