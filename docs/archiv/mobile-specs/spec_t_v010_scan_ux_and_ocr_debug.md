# Spec v0.0.10 – EAN-Sync, schmales ROI-Overlay, Unverzerrter Crop, Re-Scan-Buttons & OCR-Debug

## Overview

This specification defines the user experience and technical requirements for the ScanPage feature in the FoodStock Mobile app (v0.0.10). The focus areas are:

1. **EAN field usability** – EAN scanning and editing must remain accessible throughout the scan flow.
2. **Unverzerrter Crop (ROI Overlay)** – The camera preview must show an undistorted rectangular crop zone aligned with the MHD date field.
3. **Re-Scan Buttons** – Clear controls for re-scanning the barcode and capturing a new MHD photo after EAN detection.
4. **OCR Debug Field** – Display of raw OCR text for diagnostic purposes.

## 1. EAN Handling

### 1.1 EAN Field Accessibility
- The EAN text field (`_eanCodeController`) must remain **enabled** in all phases except when actively processing an MHD (date) capture.
- When `_phase == ScanPhase.barcode`, the EAN field should be editable and populated with the scanned value.
- When `_phase == ScanPhase.mhd`, the EAN field should be **disabled** (as the user is focused on date capture) but **remembered** for potential re-scan.
- The EAN value should persist across phase transitions so the user can correct or confirm the scanned code.

### 1.2 Barcode Detection Flow
1. User scans barcode → `_phase` transitions to `ScanPhase.mhd`.
2. Camera preview activates with ROI overlay.
3. User captures MHD photo → `_phase` transitions to `ScanPhase.done`.
4. After MHD capture, the product details form appears.
5. User can re-scan the barcode via the “Erneut scannen” button (line 1162–1169) to trigger a new EAN capture.

## 2. Unverzerrter Crop (ROI Overlay)

The camera preview must present an **undistorted rectangular crop zone** aligned with the MHD date field.

### 2.1 ROI Dimensions
- **Width**: 70% of the screen width (centered horizontally).
- **Height**: 60% of the screen height (vertical center).
- **Position**: Centered vertically and horizontally within the preview area.
- **Aspect Ratio**: 4:3 (standard portrait orientation).

### 2.2 Implementation Details
- Use `ClipRect` with `borderRadius: BorderRadius.circular(10)` for the crop rectangle.
- Apply `StackFit.expand` to the clip rect so it scales uniformly.
- Ensure the ROI overlay does not distort the underlying image (avoid `BoxFit.cover` or `fit: BoxFit.contain`).
- The ROI should be drawn **above** the MHD date field (below it in the preview).

### 2.3 Current Issue
- The current implementation uses `fit: StackFit.expand` combined with `ClipRRect` which can introduce distortion.
- Replace with a pure `ClipRect` overlay that respects the image dimensions.

## 3. Re-Scan Buttons

### 3.1 “Erneut scannen” Button (Barcode Retry)
- Located next to the EAN field when `_phase == ScanPhase.barcode`.
- Triggers `_onBarcodeDetected` again, allowing the user to re-scan the same barcode after MHD capture.
- Should respect the current EAN value (if any) and allow correction.

### 3.2 “Foto aufnehmen” Button (MHD Photo Capture)
- Located next to the MHD date field when `_phase == ScanPhase.mhd`.
- Triggers `_captureMhdPhotoIntegrated()` which:
  - Sets `_phase = ScanPhase.done`.
  - Stops the scanner safely.
  - Updates the MHD date field with today's date.
- After this, the user can proceed to product selection and inventory saving.

## 4. OCR Debug Field

### 4.1 Raw OCR Display
- After a successful MHD capture, display the raw OCR text in a dedicated debug area.
- Location: Below the MHD date field, centered vertically.
- Format: Show the raw OCR string (e.g., `"24.12.2025"`).
- Optional: Highlight confidence scores if available.

### 4.2 Diagnostic Value
- Enables developers and support staff to verify OCR accuracy.
- Helps identify mis-scanned barcodes early in the workflow.

## 5. Technical Requirements

### 5.1 State Management
- `_barcode` should persist across phase transitions.
- `_eanCode` should persist and be cleared only when the barcode is replaced.
- `_phase` transitions must be atomic and properly guarded.

### 5.2 Camera Lifecycle
- `_startScannerSafely()` must correctly initialize the `MobileScannerController`.
- `_stopScannerSafely()` must cleanly stop the controller and reset state.
- `_triggerReScan()` must reset all state variables and transition back to `ScanPhase.barcode`.

### 5.3 UI Layout
- **Barcode Area** (top): EAN field + “Erneut scannen” button.
- **MHD Area** (middle): MHD date dropdown + “Foto aufnehmen” button + ROI overlay.
- **Form Area** (bottom): Product name, quantity, location selector, and MHD date field (when in MHD mode).

## 6. Visual Design

### 6.1 Color Scheme
- Primary: `cs.primary` (blue).
- Secondary: `cs.onSurface` with alpha for semi-transparent overlays.
- Error states: `cs.onErrorContainer`.

### 6.2 Typography
- Headings: Bold, size 16+.
- Labels: Regular, size 12-14.
- Error messages: Italic, size 12, red.

## 7. Testing

### 7.1 Unit Tests
- Verify EAN field remains enabled in `ScanPhase.mhd`.
- Verify ROI overlay dimensions (70% width, 60% height).
- Verify `_triggerReScan` resets all state correctly.
- Verify OCR debug field populates after MHD capture.

### 7.2 Integration Tests
- Full flow: Barcode scan → MHD capture → Product selection → Save.
- Edge case: EAN re-scan after MHD capture.
- Edge case: Camera permission denial handling.

## 8. Version History

| Version | Date | Changes |
|---------|------|----------|
| v0.0.9 | 2026-09-22 | Initial spec v0.0.9 |
| v0.0.10 | 2026-09-23 | Added EAN field fix, ROI-overlay improvement, OCR debug field |

## 9. References

- `lib/ui/scan_page.dart` – Main screen implementation.
- `lib/services/scan_service.dart` – Barcode scanning logic.
- `lib/services/mobile_scanner.dart` – Camera controller integration.
