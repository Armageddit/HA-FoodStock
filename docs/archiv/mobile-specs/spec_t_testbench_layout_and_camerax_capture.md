# Spezifikation: Testbench-Layout & CameraX-Capture-Fehler

## 1. CameraX-Capture-Fehler

### Problemstellung
Bei aktiviertem `_useCameraX` (MobileScanner/CameraX) stürzt die App beim Klick auf "Foto aufnehmen" mit `CameraException(channel-error)` ab.
Der Fehler tritt in `_takePhoto()` auf, das immer noch `_controller.takePicture()` aufruft, obwohl bei aktivem CameraX der `_controller` (CameraController) nicht initialisiert oder disposed ist.

### Ursache
- Der `_takePhoto()`-Methodenpfad ist unabhängig vom Schalter `_useCameraX` und verwendet stets den `CameraController`.
- Beim Wechsel zu CameraX wird der `CameraController` nicht verwendet, stattdessen erfolgt die Live-Vorschau über `MobileScannerController`.
- Bei aktivem CameraX ist der `_controller` entweder `null` oder nicht initialisiert, sodass `_controller.takePicture()` eine `channel-error` Exception wirft.

### Analyse des MobileScanner-Pakets
Das `mobile_scanner` Paket (Version 5.2.3) bietet:
- Ein `MobileScannerController` mit Methoden wie `analyzeImage(String path)`, das ein Bild von einem Pfad analysiert und ein `BarcodeCapture` zurückgibt.
- Die Möglichkeit, Bilder zurückzugeben, indem der Controller mit `returnImage: true` initialisiert wird. Dann enthält jedes erkannte Barcode-Objekt ein `BarcodeCapture.image` (Uint8List).
- Es gibt **keine direkte Methode**, um ein Standbild ohne Barcode-Erkennung zu capture (wie `takePicture` beim `CameraController`).

### Lösungsansätze
1. **Deaktivierung des CameraX-Modus für OCR-Testbench**: Da der Standard-Camera-Pfad nun funktioniert und der CameraX-Modus keine direkte Standbildaufnahme ohne Barcode unterstützt, könnte der Schalter `_useCameraX` für diesen Testbench deaktiviert oder ausgeblendet werden.
2. **Erweiterung um Barcode-Abhängigkeit**: Wenn ein Bild nur nach Barcode-Erkennung benötigt werden könnte, würde man den `barcodes` Stream des `MobileScannerController` nutzen und bei Erkennung eines Barcodes das zugehörige Bild für die OCR verwenden. Dies ändert jedoch die Nutzungsweise (Erfordert Barcode im Bild).
3. **Zukünftige Anfrage an Paketmaintainer**: Ein Feature-Request für eine `takePicture`-ähnliche Methode beim `MobileScannerController` stellen.

### Empfehlung für den Testbench
Da der OCR-Testbench primär für die OCR von MHD-Datumsangaben entwickelt wurde und nicht auf Barcode-Erkennung angewiesen ist, sowie der Standard-Camera-Pfad nun funktioniert, wird empfohlen:
- Den Schalter `_useCameraX` im OCR-Testbench auszublenden oder zu deaktivieren.
- Den Hinweis im UI hinzufügen, dass der CameraX-Modus im Testbench derzeit nicht unterstützt wird und der Standard-Modus verwendet werden soll.

## 2. Ergonomisches UI-Layout

### Aktuelle Reihenfolge (ausgehend vom `ListView` in `build`)
1. Info-Karte: "Isolierte OCR-Testumgebung..."
2. Spacer (SizedBox height: 16)
3. Live-Kameravorschau (Card mit Stack)
4. Spacer (SizedBox height: 12)
5. SwitchListTile: "Gesamtes Bild auswerten"
6. SwitchListTile: "MobileScanner (CameraX) verwenden"
7. Spacer (SizedBox height: 16)
8. Button-Kolonne: System-Kamera (1080p) und MHD fotografieren
9. Spacer (SizedBox height: 16)
10. Bildvorschau (via `_buildImagePreview()`)
11. Spacer (SizedBox height: 12) [bedingt]
12. Debug-Info-Karte: Bildabmessungen und Erkennungszeit
13. Karte: OCR-Rohtext, geparstes Datum, Fehlerdetails

### Gewünschte Reihenfolge vom Benutzer
1. **Live-Vorschau** (Kamera)
2. **Auslöseknöpfe** (direkt unter die Vorschau – für Daumen-Bedienung!)
3. **Aufgenommenes Bild & OCR-Ergebnis** (direkt unter die Auslöseknöpfe)
4. **Einstellungen & Schalter** (ganz unten auf der Seite!)

### Analyse der aktuellen Anordnung
- Die Live-Vorschau ist derzeit Position 3, aber durch die Info-Karte und Spacer oben verzögert.
- Die Auslöseknöpfe (Buttons) sind Position 8, jedoch getrennt durch die Schalter (Position 5-6) und einen Spacer.
- Das aufgenommene Bild & OCR-Ergebnis sind verteilt: Bildvorschau (Position 10) und OCR-Text/Datum (Position 13), getrennt durch Debug-Info und Spacer.
- Einstellungen & Schalter sind derzeit Position 5-6 (oben) und sollten nach Benutzerwunsch ganz unten sein.

### Vorgeschlagene neue Struktur
Um die Benutzeranforderung zu erfüllen, sollte die `ListView` wie folgt strukturiert werden:

1. **Live-Kameravorschau** (unverändert, aber ohne darüberliegende Info-Karte und Spacer)
   - Optional: Info-Karte könnte unterhalb der Einstellungen platziert werden oder entfernt werden, da sie nicht kritisch für die Testbench-Nutzung ist.
2. **Auslöseknöpfe** (System-Kamera und MHD fotografieren) direkt unter der Vorschau
   - Diese sollten ohne intervening Spacer oder Schalter platziert werden.
3. **Aufgenommenes Bild & OCR-Ergebnis**
   - Bildvorschau (falls vorhanden)
   - OCR-Rohtext und geparstes Datum (combined in one card or adjacent)
   - Fehlerdetails (falls vorhanden) könnten unter dem OCR-Text bleiben oder in einem separaten Bereich.
4. **Einstellungen & Schalter** (ganz unten)
   - Der Schalter "Gesamtes Bild auswerten"
   - Der Schalter "MobileScanner (CameraX) verwenden" (falls nicht deaktiviert, siehe oben)
   - Optional: Info-Karte könnte hier platziert werden.
   - Debug-Info-Karte könnte ebenfalls hier platziert werden oder entfernt werden, um den Fokus auf das OCR-Ergebnis zu legen.

### Implementierungshinweise
- Die `ListView` Kinder müssen neu geordnet werden.
- Die Info-Karte könnte am Ende der Liste platziert werden, um sie verfügbar zu halten, ohne den Hauptfluss zu stören.
- Der Spacer zwischen den Komponenten sollte überprüft und möglicherweise reduziert werden, um ein kompakteres Layout zu erreichen.
- Bei deaktiviertem CameraX-Schalter sollte dieser ausgeblendet werden, um Verwirrung zu vermeiden.

## 3. Offene Fragen und Entscheidungsbedarf
1. Soll der CameraX-Schalter komplett entfernt oder nur deaktiviert ausgeblendet werden?
2. Soll die Info-Karte behalten werden und falls ja, wo platziert?
3. Soll die Debug-Info-Karte im Hauptbereich bleiben oder zu den Einstellungen wandern?
4. Wie soll mit dem OCR-Ergebnis umgegangen werden, wenn kein Bild aufgenommen wurde? Aktuell wird nichts angezeigt.

## 4. Zu ändernde Dateien (nur zur Information, nicht für diese Aufgabe)
- `lib/ui/ocr_testbench_page.dart`: Insbesondere die `build` Methode und die `_takePhoto` Methode.
  - Für CameraX: Anpassung der Bildaufnahme-Logik bei `_useCameraX == true`.
  - Für Layout: Neubuildung der `ListView` Kinder in der gewünschten Reihenfolge.

---

*Diese Spezifikation dient als Grundlage für die Implementierung durch einen Entwickler. Keine Produktivcode-Änderungen sind in dieser Aufgabe enthalten.*