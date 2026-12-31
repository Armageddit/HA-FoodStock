# Spezifikation: Re-Init-Schleife & Echte Fehler sichtbar machen (v0.0.22+)

**Task ID:** `t_fc5d4ca3`  
**Autor:** Hermine (Technical Lead)  
**Status:** Spezifikation für Hephaistos (Keine Codeänderung durch Hermine)  
**Ziel-Datei:** `lib/ui/ocr_testbench_page.dart` (Workspace: `/home/arma/HA-FoodStock/worktrees/hep3/mobile`)  

---

## 1. Problemstellung & Benutzerbefund (Samsung Galaxy S25 Ultra / Android 16, v0.0.22+)

### 1.1 Benutzerbeobachtung
- **Vorschau erscheint nur ganz kurz** (1–2 Sekunden) auf Samsung S25 Ultra (Android 16, v0.0.22)
- **Dann erscheint:** `"Kamera neu gestartet. Bitte erneut versuchen."`
- **Problem:** Diese generische Fehlermeldung **verbirgt die echten Fehlerdetails** und -stacktrace. Der Benutzer kann den wahren Fehler **nicht kopieren** und den Fehlerursachen nicht nachgehen.

---

## 2. Technical Deep Dive: Woher kommt die generische Fehlermeldung?

### 2.1 Code-Lokation
- **Datei:** `lib/ui/ocr_testbench_page.dart`
- **Methode:** `_takePhoto()`
- **Zeilen 157–166:** Channel-Error Recovery-Block

```dart
if (e is CameraException && e.code == 'channel-error') {
  await _controller?.dispose();
  _controller = null;
  await _initCamera();  // Neu initialisieren
  if (mounted) setState(() => _error = 'Kamera neu gestartet. Bitte erneut versuchen.');
  return;
}
```

### 2.2 Warum geht die Information verloren
- **Ursache:** Die ursprüngliche Exception `e` und Stacktrace `st` werden vom `catch (e, st)` Block aufgefangen, aber später durch die generische Message ersetzt.
- **Wirkung:** Der echte Kanal-Fehler, der durch `camera_android` 0.10.12 auf Android 16 verursacht wird, wird verschleiert.

---

## 3. Erwartetes Verhalten (Was wir wollen)

### 3.1 Präzise Fehleranzeige
- **Echte Error-Message** (einschließlich `CameraException(channel-error, ...)`)
- **Stacktrace** (vollständige Dart/Flutter-Strecke)
- **Auswählbar und kopierbar** über `SelectableText`-Widget mit Copy-Button

### 3.2 Benötigte Anzeigeformat
```
Kamera neu gestartet wegen: CameraException(channel-error, Unable to establish connection on channel: "dev.flutter.pigeon.camera_android.CameraApi.takePicture")

Stacktrace:
#0      _takePhoto (package:foodstockmobile/ui/ocr_testbench_page.dart:143) <...>
#1      _initCamera (package:foodstockmobile/ui/ocr_testbench_page.dart:88) <...>
#2      CameraController.initialize (package:camera/camera.dart:XXX) <...>
... (vollständige Trace)
```

---

## 4. Lösungsansatz

### 4.1 Channel-Error Recovery (beibehalten)
- **Muss funktionieren:** Controller-Entfernung + Re-Init-Kette
- **Zusätzliche Anforderung:** Ursprüngliche Exception und Stacktrace für spätere Anzeige speichern

### 4.2 Daten-Haltung und Anzeige
- **Speichern:** Ursprüngliches `e` und `st` bevor Re-Init
- **Anzeigen:** Im generischen Error-Widget (`SelectableText`) im neuen Format:
  `"Kamera neu gestartet wegen: \$originalError\n\nStacktrace:\n\$originalStacktrace"`

---

## 5. Code-Änderungsvorschläge

### 5.1 Geänderer Channel-Error-Block

**AKTUELLER CODE (Zeilen 155–166):**
```dart
// channel-error: Controller ist tot → dispose + automatische Re-Init
if (e is CameraException && e.code == 'channel-error') {
  await _controller?.dispose();
  _controller = null;
  await _initCamera();
  if (mounted) setState(() => _error = 'Kamera neu gestartet. Bitte erneut versuchen.');
  return;
}
```

**GEWÜNSCHTER CODE:**
```dart
// channel-error: Controller ist tot → dispose + automatische Re-Init
if (e is CameraException && e.code == 'channel-error') {
  // SPEICHERN Sie die ursprüngliche Exception für spätere Anzeige
  final originalError = e;
  final originalStacktrace = st;
  
  await _controller?.dispose();
  _controller = null;
  await _initCamera();
  
  if (mounted) setState(() => _error = 
    'Kamera neu gestartet wegen: \${originalError.code}: \${originalError.message}\n\n'
    'Stacktrace:\n\$originalStacktrace'
  );
  return;
}
```

### 5.2 Einheitliches Error-Format für alle Exceptions

** AKTUELLER PATROM (Beispiel aus Zeile 170):**
```dart
_error = 'Fehler beim Aufnehmen: \$e\n\nStacktrace:\n\$st';
```

**DIESES SCHON GUT (beibehalten):**
```dart
_error = 'Fehler beim Aufnehmen: \$e\n\nStacktrace:\n\$st';
```

### 5.3 Validation - Kopierbare SelectableText Widgets

**BEREITS GUT (Zeile 314–334 und 512–564):**
```dart
SelectableText(
  _error!,
  style: const TextStyle(
    color: Colors.redAccent,
    fontSize: 12,
    fontFamily: 'monospace',
  ),
  textAlign: TextAlign.left,
)
```

**GUTER Copy-Button (bereits vorhanden):**
```dart
onPressed: () {
  Clipboard.setData(ClipboardData(text: _error!));
  ScaffoldMessenger.of(context).showSnackBar(
    const SnackBar(content: Text('Fehlermeldung in Zwischenablage kopiert')),
  );
}
```

---

## 6. Technische Bewertung

### 6.1 Root Cause (Samsung S25 Ultra, Android 16)
- **camera_android:** 0.10.12 (pubspec.lock)
- **Bekannte Inkompatibilität:** Android 15/16 Buffer Size (16KB) und HAL3+ Page Queue Starvation
- **Symptom:** Pigeon-Kanal stürzt beim `takePicture()` ab → Channel-Error → Re-Init-Schleife

### 6.2 Risikobewertung
| Risiko | Bewertung | Status |
|--------|----------|--------|
| Die Channel-Error Recovery funktioniert immer noch | Niedrig | Beibehalten |
| Der Fehler ist jetzt für den Benutzer sichtbar & kopierbar | Hoch | Benötigt |
| Re-Init-Schleife bleibt (S25/Schwärze) | Mittel | Beibehalten |

### 6.3 Workaround-Pfad (vor einer Freigabe)
**Langfristig:** Upgrade `camera_android` ≥ 0.10.14 (enthält Android 16/16KB Page Size Fixes)
**User-Regel:** Keine neuen Packages/Versionen ohne Freigabe → Code-Workaround ist aktuelle Lösung

---

## 7. Testing & Verifikation

### 7.1 Testmanually
1. **App starten** → OCR-Testlabor öffnen
2. **2–3 Sekunden warten** (Preview-SZW passiert aufgrund von camera_android 0.10.12)
3. **Foto aufnehmen** → `channel-error` muss auftreten
4. **Bestätigen:** Neue Fehlermeldung zeigt `CameraException(channel-error, ...)` + vollständigen Stacktrace
5. **Testen:** Copy-Button funktioniert auf der neuen Fehlermeldung

### 7.2 Erwarteter Erfolg
- **Vorher:** `Kamera neu gestartet. Bitte erneut versuchen.` (nicht kopierbar, keine Details)
- **Nachher:** `Kamera neu gestartet wegen: CameraException(channel-error, Unable to establish connection on channel: "dev.flutter.pigeon.camera_android.CameraApi.takePicture")` (vollständiger Originalfehler)

---

## 8. Checkliste für Implementierung

| # | Änderung | Datei | Zeile | Status |
|---|--------|----------|-------|--------|
| 1 | Channel-Error: Speichern Sie ursprüngliche Exception und Stacktrace vor Re-Init | `ocr_testbench_page.dart` | 157–166 | 🔴 Todo |
| 2 | Channel-Error: Verwenden Sie ursprüngliche Exception für Fehleranzeige | `ocr_testbench_page.dart` | 168 | 🔴 Todo |
| 3 | Channel-Error: Zeigen Sie vollständigen Stacktrace an | `ocr_testbench_page.dart` | 169 | 🔴 Todo |
| 4 | Validieren Sie SelectableText + Copy-Button für die neue Error-Message | `ocr_testbench_page.dart` | 314–350, 512–564 | ✅ Bereits vorhanden |

---

## 9. Laufzeitverhalten

### 9.1 Kein UI-Problem
- **Kein ewiger Lade-Spinner** (von Spec `spec_t_pigeon_channel_error_fix.md` abgedeckt)
- **Kein Flash-Conflicting** (von Spec `spec_t_s25_camera_and_copyable_error_fix.md` abgedeckt)
- **Kein Preview-Schwarz** (von Spec `spec_t_s25_camera_and_copyable_error_fix.md` abgedeckt)

### 9.2 Akzeptanzkriterien
- Der Benutzer kann jetzt den wahren Fehler kopieren und debuggen
- Die Re-Init-Schleife funktioniert weiterhin
- Keine neuen Packages/Versionen hinzugefügt (User-Regel respektiert)

---

## 10. Offene Fragen / Kontext

### 10.1 Warum tritt Channel-Error auf S25 Ultra auf?
- **Version:** `camera_android` 0.10.12 hat inkompatible Puffer-Größen-Implementierung für Android 15/16

### 10.2 Sollten wir versuchen, `setFlashMode` vollständig zu entfernen?
- **Aktuelle Spec:** `spec_t_pigeon_channel_error_fix.md` Zeile 125 → Noch nicht umgesetzt (setFlashMode vor takePicture)
- **Beachten:** Wenn dies umgesetzt wird, kann es die Channel-Error-Fälle reduzieren

---

## 11. Referenzen

- `spec_t_s25_camera_and_copyable_error_fix.md` (t_1d655f44) – Kamera-Schwarz-Fix
- `spec_t_pigeon_channel_error_fix.md` (t_bc572926) – Channel-Error Recovery
- `lib/ui/ocr_testbench_page.dart` – Zielimplementierungsdatei

---

## 12. Zusammenfassung

**Ziel:** Machen Sie den echten `CameraException(channel-error)` für S25 Ultra (Android 16) sichtbar und kopierbar, während Sie die Re-Init-Schleife beibehalten.

**Lösung:** Speichern Sie die ursprüngliche Exception und den Stacktrace vor dem Re-Init und zeigen Sie sie in einem `SelectableText`-Widget mit kopierbarem Copy-Button an.

**User-Regel respektiert:** Keine neuen Packages/Versionen, nur Code-Anpassung.

---
*Erzeugt von: Hermine (Technical Lead) – 2026-10-09*