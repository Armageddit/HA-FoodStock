# Spec: Vertikale Buttons & MHD-OCR-Integration (Scan-Page)

## 1. Layout-Korrektur (ocr_testbench_page.dart, Zeile 526)
- Aktuell: Row mit zwei ElevatedButton (System-Kamera / MHD fotografieren) nebeneinander.
- Änderung (nur Spezifikation): Ersetze Row durch Column, SizedBox(width:16) durch SizedBox(height:12), mainAxisAlignment entfällt.
- Begründung: Auf schmaleren Displays passen die Buttons nicht nebeneinander.

## 2. Integration in scan_page.dart (ScanPhase.mhd)
- Kontext: Nach Barcode-Scan (Phase barcode -> mhd bei _phase = ScanPhase.mhd, Zeile 310/321) bleibt Kamera aktiv für MHD-Erfassung.
- MHD-OCR-Pipeline aus ocr_testbench: _processImageForOcr() mit fullImageMode=true (System-Kamera-Fallback, 1080p-Capping via ImagePicker maxWidth/Height, Full-Image statt ROI bei System-Kamera).
- Integration vorschlagen:
  a) Im MHD-Phase-Dialog (unterhalb der Vorschau) Button "MHD scannen / fotografieren" hinzufügen, der _takePhotoWithSystemCamera-ähnlichen Flow aufruft (ImagePicker, 1080p, fullImage).
  b) Nach erfolgreicher OCR: _parseDateString() auf Ergebnis anwenden, dann _mhdDay/_Month/_Year setzen und Datumsfeld (TextField) vorbelegen.
  c) Alternative: Automatischer Frame-Capture bleibt, System-Kamera als manueller Fallback.
- Keine Codeänderung in diesem Durchlauf (nur Spezifikation).

## Fakten
- ocr_testbench_page.dart: Buttons bei 529/535; System-Kamera nutzt image_picker (max 1920x1080); fullImageMode-Steuerung vorhanden.
- scan_page.dart: ScanPhase {barcode,mhd,done}; MHD-Capture über _captureMhdPhotoIntegrated() / _saveFrameImage(); Datum-Parsing existiert (Zeile 575).
- Keine neuen Pakete (User-Regel).
