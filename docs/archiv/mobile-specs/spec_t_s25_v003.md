# Spec S25 v0.0.3 — Kamera/Portrait/Version (t_8cdf00a3)

## Ursachen (Analyse)
- AndroidManifest: `android:screenOrientation` fehlt, `configChanges` enthält `orientation` (Drehung erlaubt Rotation + UI-Bruch auf Galaxy S25 / Android 15).
- `pubspec.yaml`: version `0.0.2+3`, Soll `0.0.3+4`.
- `main.dart`: `PlaceholderPage('Scannen')` statt `ScanPage`; kein `SystemChrome.setPreferredOrientations`; kein Portrait-Lock.
- `mobile_scanner` ^5.1.0 installiert; Live-Kamera auf S25/Android 15 kann Texture/Surface-Fehler zeigen (schwarze Vorschau) — Prüfung der Camera-Permission + Resolution-Preset notwendig.

## Vorgaben für Hephaistos
1. AndroidManifest: `android:screenOrientation="portrait"`; `configChanges` ohne `orientation`; `SystemChrome.setPreferredOrientations([DeviceOrientation.pourtraitUp])` in `main()`.
2. `pubspec.yaml`: `version: 0.0.3+4`.
3. Hardcodierte Versionen in AppBar/Widgets auf `0.0.2` korrigieren / dynamisch (`package_info_plus` oder `pubspec`-Read — nur wenn nicht neu-unkontrolliert).
4. Scanner-Tab (`main.dart:212`) auf `ScanPage` zurückgesetzt (nicht Placeholder); Kamera-Preview-Test auf S25/Android 15.

Constraints: keine neuen Packages (mobile_scanner bereits da), kein Backend, nur Worktree.
