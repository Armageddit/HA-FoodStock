# Spec t_23502f7c.md — mobile_scanner Error-Icon & S25 Kamera-Diagnose (Hermine)

## Problemstellung
Auf Galaxy S25 (Android 15 / One UI 7) sieht der Nutzer ein schwarzes Bild mit einem kleinen weißen Kreis und Ausrufezeichen (Material‑Icon `Icons.error`), wenn er den Scan‑Tab öffnet. Dies ist das Standard‑Error‑Widget des `mobile_scanner`‑Pakets, das angezeigt wird, wenn der `MobileScannerController` mit einem Fehler abbricht.

## Ursachen (nach Code‑Analyse)
1. **Fehlender `errorBuilder`**  
   `lib/ui/scan_page.dart:415‑419` verwendet `MobileScanner` ohne `errorBuilder`. Im Falle eines Fehlers zeigt das Paket das Default‑Error‑Widget an:
   ```dart
   const Widget defaultError = ColoredBox(
     color: Colors.black,
     child: Center(child: Icon(Icons.error, color: Colors.white)),
   );
   ```
   Dies entspricht exakt dem gemeldeten Symptom (schwarzer Hintergrund + weißes Ausrufezeichen‑Icon).

2. **Unklare Fehlerursache**  
   Der Controller kann folgende Fehlercodes setzen (aus `mobile_scanner_controller.dart`):
   - `permissionDenied` – Berechtigung verweigert (via `MobileScannerPermissions`).
   - `genericError` – Kamera‑Initialisierung fehlgeschlagen (z. B. `CameraError` oder `NoCamera` aus Plattform‑Callbacks).
   - `controllerUninitialized` / `controllerDisposed` – Controller‑Zustandsfehler.
   Ohne eigenen `errorBuilder` erhält der Nutzer keinerlei Hinweis, welcher konkrete Fehler vorliegt.

3. **Lücke im Permission‑Flow**  
   Der Scan‑Screen nutzt sowohl `permission_handler` (`_checkCameraPermission()`) als auch die interne Berechtigungsanfrage des `mobile_scanner`‑Controllers.
   - `_checkCameraPermission()` setzt `_cameraPermissionGranted` nur basierend auf dem Ergebnis von `permission_handler`.
   - Falls der Nutzer die Berechtigung bereits erteilt hat, wird kein neuer Dialog gezeigt, aber der Controller kann trotzdem wegen Kamera‑Zugriffs‑ oder Initialisierungsproblemen scheitern (z. B. Android 15‑spezifische Kamera‑X‑Konflikte, fehlender Autofokus‑Feature‑Hint, oder weil die Kamera beim ersten Start wegen Surface‑Texture‑Problemen nicht verfügbar ist).
   Der Nutzer sieht dann das schwarze Error‑Icon ohne je eine Berechtigungs‑Aufforderung erhalten zu haben.

4. **Lifecycle‑Problem bei Tab‑/App‑Wechsel**  
   - Der Scan‑Screen bleibt im `IndexedStack` von `main.dart` erhalten (alle Tabs bleiben im Baum).  
   - `MobileScanner` behandelt App‑Lifecycle‑Events (`didChangeAppLifecycleState`) **nur** wenn **kein** benutzerdefinierter `controller` übergeben wird (siehe `mobile_scanner.dart:283‑303`).  
   - Da `scan_page.dart` seinen eigenen `MobileScannerController` übergibt, wird das automatische Neustarten der Kamera beim Zurück‑kehren aus dem Hintergrund **nicht** durchgeführt.  
   - Ergebnis: Nach Hintergrund‑ und Vordergrundwechsel bleibt die Kamera ggf. stehen und das Error‑Widget bleibt sichtbar.

5. **Manifest‑ und Projekt‑Check**  
   - `android/app/src/main/AndroidManifest.xml` enthält `<uses-permission android:name="android.permission.CAMERA"/>`, `<uses-feature android:name="android.hardware.camera" android:required="false"/>`, `android:screenOrientation="portrait"`, und hat **keine** `orientation` in `configChanges` – alles korrekt.  
   - `pubspec.yaml` bereits auf Version `0.0.3+4` gesetzt.  
   - Das transitive Dependency `mobile_scanner` ist auf `5.2.3` gelöst (entspricht der Versionsangabe `^5.1.0`).  
   - Es werden keine neuen Packages verlangt.

## Vorgaben für Hephaistos (Implementierung)
Im Folgenden sind die notwendigen Änderungen **nur** im Flutter‑Projekt (Worktree) vorzunehmen. Keine Backend‑Änderungen, keine neuen Packages.

### 1. Fehler‑UI mit aussagekräftigem Feedback hinzufügen
Ersetze die `MobileScanner`‑Instanz in `_buildBarcodeCamera` (und analog in `_buildMhdCamera`, falls dort Kamera genutzt wird) durch einen Aufruf mit eigenem `errorBuilder` und ggf. `placeholderBuilder`.

```dart
MobileScanner(
  controller: _barcodeController,
  onDetect: _onBarcodeDetected,
  overlayBuilder: (context, constraints) => _scannerOverlay(cs, constraints),
  errorBuilder: (context, error, child) {
    // Fehlermeldungen deutsch, inkl. Handlungsaufforderung bei Berechtigung
    String title;
    String? detail;
    String? actionLabel;
    VoidCallback? onAction;

    switch (error.errorCode) {
      case MobileScannerErrorCode.permissionDenied:
        title = 'Kamera‑Berechtigung fehlt';
        detail = 'Bitte erlauben Sie den Kamera‑Zugriff in den App‑Einstellungen.';
        actionLabel = 'Einstellungen öffnen';
        onAction = () => openAppSettings(); // aus permission_handler
        break;
      case MobileScannerErrorCode.unsupported:
        title = 'Scannen nicht unterstützt';
        detail = 'Dieses Gerät unterstützt das Barcode‑Scannen nicht.';
        break;
      case MobileScannerErrorCode.genericError:
        title = 'Kamera‑Fehler';
        detail = error.errorDetails?.message ?? 'Unbekannter Fehler beim Öffnen der Kamera.';
        break;
      case MobileScannerErrorCode.controllerUninitialized:
        title = 'Controller nicht bereit';
        detail = 'Der Kameracontroller wurde nicht initialisiert.';
        break;
      case MobileScannerErrorCode.controllerDisposed:
        title = 'Controller freigegeben';
        detail = 'Der Kameracontroller wurde bereits freigegeben.';
        break;
      default:
        title = 'Fehler';
        detail = error.toString();
    }

    return ColoredBox(
      color: Theme.of(context).colorScheme.background,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.error_outline, color: Theme.of(context).colorScheme.error, size: 48),
            const SizedBox(height: 12),
            Text(title,
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            if (detail != null)
              Text(detail,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Theme.of(context).colorScheme.onBackground.withAlpha(180))),
            const SizedBox(height: 12),
            if (actionLabel != null && onAction != null)
              ElevatedButton(
                onPressed: onAction,
                child: Text(actionLabel),
              ),
          ],
        ),
      ),
    );
  },
);
```

*Hinweis*: `openAppSettings()` kommt aus `permission_handler` (bereits im Projekt). Kein neues Package nötig.

### 2. Klaren Permission‑State vor Kamera‑Anzeige sicherstellen
Bevor das `MobileScanner`‑Widget gebaut wird, stelle sicher, dass eine Berechtigung erteilt ist **oder** dass die Fehler‑UI angezeigt wird. Der aktuelle Code macht das bereits über `_cameraPermissionGranted`, muss jedoch erweitert werden, um auch Controller‑spezifische Fehler abzufangen (siehe Punkt 1). Zusätzlich:
- Entferne die redundante `_checkCameraPermission()`‑Aufruf aus `initState`, da der Controller seine eigene Berechtigungsanfrage durchführt **und** wir jetzt über `errorBuilder` Rückmeldung geben.
- Stattdessen erstelle den `MobileScannerController` **ohne** `autoStart: true` und starte ihn explizit erst nach erfolgreicher Berechtigung (bzw. lasse ihn `autoStart` und lasse den `errorBuilder` den Fall abfangen).

Einfacher Ansatz (weniger invasiv):
- Behalte `autoStart: true` bei.
- Lass den `errorBuilder` alle Fehlerfälle abfangen (inkl. `permissionDenied`).
- Im Fehlerfall bei `permissionDenied` biete über den Button `openAppSettings()` an, damit der Nutzer die Berechtigung nachträglich erteilen kann.

### 3. Lifecycle‑Robustheit für eigenen Controller sicherstellen
Da `MobileScanner` das Lifecycle‑Handling nur für den Default‑Controller macht, muss der Scan‑Screen selbst auf App‑Wechsel reagieren.

Füge in `_ScanPageState` einen `WidgetsBindingObserver` hinzu:

```dart
class _ScanPageState extends State<ScanPage> with WidgetsBindingObserver {
  // … bestehende Felder …

  @override
  void initState() {
    super.initState();
    // … bestehende Init‑Logik …
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // … bestehende Dispose‑Logik …
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    switch (state) {
      case AppLifecycleState.resumed:
        // Kamera nur im Barcode‑Phase neu starten, wenn kein Fehler vorliegt
        if (_phase == ScanPhase.barcode && _error == null) {
          _barcodeController.start(); // start() ist ein No‑Op, falls bereits läuft
        }
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
        // Optional: Kamera pausieren, um Ressourcen zu sparen (nicht zwingend erforderlich)
        // _barcodeController.stop();
        break;
      default:
        break;
    }
  }
}
```

*Begründung*: Beim Rückkehr aus dem Hintergrund (`resumed`) wird der Controller neu gestartet. Der Aufruf ist sicher, da `MobileScannerController.start()` bei Bereits‑laufen nichts tut. Optional kann man in `paused` stoppen, um Akku zu schonen – das ist jedoch kein Muss für die Fehlerbehebung.

### 4. Platzhalter‑Widget anpassen (optional, aber empfohlen)
Der aktuelle `placeholderBuilder` ist `null` → schwarzer Kasten während Initialisierung. Für ein konsistenteres Look‑and‑Feel kann man einen thematisierten Platzhalter setzen:

```dart
placeholderBuilder: (context, child) => Container(
  color: Theme.of(context).colorScheme.background,
  child: const Center(child: CircularProgressIndicator(valueColor: AlwaysStoppedAnimation<Color>(Colors.white))),
),
```

Dies verhindert einen plötzlichen Wechsel von schwarz zu Kamera‑Vorschau und passt sich dem Theme an.

### 5. Versionsanhebung für den nächsten Fix
Wie im Auftrag angegeben: Die nächste veröffentlichte Version soll **0.0.4** sein.  
Der aktuelle `pubspec.yaml` steht bereits auf `0.0.3+4`. Die Versionserhöhung auf `0.0.4+0` (oder `0.0.4+1` je nach Build‑Number‑Strategie) ist Teil des nachfolgenden Implementierungs‑Commits und gehört nicht zu dieser Spezifikation.

## Geforderte Artefakte (keine Änderungen, nur Nachweis)
- Durchsicht der genannten Dateien (`scan_page.dart`, `main.dart`, `pubspec.yaml`, `AndroidManifest.xml`) – bereits erfolgt.
- Bestätigung, dass `mobile_scanner` in `pubspec.lock` auf Version `5.2.3` zeigt – bereits erfolgt.
- Hinweis, dass keine neuen Packages eingeführt werden (`permission_handler` und `url_launcher` für `openAppSettings()` sind bereits vorhanden bzw. können aus `permission_handler` genutzt werden; `url_launcher` ist nicht nötig, da `permission_handler.openAppSettings()` direkt verfügbar ist).

## Risiken & Annahmen
- Die konkrete Fehlerursache auf dem S25 (z. B. `genericError` wegen Kamera‑X‑Init‑Fehler) kann ohne Logs auf dem Gerät nicht endgültig bestimmt werden. Der vorgeschlagene `errorBuilder` liefert jedoch dem Nutzer klare Handlungsanweisungen für alle möglichen Fehlercodes.
- Es wird angenommen, dass `permission_handler.openAppSettings()` auf allen Ziel‑Android‑Versionen funktioniert (ab API 21). Auf Android 12+ öffnet es die direkte App‑Einstellungsseite; auf älteren Versionen die générale Einstellungen – akzeptabel für die Zielgruppe.
- Das `WidgetsBindingObserver`‑Pattern führt keine Doublette‑Starts hervor, da `MobileScannerController.start()` bei bereits laufender Kamera ein No‑Op ist.
- Keine Änderungen am Backend nötig; sämtliche Lösungen befinden sich im Flutter‑Projekt.

## Implementierungs‑Checkliste (für Hephaistos)
- [ ] `errorBuilder` zu `MobileScanner` in `_buildBarcodeCamera` (und ggf. `_buildMhdCamera`) hinzufügen.
- [ ] Optional: `placeholderBuilder` für besseres Initial‑Feedback setzen.
- [ ] `WidgetsBindingObserver` in `_ScanPageState` einbauen und lifecycle‑Methoden ergänzen (`didChangeAppLifecycleState`).
- [ ] Prüfen, dass kein neues Package nötig ist (`permission_handler` reicht für `openAppSettings()`).
- [ ] Nach erfolgter Implementierung: Version in `pubspec.yaml` auf `0.0.4` erhöhen (getrenntes Commit).
- [ ] Manuelle Prüfung an einem Galaxy S25 (oder Emulator mit Android 15) darauf achten, dass bei Fehler ein deutsches Fehler‑UI mit ggf. Button zu den Einstellungen erscheint und dass das Kamera‑Feature nach Hintergrund‑Vordergrund‑Wechsel wieder funktioniert.

---  
*Spec completed. Ready for implementation by Hephaistos.*