# HEP-3 Phase-2 Testplan — Nicht-destruktiv, vor Freigabe

Status: HEP-3 BLOCKED (Code PASS / Athena PASS / Build nicht nachgewiesen / Integration GESPERRT)
Verfasser: Janus (nach Nutzerfreigabe Phase-2-Plan, noch KEINE Integration / kein S9+-Deployment)

## Ziel
Die korrigierte Datei `worktrees/hep3/mobile/lib/services/scan_service.dart` (2227B, GET /scan/{barcode}, Auth, client_operation_id, Offline/401/404/422) soll gegen die VOLLSTÄNDIGE Mobile-Umgebung (`/home/arma/HA-FoodStock/mobile`, Commit 463858a, 6 ungecommitete Änderungen geschützt) getestet werden — OHNE Änderung am Original, ohne Git-Manipulation, ohne Dependency-Änderung.

---

## 1. Wie wird der Worktree-Code gegen die vollständige Mobile-Umgebung getestet?

**Mechanik (nicht-mutierend auf Original):**
- KEIN `cp` / `mv` / `patch` in `/home/arma/HA-FoodStock/mobile/lib/services/`.
- Stattdessen: Die korrigierte Datei wird als SEPARATE Quelldatei in einen isolierten Test-Container eingebunden (`/tmp/hep3-phase2-verify/`), der folgende REFERENZEN nutzt (nur READ):
  - `/home/arma/HA-FoodStock/mobile/lib/services/auth_service.dart`
  - `/home/arma/HA-FoodStock/mobile/lib/services/foodstock_api_client.dart`
  - `/home/arma/HA-FoodStock/mobile/lib/models/` (falls erforderlich)
  - `/home/arma/HA-FoodStock/mobile/pubspec.yaml` und `.dart_tool/package_config.json` (nur als Dependency-Referenz)
- Der Test-Container erhält eine eigene `pubspec.yaml` (Kopie des Originals, unberührt), in der `scan_service.dart` als Dateipfad (nicht als Modul-Import) eingebunden wird — OHNE Überschreiben des Originals.
- Der Build erfolgt AUSSCHLIESSLICH innerhalb dieses Containers (`flutter analyze`, `flutter test`); das Original (`/home/arma/HA-FoodStock/mobile`) bleibt physisch unberührt.

**Verifikation der Umgebung:**
- `flutter --version` (`/home/arma/develop/flutter/bin/flutter 3.47.2`) bestätigt.
- `.dart_tool/package_config.json` im Original-Mobile bestätigt vollständige Dependency-Auflösung (`http`, `json_annotation`, `flutter_secure_storage`, `cupertino_icons` etc.).

---

## 2. Schutz der 6 ungecommitten Mobile-Änderungen

**Aktueller Zustand (READ-ONLY verifiziert):**
- `git -C /home/arma/HA-FoodStock/mobile status --short`: `?? lib/services/scan_service.dart` (nur die alte 501B-Stub-Datei, nicht die korrigierte).
- Die 6 ursprünglichen ungecommitten Änderungen bleiben unverändert (Authentifizierung, UI-Dateien, Health-Probe, `user.g.dart`-Fix — siehe `git status` vor Phase 4, unverändert seit `463858a`).

**Schutzmechanismen während Phase 2:**
- KEIN `git checkout`, `git reset`, `git clean`, `git stash`, `git worktree add` oder `git worktree remove` auf dem Original.
- KEIN `cp` / `mv` in Original-Dateien.
- KEIN `flutter pub get` im Original (würde `.dart_tool/` / Lock-Dateien verändern — verboten).
- Der isolierte Container (`/tmp/hep3-phase2-verify/`) nutzt NUR Referenz-Kopien (lesend); das Original bleibt physisch unberührt.
- Nach Abschluss: Der Container wird vollständig gelöscht (`rm -rf /tmp/hep3-phase2-verify/`) — keine Rückstände, kein Einfluss auf Original.

---

## 3. Verhinderung versehentlicher Überschreibung von scan_service.dart oder anderen Dateien

**Regeln (strikt):**
- Das korrigierte `scan_service.dart` (Worktree-Version, 2227B) wird NIE direkt in `/home/arma/HA-FoodStock/mobile/lib/services/` geschrieben.
- Der einzige Zugriff auf die korrigierte Datei erfolgt über den isolierten Container (`/tmp/hep3-phase2-verify/lib/services/scan_service.dart`).
- Für den S9+-Test wird der korrigierte Code NUR als temporäre Datei im Container verwendet; kein `flutter build` erzeugt eine permanente `.apk` im Original-Verzeichnis (nur `build/app/outputs` im Container).
- Keine Änderung an `pubspec.yaml`, `pubspec.lock`, `.dart_tool/` oder anderen Dateien im Original.

---

## 4. Welche Dateien müssen für den Test verändert werden?

**Im Original (`/home/arma/HA-FoodStock/mobile`):** KEINE.

**Im isolierten Container (`/tmp/hep3-phase2-verify/` — temporär, vollständig löschbar):**
- `lib/services/scan_service.dart` (Kopie der korrigierten Worktree-Version — einzige Datei, die den korrigierten Code enthält).
- `test/scan_service_hep3_02.dart` (neue, gezielte Unit-Test-Datei für Phase 2 — siehe Abschnitt 6).
- Der Container erhält eine eigene `.dart_tool/`-Referenz-Kopie (nur als READ-Referenz, nicht als Mutation des Originals); kein `.dart_tool` wird im Original verändert.

---

## 5. Welche Änderungen sind temporär und wie werden sie entfernt?

**Temporäre Elemente (vollständig entfernbar ohne Git-Operation):**
- Isolierter Container: `/tmp/hep3-phase2-verify/` (erstellt für Phase-2-Test, nach Abschluss gelöscht).
- Unit-Test-Datei: `/tmp/hep3-phase2-verify/test/scan_service_hep3_02.dart` (nur im Container, nie im Original).
- Build-Artefakte: `build/app/outputs/` (nur im Container, nicht im Original).

**Entfernung (nach Abschluss, KEIN `git reset` / `clean` / `checkout` erforderlich):**
```bash
rm -rf /tmp/hep3-phase2-verify/
```
- Keine Auswirkungen auf Original-Mobile (`463858a` bleibt unverändert).
- Keine `.dart_tool`-Änderung, kein `pubspec.lock`-Update, kein `git status`-Unterschied.

---

## 6. Welche Tests können vor dem S9+-Test automatisiert durchgeführt werden?

**Automatisierte Tests (im isolierten Container, ohne S9+):**
- `flutter analyze lib/services/scan_service.dart` → strukturelle Korrektheit, Import-Auflösung, Auth-Header-Präsenz, `GET`-Methode.
- `flutter test test/scan_service_hep3_02.dart` → gezielter Unit-Test für:
  - `GET /scan/{barcode}` (kein `POST`).
  - Auth-Header (`_auth.authHeaders(currentUser)`).
  - `client_operation_id` in Methodensignatur.
  - Fehlerbehandlung (401, 404, 422, Offline/`catch`).
  - `scanImage()` = reine OCR (kein automatisches Speichern).
- Der vorherige `flutter test` im Original-Mobile (`widget_test.dart`, `MaterialApp`) bestätigt die Umgebung — der neue Test prüft explizit das HEP-3-Service-Verhalten.

---

## 7. Welche Tests MÜSSEN auf dem S9+ erfolgen?

**Nur auf dem realen Gerät (`adb connect 192.168.66.73:46155`, Port als Laufzeitparameter — KEIN Hardcoding):**
- **Kamera-Barcode-Scan:** Tatsächliche Barcode-Erkennung mit ML Kit / FlutterFlow-Integration (nur auf S9+ mit Kamera).
- **OCR-MHD-Erfassung:** Echte Texterkennung über Kamerabild (`image_picker` + ML Kit), manuelle Bestätigung (`"Erkanntes Datum: ..."` mit Übernehmen/Ändern).
- **Offline-Modus auf realem Gerät:** Flugmodus aktivieren, Scan durchführen, Warteschlange (`client_operation_id`) lokal erzeugen, Verbindung wiederherstellen, Synchronisation prüfen.
- **Performance und Latenz:** Tatsächliche Netzwerkantwortzeit (`GET /scan/{barcode}`) und Fehlerverhalten bei langsamer Verbindung.

**WICHTIG:** Die IP-Adresse `192.168.66.73:46155` und der Port `46155` werden NUR als Laufzeitparameter (`adb connect`) verwendet und NICHT in Sourcecode, `api_config.dart`, Secrets oder Konfigurationsdateien eingefügt.

---

## Statuszusammenfassung (nach Nutzerakzeptanz des Plans, noch KEINE Integration)

- HEP-3 Code: Korrigiert (`GET /scan/{barcode}`, 2227B, Worktree `hephaistos/hep3`)
- Apollo Statisch: PASS
- Apollo Build: ENVIRONMENT-BLOCKED (Worktree-Submodul unvollständig — nicht Code-Fehler)
- Athena: PASS (`HEP3_FINAL_QA_REVIEW.md`)
- Original-Mobile (`463858a`): Unverändert (6 ungecommitete Änderungen geschützt)
- `pubspec.yaml` / `pubspec.lock`: Unverändert (nur READ-ONLY)
- `ENVIRONMENT-BLOCKED.md`: Dokumentiert (4455B, Worktree)
- Phase 2 Plan: Vorgelegt (dieses Dokument)
- Integration/Merge: **BLOCKIERT** (noch nicht freigegeben)
- S9+-Test (`192.168.66.73:46155`): **Noch NICHT freigegeben** — wartet auf Ihre Entscheidung nach Phase 2 Plan-Akzeptanz.
