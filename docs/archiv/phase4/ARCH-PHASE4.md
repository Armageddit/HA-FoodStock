# Phase 4 Architekturproposal — Barcode/OCR (t_0943fafb)

## Bestandsaufnahme
- Backend: FastAPI 1.0.2, SQLite (database.py), 4 Module (main.py, models.py, database.py, static)
- Mobile: 6 ungecommittete Änderungen (auth_service.dart, foodstock_api_client.dart, ui/2x)
- Docs: 05-api.md (646 Z.), 09-development-roadmap.md, 02-architecture.md, openapi.yaml
- Keine Tests im Verzeichnis gefunden; Barcode/OCR nicht vorhanden

## Phase 4 — Barcode + OCR Architektur
- Neue API-Endpunkte: POST /scan/barcode, POST /scan/ocr (UploadFile → Tesseract/machinevision)
- Mobile: Ergänzung services/scan_service.dart; Kamera-Integration via image_picker + ML Kit
- Security: Rate-Limiting auf Scan-Endpoints (siehe 08-security-and-operations.md)
- DB-Erweiterung: neues Feld barcode_hash in products (models.py)

## Konkrete Hephaistos-Aufgaben
1. HEP-1: Backend-Scan-Service (FastAPI, barcode parsing) — 4h
2. HEP-2: Mobile scan_service.dart + UI-Integration — 6h
3. HEP-3: OCR-Backend (Tesseract Wrapper) + Tests — 6h
4. HEP-4: Dokumentation (05-api.md, openapi.yaml) aktualisieren — 2h
5. HEP-5: 6 ungecommittete Mobile-Änderungen committen/reviewen (vor Merge Phase 4) — 2h

Status: Keine Code-Änderungen durchgeführt. Ergebnis als Kommentar zu Kanban-Task t_0943fafb zu dokumentieren.
