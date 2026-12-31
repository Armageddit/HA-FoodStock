# Spec v0.0.8: Scan-Flow Refinement, Auslagern-Modus (FIFO) & Eindeutige Datum-Auswahl

**Status:** Technische Spezifikation — nur Architektur & Planung; KEINE Code-Implementierung, KEINE neuen Packages.
**Ziel-Version:** `0.0.8` (Build `9`)
**Worktree:** `/home/arma/HA-FoodStock/worktrees/hep3/mobile`

---

## 1. Klassifikation: Fakten, Anforderungen, Annahmen, Risiken & Offene Fragen

### 1.1 Fakten
- **Flutter & Package-Stack:** Flutter 3.47.2, `mobile_scanner: ^5.2.3`, `image_picker: ^1.1.2`, keine weiteren Packages erlaubt (strikte Regel: *KEINE neuen Packages*).
- **Dateipfade:** Versionierung in `lib/core/app_version.dart` und `pubspec.yaml`; Scan-Logik in `lib/ui/scan_page.dart`.
- **Aktueller Stand:** App-Version ist in `pubspec.yaml` und `lib/core/app_version.dart` bereits auf `0.0.8+9` gesetzt.

### 1.2 Anforderungen
- **Kamera-Lifecycle & Flow:**
  - Nach EAN-Scan bleibt die Kamera aktiv, bis das MHD erfasst wurde (kein vorzeitiges Schließen/Einklappen nach EAN).
  - Das Komprimieren/Einklappen des Kamerafensters erfolgt erst nach erfolgreicher MHD-Erfassung (`ScanPhase.done`).
  - Behebung des Kamera-Controller Crashs bei "Erneut scannen" oder "Zurück" (Lifecycle/Re-Init Bug in `MobileScannerController`).
- **Formular-Layout:**
  - Entfernung der oberen 56px EAN-Zeile in `scan_page.dart` (ehemals Zeilen 494–531).
  - Hinzufügen eines Kamera-/Foto-Icon-Buttons direkt neben dem EAN-Eingabefeld zum Re-Triggering des EAN-Scans.
  - MHD-Foto-Vorschau am Ende des Formulars; Antippen löst ein erneutes Erfassen/Foto aus.
  - Produktbild-Vorschau mit Tap-to-Change Interaktion (Auswahl via Kamera oder Galerie).
- **AppBar & Betriebsmodus:**
  - Standard-Titel in AppBar: **"Einlagern"** (statt "Scannen").
  - Interaktive Umschaltung der Betriebsmodi zwischen **"Einlagern"** und **"Auslagern"** via AppBar-Toggle.
- **Workflow "Auslagern" (Outbound Stock):**
  - EAN scannen/eingeben → Bestandsabfrage an Backend (`/inventory/entry` / `/products/{id}/inventory`).
  - **Kein Bestand:** Deutliche UI-Meldung: *"Produkt ist aktuell nicht eingelagert"*.
  - **Bestand vorhanden:**
    - Anzeige von Produktbild und Lagerort.
    - Standardmäßige Vorauswahl des am schnellsten ablaufenden MHDs (FIFO-Prinzip).
    - Dropdown zur optionalen manuellen Auswahl eines abweichenden MHDs aus den aktiven Chargen.
    - Mengen-Auswahl (+/- Buttons oder Direkteingabe), strikt begrenzt auf die maximal eingelagerte Gesamtmenge (`+`-Button wird bei Erreichen des Maximums deaktiviert).
    - Bestätigungsbutton für den Auslagerungsvorgang.
- **FIFO-Kaskade bei Mehrfach-Auslagerung:**
  - **1:1 Zuordnung:** Bei Menge $N > 1$ erfordert jede auszulagernde Einheit ein eigenes MHD.
  - **Ausschluss-Prinzip:** Ein vergebenes Datum verschwindet aus den Dropdown-Optionen der übrigen Einheiten.
  - **Automatische Vorauswahl:** Einheit $k$ erhält automatisch das $k$-te älteste verfügbare MHD.
  - **Konfliktbehebung:** Manuelle Änderung aktualisiert alle Dropdown-Datenquellen im selben Frame; überschneidende Einheiten rücken auf das nächste freie Datum nach.

### 1.3 Annahmen
- Das Backend unterstützt das konsistente Auslesen von Inventory-Entries nach MHD sortiert sowie die schrittweise/mengenbasierte Reduktion (`/products/{id}/consume` oder `/inventory/entry/{id}/consume`).
- `MobileScannerController` lässt sich ohne Speicherlecks stoppen, dispose-en und re-initialisieren, wenn der Lifecycle-Status korrekt abgefangen wird.

### 1.4 Risiken
- **Kamera-Resource-Locks:** Auf manchen Android-Geräten (z.B. Samsung S25/Android 16) kann das schnelle Wechseln zwischen Kamera-Modi (Barcode vs. MHD) ohne vollständigen Controller-Release zu Freeze/NPE führen.
- **State-Synchronisation bei FIFO-Kaskade:** Bei großer Menge $N$ und vielen Chargen könnten kaskadierende Re-Renders Performance-Hürden bilden, wenn nicht effizient gefiltert wird.

### 1.5 Unresolved Questions
- Soll das Auslagern mehrerer Einheiten als ein einziger Batch-API-Call (`POST /inventory/consume-batch`) oder als iterative Einzel-Calls ausgeführt werden? *(Annahme für Spezifikation: Batch-Call bevorzugt für atomare Transaktion)*.

---

## 2. Kamera-Flow & Layout-Refinement Architecture

### 2.1 Sequentieller Phasen-Ablauf
1. **Phase 1: `ScanPhase.barcode`**
   - Kamera auf voller Viewport-Höhe/Breite aktiv.
   - Nach Erkennung der EAN geht der Zustand in `ScanPhase.mhd` über, **ohne** die Kamera zu stoppen oder einzuklappen.
2. **Phase 2: `ScanPhase.mhd`**
   - Kamera bleibt aktiv. OCR-Overlay analysiert das Bild auf MHD-Textmuster (`_datePattern`).
   - Sobald ein gültiges MHD erkannt oder manuell aufgenommen wird, wechselt der Zustand zu `ScanPhase.done`.
3. **Phase 3: `ScanPhase.done`**
   - Kamera-Controller schließt die Preview sauber (`_barcodeController.stop()`).
   - Formular klappt auf / wird sichtbar.

### 2.2 Controller Lifecycle & Stability Fix
- **Problem:** Re-Init Bug bei "Erneut scannen" / "Zurück" führt zu Unhandled Exception oder NPE im nativen CameraX-Binding.
- **Spezifizierter Fix:**
  ```dart
  Future<void> _safeResetCamera() async {
    await _barcodeController.stop();
    await _barcodeController.dispose();
    _barcodeController = MobileScannerController(
      detectionSpeed: DetectionSpeed.normal,
      detectionTimeoutMs: 250,
      autoStart: false,
      facing: CameraFacing.back,
      returnImage: false,
    );
    if (_cameraPermissionGranted) {
      await _barcodeController.start();
    }
  }
  ```

### 2.3 Formular-Layout Anpassungen
- **Entfernung der top 56px EAN-Bar:** Der Widget-Block in `scan_page.dart` (Zeilen 494–531) wird ersatzlos gestrichen.
- **EAN-Textfeld mit Kamera-Button:**
  ```dart
  Row(
    children: [
      Expanded(
        child: TextField(
          controller: _eanCodeController,
          decoration: const InputDecoration(labelText: 'EAN-13 / EAN-8'),
        ),
      ),
      IconButton(
        icon: const Icon(Icons.qr_code_scanner),
        tooltip: 'EAN erneut scannen',
        onPressed: () => _restartBarcodeScan(),
      ),
    ],
  )
  ```
- **MHD-Foto-Vorschau:**
  - Am Ende der Formular-Scrollview platziert.
  - Bei vorhandenem `_mhdImagePath` wird ein Thumbnail (Höhe 80px) angezeigt.
  - Antippen (`InkWell`) löst `_retakeMhdPhoto()` aus (Re-Init der Kamera im MHD-Modus oder Picker).
- **Produktbild-Auswahl:**
  - Interaktives `GestureDetector`/`InkWell` über dem Produktbild-Platzhalter.
  - Dialog-Auswahl: *"Kamera"* oder *"Galerie"* (via `image_picker`).

---

## 3. AppBar & Betriebsmodus State Machine

```
               ┌────────────────────────┐
               │    AppBar Title        │
               │  ["Einlagern" Toggle]  │
               └───────────┬────────────┘
                           │
             ┌─────────────┴─────────────┐
             ▼                           ▼
  ┌───────────────────────┐   ┌───────────────────────┐
  │  Mode: Inbound        │   │  Mode: Outbound       │
  │  (Einlagern)          │   │  (Auslagern)          │
  ├───────────────────────┤   ├───────────────────────┤
  │ - Flow: EAN -> MHD -> │   │ - Flow: EAN -> Query  │
  │   Lagerort -> Speichern│   │   Bestand -> FIFO     │
  │ - POST /inventory     │   │ - POST /consume       │
  └───────────────────────┘   └───────────────────────┘
```

- **State-Variable:** `ScanMode _scanMode = ScanMode.inbound;`
- **AppBar UI:**
  ```dart
  AppBar(
    title: TextButton.icon(
      onPressed: () {
        setState(() {
          _scanMode = _scanMode == ScanMode.inbound 
              ? ScanMode.outbound 
              : ScanMode.inbound;
          _resetForm();
        });
      },
      icon: Icon(_scanMode == ScanMode.inbound ? Icons.input : Icons.output),
      label: Text(
        _scanMode == ScanMode.inbound ? 'Einlagern' : 'Auslagern',
        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
      ),
    ),
  )
  ```

---

## 4. Auslagern-Workflow & FIFO-Kaskade

### 4.1 Ablauf im Auslagern-Modus
1. **Scannen / EAN-Eingabe:**
   - EAN wird erfasst → `_fetchProductInventory(ean)` wird aufgerufen.
2. **Bestandsprüfung:**
   - Abfrage liefert `List<InventoryEntry> entries`.
   - **Falls `entries.isEmpty`:**
     - UI zeigt Hinweis-Card (Farbe: Orange/Red-Tint): *"Produkt ist aktuell nicht eingelagert"*.
     - Bestätigungsbutton ist deaktiviert.
   - **Falls `entries.isNotEmpty`:**
     - `entries` werden nach `expirationDate` aufsteigend sortiert (ältestes MHD zuerst).
     - Gesamtlagerbestand `totalStock = entries.fold(0, (sum, e) => sum + e.quantity)`.
     - Standardmenge: `_quantity = 1`. Maximum: `totalStock`.

### 4.2 FIFO-Kaskaden-Algorithmus (Einheit-zu-Datum-Zuordnung)

```dart
/// Liefert die verfügbaren MHD-Optionen für eine bestimmte Einheit idx (0 <= idx < quantity)
List<InventoryEntry> _getAvailableEntriesForUnit(int unitIndex) {
  // Liste aller durch ANDERE Einheiten bereits belegten Datumswerte
  final usedDatesByOthers = <String>{};
  for (int j = 0; j < _selectedDatesPerUnit.length; j++) {
    if (j != unitIndex && _selectedDatesPerUnit[j] != null) {
      usedDatesByOthers.add(_selectedDatesPerUnit[j]!);
    }
  }

  // Filtere alle Chargen, deren Datum noch nicht anderweitig vergeben ist
  return _availableInventoryEntries
      .where((entry) => !usedDatesByOthers.contains(entry.expirationDate))
      .toList();
}

/// Initialisiert / aktualisiert die FIFO-Vorauswahl bei Mengenänderung N
void _updateFifoSelections(int newQuantity) {
  final List<String?> newSelections = List.filled(newQuantity, null);
  final usedDates = <String>{};

  for (int i = 0; i < newQuantity; i++) {
    // Wenn für Einheit i bereits eine gültige Auswahl existierte, prüfen
    if (i < _selectedDatesPerUnit.length && _selectedDatesPerUnit[i] != null) {
      final prevDate = _selectedDatesPerUnit[i]!;
      if (!usedDates.contains(prevDate)) {
        newSelections[i] = prevDate;
        usedDates.add(prevDate);
        continue;
      }
    }

    // Nächstes freies ältestes MHD aus der sortierten Inventarliste suchen
    for (final entry in _availableInventoryEntries) {
      if (!usedDates.contains(entry.expirationDate)) {
        newSelections[i] = entry.expirationDate;
        usedDates.add(entry.expirationDate);
        break;
      }
    }
  }
  _selectedDatesPerUnit = newSelections;
}
```

---

## 5. Versionierung & Dateistruktur

| Datei | Soll-Version | Soll-Build | Status |
| :--- | :--- | :--- | :--- |
| `lib/core/app_version.dart` | `0.0.8` | `9` | Verifiziert (`appVersion = '0.0.8'`, `appBuildNumber = 9`) |
| `pubspec.yaml` | `0.0.8+9` | `9` | Verifiziert (`version: 0.0.8+9`) |

---

## 6. Test- & Verifikationsmatrix (Nach Implementierung)

1. **Kamera-Lifecycle Test:**
   - EAN scannen → Prüfen, ob Kamera-Preview aktiv bleibt für MHD.
   - Auf "Erneut scannen" tippen → Prüfen, ob `MobileScannerController` ohne NPE neu startet.
2. **Layout Test:**
   - Prüfen, ob die obere 56px-EAN-Bar verschwunden ist.
   - EAN-Textfeld prüfen: Kamera-Icon-Button direkt rechts daneben funktionsfähig.
   - MHD-Foto-Vorschau am Ende des Formulars prüfen.
3. **Modus-Umschaltung Test:**
   - AppBar-Titel auf "Einlagern" tippen → Wechselt zu "Auslagern".
   - EAN scannen → Bestandsprüfung wird ausgelöst.
4. **FIFO-Auslagern Test:**
   - Produkt mit 3 Chargen (MHD A < MHD B < MHD C) scannen.
   - Menge auf 2 erhöhen → Einheit 1 wählt automatisch MHD A, Einheit 2 wählt automatisch MHD B.
   - Dropdown von Einheit 1 auf MHD B ändern → Einheit 2 rückt automatisch auf MHD C nach.
