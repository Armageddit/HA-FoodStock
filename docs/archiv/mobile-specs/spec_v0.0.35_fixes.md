# Spec v0.0.35 Fixes

Based on audit report `audit_v0.0.34_defects.md`, the following exact code blocks need to be implemented:

## 1. Lagerort-Dialog: Erstellen-Button aktivieren

**Location:** `showDialog` / `StatefulBuilder`

- **Before:** `onChanged: (val) => setDialogState(() {})` and `text.trim().isNotEmpty` condition prevented the create button from activating until a name was typed.
- **Fix:** Ensure the create button activates immediately when a name is typed (non-empty). Correct the `text.trim().isNotEmpty` validation so the button becomes enabled as soon as a name is entered.

## 2. MHD-Workflow-Fix (Phase-Wechsel)

**Location:** `_handleBarcode` / `_onBarcodeDetected`

- **Before:** After an EAN scan, the phase was incorrectly set to `ScanPhase.done`, skipping the MHD workflow. Should be `ScanPhase.mhd`.
- **Fix:** After EAN scanning, set `_phase = ScanPhase.mhd` and initialize the MHD camera with `_startMhdCamera()`.

## 3. Kamera-Container minimieren/ausblenden bei `ScanPhase.done`

**Location:** `_buildMhdCamera` / layout logic

- **Before:** The camera container occupied the full screen when `_phase == ScanPhase.done`.
- **Fix:** When `_phase == ScanPhase.done`, shrink the camera container or hide it entirely (using `SizedBox.shrink()` or `height: 0` / a compact status bar).

## 4. Produktfotos

**Location:** Backend (`backend/foodstock/app/`) and mobile code

- **Before:** The backend has no `/products/{id}/image` endpoints, and the mobile app has no upload or fetch logic for product photos.
- **Fix:** Document in the report that product photos do not work because the backend lacks photo endpoints. The mobile app currently has no photo upload or retrieval functionality.

---

### Summary of Changes

1. **Lagerort-Dialog** – Enable create button when name is non-empty (fix `onChanged` and `trim().isNotEmpty`).
2. **MHD Workflow** – After EAN scan, set phase to `ScanPhase.mhd` and start MHD camera.
3. **Camera Container** – Minimize/hide camera container when in `ScanPhase.done`.
4. **Product Photos** – Backend missing photo endpoints; mobile app lacks photo upload/fetch.
