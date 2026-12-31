# Analyse Einlagern/Auslagern (t_167dca44)

Status: Nur-Lese-Analyse, keine Code-Änderung.

- `lib/ui/scan_page.dart` 2683 Zeilen: `_saveInventory()` (Einlagern, Z.694), `_confirmAuslagern()` (Auslagern, Z.774), `_isSaveEnabled`, `_auslagernCanConfirm()` vorhanden.
- Endpoints korrekt: `/inventory`, `/products/{id}/consume`, `/scan/{barcode}`, `/products`.
- `scan_service.dart` (Mock `scanImage`) untracked — neu, nicht gelöscht.
- Keine alte v0.0.30/31 im Git-Repo verfügbar (nur 463858a/ff54eec/a004187); historischer Vergleich nicht ausführbar.
- Patch-Skripte (`replace_pattern.py`, `update_scanpage_ocr.py`) betreffen nur MHD-OCR, nicht Ein-/Auslager-Workflow.
- Keine Methoden beim Workaround-Entfernen verloren.
- Empfehlung: Funktionsprüfung an Gerät/Backend (401/404) erforderlich, nicht durch Diff feststellbar.
